import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/app/shell/module_navigation.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/club/data/app_visit_logger.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/club/presentation/club_suspended_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

@visibleForTesting
bool shouldRefocusMatchesAfterRouteReturn({
  required String? previousLocationPath,
  required String currentLocationPath,
}) {
  if (previousLocationPath == null ||
      previousLocationPath == '/matches' ||
      currentLocationPath != '/matches') {
    return false;
  }

  final segments = Uri.parse(previousLocationPath).pathSegments;
  final returnedFromModernPastMatch =
      segments.length == 2 && segments.first == 'matches';
  final returnedFromHistoricalMatch = segments.length == 3 &&
      segments[0] == 'matches' &&
      segments[1] == 'history';

  return !returnedFromModernPastMatch && !returnedFromHistoricalMatch;
}

/// Onglet de navigation à allumer pour [path] (-1 : aucun).
@visibleForTesting
int highlightedShellTab({required int branchIndex, required String path}) {
  final match = path.startsWith('/matches/');
  if (branchIndex == 1 && path != '/matches' && !match) return -1;
  // Nouveau design : un match ouvert depuis l'accueil est dans le calendrier.
  return match && NouveauDesign.actif ? 1 : branchIndex;
}

/// Largeur maximale du contenu quand la barre latérale est affichée.
///
/// Une seule colonne de lecture (760 px) pour toutes les pages, comme
/// l'Accueil et Paramètres ; seul le calendrier, qui a une vue en mois,
/// garde la largeur complète. Avant, Stats, Profil ou Réglages du club
/// s'étiraient sur ~1000 px et changeaient de largeur d'une page à l'autre.
const double _maxContentWidth = 1080;
const double _maxReadingWidth = 760;

@visibleForTesting
double shellContentMaxWidth(String path) =>
    path == '/matches' ? _maxContentWidth : _maxReadingWidth;

/// Ordre de lecture des éléments focalisables d'une zone (même ordre que la
/// touche Tab par défaut). Sert à savoir si le focus est au bout de sa zone.
class _ReadingOrderProbe extends ReadingOrderTraversalPolicy {
  List<FocusNode> orderOf(FocusScopeNode scope, FocusNode current) {
    final candidates = scope.traversalDescendants.where(
      (node) => node.canRequestFocus && !node.skipTraversal,
    );
    return sortDescendants(candidates, current).toList();
  }
}

/// Fait de la barre de navigation une étape de la touche Tab.
///
/// Chaque page ouverte garde Tab dans sa propre zone : sans ce pont, Accueil /
/// Calendrier / Statistiques n'étaient jamais atteignables au clavier. Tab au
/// dernier élément de la page passe à la barre de navigation, Tab au dernier
/// bouton de la barre revient à la page (et Maj+Tab dans l'autre sens).
@visibleForTesting
class ShellFocusBridge {
  ShellFocusBridge() : navScope = FocusScopeNode(debugLabel: 'shell-nav');

  final FocusScopeNode navScope;
  final _ReadingOrderProbe _probe = _ReadingOrderProbe();
  FocusNode? _lastPageFocus;

  void dispose() => navScope.dispose();

