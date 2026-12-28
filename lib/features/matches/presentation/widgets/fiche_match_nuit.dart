import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_selector.dart';

/// Le cadre d'une fiche de match dans le nouveau design : « Match » en haut,
/// tout défile dessous, et ce qu'il y a à faire reste en bas.
class FicheNuit extends StatefulWidget {
  const FicheNuit({
    required this.enfants,
    this.fenetre,
    this.surTire,
    this.bas,
    this.titre = 'Match',
    this.cote = false,
    super.key,
  });

  final String titre;

  /// La fenêtre du match (quand, qui, où).
  final Widget? fenetre;
  final List<Widget> enfants;
  final RefreshCallback? surTire;

  /// Un onglet range ici quelque chose dans un [PanDroit] : avec la place, la
  /// fiche se met sur deux colonnes.
  final bool cote;

  /// Reste en bas de l'écran. Un onglet peut aussi y mettre le sien : voir
  /// [BasNuit].
  final Widget? bas;

  /// La fenêtre du match de la fiche où est [context], à l'écran. La vidéo de
  /// la compo part d'elle.
  static Rect? fenetreDe(BuildContext context) {
    final b = context
        .findAncestorStateOfType<_FicheNuitState>()
        ?._fenetre
        .currentContext
        ?.findRenderObject();
    return b is RenderBox && b.attached && b.hasSize
        ? b.localToGlobal(Offset.zero) & b.size
        : null;
  }

  @override
  State<FicheNuit> createState() => _FicheNuitState();
}

class _FicheNuitState extends State<FicheNuit> {
  /// Le bas que montre l'onglet ouvert, et qui l'a mis.
  final _bas = ValueNotifier<(Object, Widget)?>(null);
  final _fenetre = GlobalKey();