  KeyEventResult onKeyEvent(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey != LogicalKeyboardKey.tab) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final backwards = keyboard.isShiftPressed;
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null) return KeyEventResult.ignored;
    final scope = primary.nearestScope;
    if (scope == null) return KeyEventResult.ignored;

    if (identical(scope, navScope)) {
      final order = _probe.orderOf(navScope, primary);
      if (order.isEmpty) return KeyEventResult.ignored;
      final atEdge = backwards
          ? identical(order.first, primary)
          : identical(order.last, primary);
      if (!atEdge) return KeyEventResult.ignored;
      final back = _lastPageFocus;
      if (back == null || !back.canRequestFocus || back.context == null) {
        return KeyEventResult.ignored;
      }
      back.requestFocus();
      return KeyEventResult.handled;
    }

    // Focus dans la page : on le mémorise pour y revenir.
    _lastPageFocus = primary;
    final pageOrder = _probe.orderOf(scope, primary);
    if (pageOrder.isEmpty) return KeyEventResult.ignored;
    final atEdge = backwards
        ? identical(pageOrder.first, primary)
        : identical(pageOrder.last, primary);
    if (!atEdge) return KeyEventResult.ignored;
    final navOrder = _probe.orderOf(navScope, primary);
    if (navOrder.isEmpty) return KeyEventResult.ignored;
    (backwards ? navOrder.last : navOrder.first).requestFocus();
    return KeyEventResult.handled;
  }
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    required this.navigationShell,
    required this.location,
    super.key,
  });

  final StatefulNavigationShell navigationShell;
  final String location;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  final ShellFocusBridge _focusBridge = ShellFocusBridge();
  bool _matchFocusScheduled = false;
  bool _wasBackgrounded = false;
  // On mémorise nous-même l'index affiché à la frame précédente : le prop
  // `navigationShell` est le MÊME objet à chaque rebuild (StatefulShellRoute
  // ne le remplace pas), donc comparer `oldWidget.navigationShell.currentIndex`
  // à `widget.navigationShell.currentIndex` ne détecte jamais de transition —
  // les deux lisent l'état actuel du shell.
  int? _previousShellIndex;

  // Les écrans de la branche Calendrier partagent le même navigator. On garde
  // le chemin précédent pour distinguer une vraie arrivée sur `/matches` d'un
  // simple retour depuis une fiche de match consultée dans la chronologie.
  String? _previousLocationPath;

  Uri get _uri => Uri.parse(widget.location);
  int get _selectedIndex => widget.navigationShell.currentIndex;

  /// Onglet à mettre en avant. Les pages de gestion (Paramètres, Profil,
  /// Effectif, Réglages…) vivent dans la branche Calendrier mais ne sont pas
  /// le calendrier : aucun onglet n'est alors allumé.
  int get _highlightIndex => highlightedShellTab(
        branchIndex: _selectedIndex,
        path: _uri.path,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _logVisit());
  }

  // Compte la visite du jour pour le poste de contrôle de l'éditeur.
  void _logVisit() {
    if (!mounted) return;
    try {
      ref.read(appVisitLoggerProvider).log();
    } catch (_) {
      // Client indisponible (tests, démarrage incomplet) : rien à compter.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusBridge.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _wasBackgrounded = true;
      return;
    }
    if (state != AppLifecycleState.resumed || !_wasBackgrounded) return;
    _wasBackgrounded = false;
    _logVisit();
    if (_selectedIndex != 1 || _uri.path != '/matches') return;

    Future<void>.delayed(const Duration(milliseconds: 300), () {
      if (!mounted || _selectedIndex != 1 || _uri.path != '/matches') return;
      _scheduleMatchFocus();
    });
  }

  void _scheduleMatchFocus() {
    if (_matchFocusScheduled) return;
    _matchFocusScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _matchFocusScheduled = false;
      if (!mounted) return;
      final notifier = ref.read(matchesFocusRequestProvider.notifier);
      notifier.state++;
    });
  }

  /// Bascule d'onglet sans empiler d'entrée d'historique.
  ///
  /// `goBranch` passe par `GoRouter.go()`, qui signale un `navigate` au moteur
  /// et crée donc une entrée à chaque aller-retour entre les onglets : après
  /// une session normale, l'historique atteignait le plafond de 50 entrées et
  /// le bouton Retour ne sortait plus jamais de l'application.
  /// `Router.neglect` conserve la mise à jour de l'URL mais la signale en
  /// remplacement de l'entrée courante.
  void _goBranchWithoutHistory(int index) {
    Router.neglect(
      context,
      () => widget.navigationShell.goBranch(index, initialLocation: true),
    );
  }

  void _openHome() {
    if (widget.navigationShell.currentIndex != 0 || _uri.path != '/accueil') {
      _goBranchWithoutHistory(0);
    }
  }

  void _openMatches() {
    if (widget.navigationShell.currentIndex != 1 || _uri.path != '/matches') {
      _goBranchWithoutHistory(1);
    }
    _scheduleMatchFocus();
  }

  void _openStats() {
    if (widget.navigationShell.currentIndex != 2 || _uri.path != '/stats') {
      _goBranchWithoutHistory(2);
    }
    ref.read(statsResetRequestProvider.notifier).state++;
  }

  Future<void> _selectDestination(int index) async {
    NavigatorState? navigatorOf(int tab) =>
        widget.navigationShell.route.branches[tab].navigatorKey.currentState;
    if (isSavingAbove(navigatorOf(index))) return;
    if (!await confirmLeaving(context, navigatorOf(_selectedIndex))) return;
    if (!mounted) return;
    // Un formulaire ouvert au-dessus de la page ne connaît pas le routeur :
    // sans cela, il restait affiché après l'appui.
    navigatorOf(index)?.popUntil((route) => route.settings is Page);
    if (index == 0) {
      _openHome();
    } else if (index == 1) {
      _openMatches();
    } else {
      _openStats();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Club suspendu par l'éditeur : un écran d'explication remplace l'appli.
    if (ref.watch(myClubAccessProvider).valueOrNull?.suspended ?? false) {
      return const ClubSuspendedPage();
    }

    // Une vraie arrivée sur Calendrier continue à recentrer sur l'élément
    // pertinent. Seul le simple pop d'une fiche de match issue du calendrier
    // conserve la position exacte afin de pouvoir parcourir plusieurs anciens
    // matchs à la suite.
    final currentShellIndex = widget.navigationShell.currentIndex;
    final currentLocationPath = _uri.path;
    final switchedToMatchesBranch = _previousShellIndex != null &&
        _previousShellIndex != 1 &&
        currentShellIndex == 1;
    final returnedToMatchesRoot = shouldRefocusMatchesAfterRouteReturn(
      previousLocationPath: _previousLocationPath,
      currentLocationPath: currentLocationPath,
    );

    if (switchedToMatchesBranch || returnedToMatchesRoot) {
      _scheduleMatchFocus();
    }
    _previousShellIndex = currentShellIndex;
    _previousLocationPath = currentLocationPath;

    final moduleTheme = Theme.of(context).copyWith(
      // Chaque route reste opaque afin que la page précédente ne traverse pas
      // le canvas pendant un geste Retour/Suivant du navigateur.
      scaffoldBackgroundColor: AppTheme.background,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Statistiques désactivées : seul leur onglet disparaît. La barre
        // reste le seul chemin de l'accueil vers le calendrier. Réglages pas
        // encore lus ou illisibles (hors ligne) : on garde tous les onglets.
        final statsEnabled =
            ref.watch(clubModuleStateProvider(ClubModule.statistics)) ?? true;
        // Téléphone couché (812 × 375) : la barre du bas et l'en-tête prenaient
        // presque toute la hauteur et plus aucune ligne de tableau ne tenait.
        // Peu de hauteur et assez de largeur : navigation sur le côté.
        final shortAndWide =
            constraints.maxHeight < 500 && constraints.maxWidth >= 600;
        // Nouveau design : le menu passe sur le côté dès qu'il y a la place.
        final menuNuit = NuitPlace.grande(constraints.biggest);
        final useRail = menuNuit || constraints.maxWidth >= 840 || shortAndWide;
        final extendRail = constraints.maxWidth >= 1180;
        final content = Theme(data: moduleTheme, child: widget.navigationShell);
        // Sur grand écran, le contenu garde une largeur de lecture : des
        // cartes étirées sur 1 400 px sont pénibles à parcourir.
        final constrained = menuNuit
            // Les écrans lisent la place qu'ils ont vraiment, à côté du menu.
            ? LayoutBuilder(
                builder: (context, c) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(size: c.biggest),
                  child: content,
                ),
              )
            : useRail
                ? Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: shellContentMaxWidth(_uri.path),
                      ),
                      child: content,
                    ),
                  )
                : content;

        return Focus(
          canRequestFocus: false,
          skipTraversal: true,
          // Sans cela, une liste de suggestions qui s'ouvre réorganise la page
          // des lecteurs d'écran, et le champ perd le clavier sur le web.
          includeSemantics: false,
          onKeyEvent: _focusBridge.onKeyEvent,
          child: Scaffold(
            backgroundColor: AppTheme.background,
            body: SafeArea(
              bottom: !useRail,
              child: Column(
                children: [
                  Expanded(
                    child: useRail
                        ? Row(
                            children: [
                              FocusScope(
                                node: _focusBridge.navScope,
                                child: menuNuit
                                    ? NuitMenu(
                                        choisi: _highlightIndex,
                                        stats: statsEnabled,
                                        onChange: _selectDestination,
                                        cote: NuitPlace.menu(
                                          constraints.maxWidth,
                                        ),
                                      )
                                    : _DesktopNavigation(
                                        selectedIndex: _highlightIndex,
                                        extended: extendRail,
                                        showStats: statsEnabled,
                                        onSelected: _selectDestination,
                                      ),
                              ),
                              if (!menuNuit)
                                VerticalDivider(
                                  width: 1,
                                  thickness: 1,
                                  color:
                                      AppTheme.outline.withValues(alpha: .28),
                                ),
                              // Dans son propre cadre : la page fait oublier
                              // aux lecteurs d'écran ce qui est dessiné avant
                              // elle, et le menu disparaissait pour eux.
                              Expanded(
                                child: Semantics(
                                  container: true,
                                  child: constrained,
                                ),
                              ),
                            ],
                          )
                        : content,
                  ),
                ],
              ),
            ),
            bottomNavigationBar: useRail
                ? null
                : FocusScope(
                    node: _focusBridge.navScope,
                    child: ShellBottomNav(
                      selectedIndex: _highlightIndex,
                      showStats: statsEnabled,
                      onSelect: _selectDestination,
                    ),
                  ),
          ),
        );
      },
    );
  }
}

class _DesktopNavigation extends StatelessWidget {
  const _DesktopNavigation({
    required this.selectedIndex,
    required this.extended,
    required this.showStats,
    required this.onSelected,
  });

  final int selectedIndex;
  final bool extended;
  final bool showStats;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: extended ? 220 : 160,
      height: double.infinity,
      // Téléphone couché avec un bandeau en haut (« Connexion perdue ») : le
      // dernier bouton sortait de l'écran.
      child: SingleChildScrollView(
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 26),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/images/petit_filet_logo.webp',
                  width: 40,
                  height: 40,
                  fit: BoxFit.contain,
                ),
                if (extended) ...[
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      ClubIdentity.appName,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ShellNavButton(
              icon: Icons.home_outlined,
              label: 'Accueil',
              selected: selectedIndex == 0,
              onTap: () => onSelected(0),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ShellNavButton(
              icon: Icons.calendar_month_outlined,
              label: 'Calendrier',
              selected: selectedIndex == 1,
              onTap: () => onSelected(1),
            ),
          ),
          if (showStats) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ShellNavButton(
                icon: Icons.bar_chart_outlined,
                label: 'Statistiques',
                selected: selectedIndex == 2,
                onTap: () => onSelected(2),
              ),
            ),
          ],
        ],
      )),
    );
  }
}