  @override
  void dispose() {
    _bas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TraceNuit(
        PieceNuit.page,
        child: NuitCadreMatch(child: _page(context)),
      );

  Widget _page(BuildContext context) {
    final deux = widget.cote && NuitPlace.deuxPour(context);
    return NuitPage(
      titre: widget.titre,
      large: widget.cote,
      // Il passerait sur le haut du terrain.
      fondu: !deux,
      // Respecte « quitter sans enregistrer ? » ; sans page d'avant (lien
      // direct), le calendrier.
      surRetour: () async {
        final fait = await Navigator.of(context).maybePop();
        if (!fait && context.mounted) context.go('/matches');
      },
      surTire: widget.surTire,
      corps: RestesNuit(
        child: DeuxPansNuit(
          deux: deux,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ValueListenableBuilder(
                  valueListenable: _bas,
                  builder: (context, bas, _) => ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    // En arrivant de l'accueil, la suite vient d'en dessous.
                    clipBehavior: PorteeNuit.enRouteDe(context)
                        ? Clip.none
                        : Clip.hardEdge,
                    padding: EdgeInsets.only(
                      bottom: widget.bas == null && bas == null
                          ? MediaQuery.paddingOf(context).bottom
                          : 0,
                    ),
                    children: [
                      if (widget.fenetre != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: NuitMesures.espace,
                          ),
                          child: KeyedSubtree(
                            key: _fenetre,
                            child: widget.fenetre!,
                          ),
                        ),
                      ...widget.enfants,
                    ],
                  ),
                ),
              ),
              if (widget.bas != null) widget.bas!,
              TraceNuit(
                PieceNuit.barre,
                child: ValueListenableBuilder(
                  valueListenable: _bas,
                  builder: (context, bas, _) => BarreNuit(
                    child: bas == null
                        ? null
                        : MorceauNuit(PieceNuit.contenuBarre, child: bas.$2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ce que l'onglet ouvert met en bas de la fiche. Hors d'une fiche, ou quand
/// l'onglet est caché : dessous, ou rien.
class BasNuit extends StatefulWidget {
  const BasNuit({required this.bas, required this.child, super.key});

  final Widget? bas;
  final Widget child;

  @override
  State<BasNuit> createState() => _BasNuitState();
}

class _BasNuitState extends State<BasNuit> {
  _FicheNuitState? _fiche;
  final _moi = Object();

  void _montre(Widget? bas) {
    final fiche = _fiche;
    if (fiche == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!fiche.mounted) return;
      if (mounted && bas != null) {
        fiche._bas.value = (_moi, bas);
      } else if (identical(fiche._bas.value?.$1, _moi)) {
        fiche._bas.value = null;
      }
    });
  }

  @override
  void dispose() {
    _montre(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _fiche = context.findAncestorStateOfType<_FicheNuitState>();
    if (_fiche == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [widget.child, BarreNuit(child: widget.bas)],
      );
    }
    _montre(Visibility.of(context) ? widget.bas : null);
    return widget.child;
  }
}

/// La bulle qui reste en bas de l'écran. Elle grandit ou s'en va sans que la
/// page saute.
class BarreNuit extends StatelessWidget {
  const BarreNuit({
    required this.child,
    this.teinte = NuitTeinte.ardoise,
    super.key,
  });

  final Widget? child;
  final NuitTeinte teinte;

  static const _marge = EdgeInsets.fromLTRB(
    NuitMesures.espace,
    0,
    NuitMesures.espace,
    NuitMesures.espace,
  );

  @override
  Widget build(BuildContext context) => NuitHauteur(
        child: child == null
            ? const SizedBox(width: double.infinity)
            : SafeArea(
                top: false,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Ce qui défile s'efface juste avant la bulle.
                    Positioned(
                      left: 0,
                      right: 0,
                      top: -18,
                      height: 18,
                      child: MorceauNuit(
                        PieceNuit.fonduBarre,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  NuitCouleurs.sol.withValues(alpha: 0),
                                  NuitCouleurs.sol,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Padding(
                        padding: _marge,
                        child: SousLeMot(
                          ecart: 10,
                          child: MorceauNuit(
                            PieceNuit.barre,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: teinte.fond,
                                borderRadius: BorderRadius.circular(
                                  NuitMesures.rayonBulle,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: _marge + const EdgeInsets.all(10),
                      child: child,
                    ),
                  ],
                ),
              ),
      );
}

/// Glisse un peu de côté quand on change d'onglet : vers la gauche si le
/// nouveau est plus loin.
class GlisseOnglet extends StatefulWidget {
  const GlisseOnglet({required this.onglet, required this.child, super.key});

  final int onglet;
  final Widget child;

  @override
  State<GlisseOnglet> createState() => _GlisseOngletState();
}

class _GlisseOngletState extends State<GlisseOnglet>
    with SingleTickerProviderStateMixin {
  late final _mouvement = AnimationController(
    vsync: this,
    duration: NuitMouvement.duree,
    value: 1,
  );
  double _sens = 1;

  @override
  void didUpdateWidget(covariant GlisseOnglet old) {
    super.didUpdateWidget(old);
    if (old.onglet == widget.onglet || NuitMouvement.calme(context)) return;
    _sens = widget.onglet > old.onglet ? 1 : -1;
    _mouvement.forward(from: 0);
  }

  @override
  void dispose() {
    _mouvement.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _mouvement,
        child: widget.child,
        builder: (context, child) {
          final v = NuitMouvement.doux.transform(_mouvement.value);
          return Opacity(
            opacity: v.clamp(0, 1),
            child: Transform.translate(
              offset: Offset(_sens * 26 * (1 - v), 0),
              child: child,
            ),
          );
        },
      );
}

/// Au bas de l'effectif, chez un joueur : la liste d'attente du club.
class VoirListeNuit extends StatelessWidget {
  const VoirListeNuit({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
          NuitMesures.espace,
          0,
          NuitMesures.espace,
          NuitMesures.espace,
        ),
        child: MergeSemantics(
          child: Semantics(
            button: true,
            child: NuitAppui(
              onTap: onTap,
              echelle: 1,
              rayon: 24,
              child: Ink(
                decoration: BoxDecoration(
                  color: NuitTeinte.ardoise.fond,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 9, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Voir la liste d’attente',
                            style: NuitTexte.texte,
                          ),
                        ),
                        const Icon(
                          NuitIcones.suiv,
                          size: 22,
                          color: NuitCouleurs.gris,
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

/// Ta réponse, en bas de l'onglet Info : Présent ou Absent, ou le message qui
/// les remplace. Rien si tu n'as pas à répondre à ce match.
class MaReponseNuit extends ConsumerWidget {
  const MaReponseNuit({required this.matchId, super.key});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      BarreNuit(teinte: NuitTeinte.vert, child: _contenu(ref));

  Widget? _contenu(WidgetRef ref) {
    if (!ref.watch(sportsManagementEnabledProvider)) return null;
    final info = ref.watch(matchInfoProvider(matchId)).valueOrNull;
    final kickoff = info?.kickoffAt;
    final maintenant = ServerClock.now();
    if (info == null ||
        kickoff == null ||
        info.isCancelled ||
        info.isFinished ||
        // Un quart d'heure avant, l'effectif ne bouge plus.
        !maintenant.isBefore(matchLiveOpensAt(kickoff))) {
      return null;
    }
    final reponse = ref.watch(myMatchAvailabilityProvider(matchId));
    // Rien ne se lit : l'onglet le dit déjà, avec son bouton « Réessayer ».
    if (reponse.hasError &&
        ref.watch(matchDetailedInfoProvider(matchId)).hasError) {
      return null;
    }
    final mienne = reponse.valueOrNull;
    final indisponible = mienne != null && mienne.isUnavailablePeriod;
    final ouverture = mienne?.opensAt.toUtc() ??
        info.availabilityOpensAt?.toUtc() ??
        matchFeaturesOpenAt(kickoff);
    if (maintenant.isBefore(ouverture) &&
        !indisponible &&
        !(mienne?.canRespond ?? false)) {
      return MorceauNuit(
        PieceNuit.reponse,
        rang: 2,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              spacing: 9,
              children: [
                const Icon(
                  NuitIcones.hourglass,
                  size: 24,
                  color: NuitCouleurs.encre,
                ),
                Expanded(
                  child: Text(
                    nuitOuverture(
                      ouverture.toClub(),
                      AppFormats.time(ouverture),
                      pronos: !info.isInternal &&
                          (ref.watch(
                                clubModuleStateProvider(ClubModule.predictions),
                              ) ??
                              true),
                    ),
                    style: NuitTexte.texte,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    // La réponse se charge, a échoué (elle le dit), ou est possible.
    final repond = reponse.when(
      loading: () => true,
      error: (_, __) => true,
      data: (v) => v != null && (v.canRespond || indisponible),
    );
    return repond
        ? MatchAvailabilitySelector(matchId: matchId, dansUneBarre: true)
        : null;
  }
}