/// Barre du bas : Accueil, Calendrier, Stats (si le club les garde).
///
/// Les trois boutons ne se partagent pas la largeur à parts égales : un
/// « Calendrier » écrit en capitales étroites demande plus de place que
/// « Stats », et il était coupé en « Calendr… » sur un téléphone de 390 px.
/// Les parts tiennent compte de l'icône : à 320 px, les trois textes gardent
/// la même taille.
@visibleForTesting
class ShellBottomNav extends StatelessWidget {
  const ShellBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    this.showStats = true,
  });

  final int selectedIndex;
  final bool showStats;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return NuitMenu(
        choisi: selectedIndex,
        stats: showStats,
        onChange: onSelect,
      );
    }
    return Padding(
      // Gros boutons avec texte, détachés des bords.
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              flex: 20,
              child: ShellNavButton(
                icon: Icons.home_outlined,
                label: 'Accueil',
                selected: selectedIndex == 0,
                onTap: () => onSelect(0),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 25,
              child: ShellNavButton(
                icon: Icons.calendar_month_outlined,
                label: 'Calendrier',
                selected: selectedIndex == 1,
                onTap: () => onSelect(1),
              ),
            ),
            if (showStats) ...[
              const SizedBox(width: 8),
              Expanded(
                flex: 17,
                child: ShellNavButton(
                  icon: Icons.bar_chart_outlined,
                  label: 'Stats',
                  selected: selectedIndex == 2,
                  onTap: () => onSelect(2),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bouton large de la barre du bas : texte seul, plein quand il est actif.
@visibleForTesting
class ShellNavButton extends StatelessWidget {
  const ShellNavButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  /// Une destination de navigation porte une icône ET un texte : le texte
  /// seul se parcourt moins vite que le couple.
  final IconData? icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    // Texte très agrandi (réglage du téléphone, zoom 200 %) : le libellé
    // serait coupé (« Ca… »), on garde l'icône seule ; le nom reste lu par le
    // lecteur d'écran. Sans icône, le texte est toujours affiché.
    final bigText = MediaQuery.textScalerOf(context).scale(17) > 17 * 1.75;
    final iconOnly = icon != null && bigText;
    // Texte un peu agrandi : l'icône laisse sa place au libellé.
    final showIcon = icon != null &&
            MediaQuery.textScalerOf(context).scale(17) <= 17 * 1.25 ||
        iconOnly;
    // Le libellé est posé ici et le contenu exclu, mais l'InkWell reste dans
    // l'arbre d'accessibilité : c'est lui qui rend le bouton atteignable à
    // la touche Tab (sémantique activée sur le web).
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppTheme.primaryLit, AppTheme.primary],
                  )
                : null,
            color: selected ? null : AppTheme.surfaceHigh,
            border: Border.all(
              color: selected
                  ? Colors.white.withValues(alpha: .22)
                  : Colors.white.withValues(alpha: .10),
            ),
            boxShadow: AppTheme.cardShadows,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            // Hauteur minimale, pas figée : le bouton grandit avec le texte
            // au lieu de le couper.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (showIcon) ...[
                        Icon(
                          icon,
                          size: 22,
                          color: selected
                              ? AppTheme.onPrimaryButton
                              : Colors.white70,
                        ),
                        if (!iconOnly) const SizedBox(width: 8),
                      ],
                      if (!iconOnly)
                        Flexible(
                          // Dernier filet : si la place manque encore (petit
                          // écran), le libellé rétrécit au lieu d'être coupé.
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontFamily: AppTheme.displayFont,
                                fontSize: 17,
                                letterSpacing: .6,
                                color: selected
                                    ? AppTheme.onPrimaryButton
                                    : Colors.white70,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
