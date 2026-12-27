import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/platform/domain/platform_cash.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/sign_out_confirmation.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/data/platform_repository.dart';
import 'package:petit_filet/features/profile/presentation/two_factor_page.dart';
import 'package:petit_filet/features/platform/data/platform_services_repository.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_views.dart';
import 'package:petit_filet/features/platform/domain/platform_services.dart';
import 'package:petit_filet/features/platform/domain/platform_snapshot.dart';
import 'package:petit_filet/features/platform/presentation/platform_alerts_panel.dart';
import 'package:petit_filet/features/platform/presentation/platform_billing_panel.dart';
import 'package:petit_filet/features/platform/presentation/platform_cash_section.dart';
import 'package:petit_filet/features/platform/presentation/platform_settings_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'platform_control_nuit.dart';

const _sections = ['Accueil', 'Services', 'Clubs', 'Risques', 'Plus'];
const _shortSections = _sections;
const _icons = [
  Icons.space_dashboard_outlined,
  Icons.widgets_outlined,
  Icons.groups_outlined,
  Icons.warning_amber_outlined,
  Icons.more_horiz,
];
const _servicesSection = 1;
const _clubsSection = 2;
const _risksSection = 3;
const _moreSection = 4;

/// Separate from the team shell: never changes team, role or JWT metadata.
class PlatformControlPage extends ConsumerStatefulWidget {
  const PlatformControlPage({super.key});

  @override
  ConsumerState<PlatformControlPage> createState() =>
      _PlatformControlPageState();
}

class _PlatformControlPageState extends ConsumerState<PlatformControlPage>
    with WidgetsBindingObserver {
  int _section = 0;
  String? _selectedTeamId;
  String? _serviceId;

  /// Page ouverte depuis « Plus » : `cash` ou `settings`.
  String? _morePage;
  PlatformClubFilter _filter = PlatformClubFilter.all;
  PlatformClubSort _sort = PlatformClubSort.nextDue;
  final _search = TextEditingController();
  bool _obscured = false;
  Timer? _refresh;

  /// Nouveau design : les pages d'avant, pour le retour.
  final _pile = <_Lieu>[];

  void _redessine(VoidCallback change) => setState(change);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startRefresh();
  }

  void _startRefresh() {
    _refresh?.cancel();
    _refresh = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && !_obscured) {
        ref.invalidate(platformSnapshotProvider);
        ref.invalidate(platformServicesProvider);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Do not keep showing a privileged snapshot after background/resume.
    final obscured = state != AppLifecycleState.resumed;
    if (!mounted) return;
    _refresh?.cancel();
    ref.invalidate(platformSnapshotProvider);
    ref.invalidate(platformServicesProvider);
    setState(() => _obscured = obscured);
    if (!obscured) _startRefresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refresh?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _navigate(int index) => setState(() {
        _section = index;
        _selectedTeamId = null;
        _serviceId = null;
        _morePage = null;
      });

  void _openService(String id) => setState(() {
        _section = _servicesSection;
        _selectedTeamId = null;
        _morePage = null;
        _serviceId = id;
      });

  void _openMore(String page) => setState(() {
        _section = _moreSection;
        _selectedTeamId = null;
        _serviceId = null;
        _morePage = page;
      });

  void _openClubs(PlatformClubFilter filter, {PlatformClubSort? sort}) =>
      setState(() {
        _section = _clubsSection;
        _selectedTeamId = null;
        _filter = filter;
        if (sort != null) _sort = sort;
      });

  void _openTeam(String id) => setState(() => _selectedTeamId = id);

  /// Fiche d'un club depuis la Caisse ou « À faire ».
  void _openClub(String id) => setState(() {
        _section = _clubsSection;
        _selectedTeamId = id;
      });

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final snapshotAsync = ref.watch(platformSnapshotProvider);
    // Les rubriques n'apparaissent qu'une fois l'accès confirmé par le
    // serveur : un compte refusé ne voyait pas les données, mais gardait la
    // barre « À faire / Clubs / Caisse / Réglages » sous le message de refus.
    final accessGranted = auth.hasSession &&
        !auth.isLoading &&
        snapshotAsync.hasValue &&
        snapshotAsync.error is! PlatformAccessDenied;
    if (NouveauDesign.actif) {
      return _nuit(auth, snapshotAsync, ouvert: accessGranted);
    }
    const checkingAccess = Center(child: Text('Vérification de l’accès…'));
    final scheme = ColorScheme.fromSeed(
      seedColor: AppTheme.defaultPrimary,
      brightness: Brightness.dark,
    );
    return Theme(
      data: Theme.of(context).copyWith(colorScheme: scheme),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1000;
          return Scaffold(
            appBar: AppBar(
              toolbarHeight: 80,
              automaticallyImplyLeading: false,
              title: Tooltip(
                message: 'Revenir au tableau de bord',
                child: InkWell(
                  key: const Key('platform-home-button'),
                  onTap: () => _navigate(0),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PETIT FILET',
                        style: TextStyle(fontSize: 13, letterSpacing: 2),
                      ),
                      Text('Poste de contrôle',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 20)),
                    ],
                  ),
                ),
              ),
              actions: [
                IconButton(
                  tooltip: 'Actualiser les données',
                  icon: const Icon(Icons.refresh),
                  onPressed: () {
                    ref.invalidate(platformSnapshotProvider);
                    ref.invalidate(platformServicesProvider);
                    ref.invalidate(platformAlertsProvider);
                    ref.invalidate(platformLedgerProvider);
                  },
                ),
                IconButton(
                  tooltip: 'Se déconnecter',
                  icon: const Icon(Icons.logout_outlined),
                  onPressed: () => confirmAndSignOut(context, ref),
                ),
              ],
            ),
            bottomNavigationBar: wide || !accessGranted
                ? null
                : NavigationBar(
                    selectedIndex: _section,
                    onDestinationSelected: _navigate,
                    destinations: List.generate(
                      _sections.length,
                      (i) => NavigationDestination(
                        icon: Icon(_icons[i]),
                        label: _shortSections[i],
                      ),
                    ),
                  ),
            body: Row(
              children: [
                if (wide && accessGranted)
                  NavigationRail(
                    extended: true,
                    selectedIndex: _section,
                    onDestinationSelected: _navigate,
                    destinations: List.generate(
                      _sections.length,
                      (i) => NavigationRailDestination(
                        icon: Icon(_icons[i]),
                        label: Text(_sections[i]),
                      ),
                    ),
                  ),
                Expanded(
                  child: !auth.hasSession || auth.isLoading
                      ? checkingAccess
                      : Stack(
                          fit: StackFit.passthrough,
                          children: [
                            // Cachée, pas retirée : au retour, la période de
                            // la Caisse et la position dans la page restent.
                            Offstage(
                              offstage: _obscured,
                              child: snapshotAsync.when(
                                // Le rafraîchissement automatique (chaque
                                // minute, retour d'onglet) garde la page
                                // affichée.
                                skipLoadingOnRefresh: true,
                                skipLoadingOnReload: true,
                                loading: () => const Center(
                                  child: CircularProgressIndicator(),
                                ),
                                error: (error, _) => _failure(error),
                                data: (snapshot) => _content(snapshot),
                              ),
                            ),
                            if (_obscured) checkingAccess,
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _failure(Object error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                error is PlatformAccessDenied
                    ? Icons.lock_outlined
                    : Icons.cloud_off_outlined,
                size: 40,
              ),
              const SizedBox(height: 16),
              Text(
                error is PlatformAccessDenied
                    ? 'Accès gestionnaire requis'
                    : 'Données indisponibles',
                style: const TextStyle(fontSize: 22),
              ),
              const SizedBox(height: 8),
              Text(
                error is PlatformAccessDenied
                    ? 'Ce compte n’est pas autorisé à consulter le poste de contrôle.'
                    : 'La connexion n’a pas permis de vérifier les données. Réessaie dans un instant.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => ref.invalidate(platformSnapshotProvider),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );

  Widget _content(PlatformSnapshot snapshot) {
    final selected =
        snapshot.teams.where((team) => team.id == _selectedTeamId).firstOrNull;
    final services = ref.watch(platformServicesProvider);
    final String title;
    if (selected != null) {
      title = selected.name;
    } else if (_section == _servicesSection && _serviceId != null) {
      title = cockpitServiceTitle(_serviceId!);
    } else if (_section == _moreSection && _morePage != null) {
      title = _morePage == 'cash' ? 'Caisse' : 'Réglages';
    } else {
      title = _sections[_section];
    }
    final canGoBack = selected == null &&
        ((_section == _servicesSection && _serviceId != null) ||
            (_section == _moreSection && _morePage != null));
    return SingleChildScrollView(
      key: const Key('platform-content'),
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  // La liste des clubs ne fait que lire ; on agit depuis la
                  // fiche d'un club, la Caisse et les Réglages.
                  if (selected == null && _section == _clubsSection)
                    const Chip(
                      avatar: Icon(Icons.visibility_outlined, size: 16),
                      label: Text('Lecture seule'),
                    ),
                ],
              ),
              Text(
                'Données chargées le ${_date(snapshot.fetchedAt)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (canGoBack)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('cockpit-back'),
                    onPressed: () => setState(() {
                      _serviceId = null;
                      _morePage = null;
                    }),
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: const Text('Retour'),
                  ),
                ),
              const SizedBox(height: 24),
              if (selected != null)
                _teamDetail(selected, snapshot.fetchedAt)
              else
                switch (_section) {
                  0 => _dashboard(snapshot, services),
                  _servicesSection => _serviceId == null
                      ? ServicesHub(
                          snapshot: snapshot,
                          services: services,
                          onOpen: _openService,
                        )
                      : ServiceDetail(
                          id: _serviceId!,
                          snapshot: snapshot,
                          services: services,
                        ),
                  _clubsSection => _clubs(snapshot),
                  _risksSection => RisksView(
                      snapshot: snapshot,
                      services: services,
                    ),
                  _ => _more(),
                },
              const SizedBox(height: 24),
              Text(
                'Les données sont revérifiées chaque minute et au retour sur cet écran. '
                'Une mesure manquante n’est jamais remplacée par zéro.',
                style: TextStyle(color: AppTheme.textFaint, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Tableau de bord
  // -------------------------------------------------------------------------

  Widget _more() => switch (_morePage) {
        'cash' => PlatformCashSection(onOpenClub: _openClub),
        'settings' => const PlatformSettingsSection(),
        _ => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  key: const Key('cockpit-more-cash'),
                  leading: const Icon(Icons.point_of_sale_outlined),
                  title: const Text('Caisse'),
                  subtitle: const Text('Registre, avoirs, remboursements'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openMore('cash'),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  key: const Key('cockpit-more-2fa'),
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('Double authentification'),
                  subtitle:
                      const Text('Code demandé avant les actions sensibles'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TwoFactorPage(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  key: const Key('cockpit-more-settings'),
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Réglages'),
                  subtitle: const Text('Offre, tarif, Stripe'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openMore('settings'),
                ),
              ),
            ],
          ),
      };

  Widget _dashboard(
    PlatformSnapshot snapshot,
    AsyncValue<PlatformServices> services,
  ) {
    final totals = snapshot.totals;
    final now = snapshot.fetchedAt;
    final due = snapshot.dueWithin(now, const Duration(days: 30));
    final toDelete = _toDelete(snapshot);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CockpitHomeTiles(
          snapshot: snapshot,
          services: services,
          onOpenService: _openService,
        ),
        const SizedBox(height: 16),
        CockpitGauges(snapshot: snapshot, services: services),
        const SizedBox(height: 24),
        _health(snapshot),
        const SizedBox(height: 24),
        PlatformAlertsPanel(
          onOpenCash: () => _openMore('cash'),
          onOpenSettings: () => _openMore('settings'),
          onOpenClub: _openClub,
        ),
        const SizedBox(height: 24),
        _panel('À traiter', [
          if ((totals.trialsEnding7d ?? 0) > 0)
            _actionTile(
              key: 'platform-todo-trials',
              icon: Icons.hourglass_bottom_outlined,
              color: AppTheme.warning,
              title:
                  '${AppFormats.counted(totals.trialsEnding7d!, 'mois gratuit finit', 'mois gratuits finissent')} cette semaine',
              subtitle:
                  'Les administrateurs ont reçu l’e-mail de rappel 10 jours avant.',
              onTap: () => _openClubs(
                PlatformClubFilter.trial,
                sort: PlatformClubSort.nextDue,
              ),
            ),
          if (due.isNotEmpty) ...[
            ListTile(
              title: const Text('Échéances des 30 prochains jours'),
              subtitle: Text(
                '${AppFormats.counted(due.length, 'club')} · ${_euros(totals.due30dCents)} attendus',
              ),
            ),
            ...due.take(5).map((team) => _dueTile(team, now)),
            if (due.length > 5)
              TextButton(
                onPressed: () => _openClubs(PlatformClubFilter.dueSoon),
                child: Text('Voir les ${due.length} clubs concernés'),
              ),
          ] else
            const ListTile(
              leading: Icon(Icons.event_available_outlined),
              title: Text('Aucune échéance dans les 30 prochains jours'),
            ),
          if ((totals.suspended ?? 0) > 0)
            _actionTile(
              key: 'platform-todo-suspended',
              icon: Icons.pause_circle_outlined,
              color: AppTheme.error,
              title: AppFormats.counted(
                  totals.suspended!, 'club suspendu', 'clubs suspendus'),
              subtitle:
                  'Leurs données sont gardées 3 ans : un paiement noté rouvre l’accès.',
              onTap: () => _openClubs(PlatformClubFilter.suspended),
            ),
          if (toDelete.isNotEmpty)
            _actionTile(
              key: 'platform-todo-delete',
              icon: Icons.delete_outlined,
              color: AppTheme.error,
              title:
                  '${AppFormats.counted(toDelete.length, 'club effacé', 'clubs effacés')} dans moins de 90 jours',
              subtitle:
                  'Impayés depuis presque 3 ans. Un paiement noté annule l’effacement.',
              onTap: () => _openClubs(PlatformClubFilter.suspended),
            ),
        ]),
      ],
    );
  }

  // Santé de l'appli (lecture seule, gestionnaire plateforme uniquement).
  Widget _health(PlatformSnapshot snapshot) {
    final health = snapshot.health;
    final totals = snapshot.totals;
    if (health == null) {
      return _panel('Santé', const [
        ListTile(
          key: Key('platform-health-unavailable'),
          leading: Icon(Icons.error_outline, color: AppTheme.error),
          title: Text('Santé non mesurée'),
          subtitle: Text('Les mesures n’ont pas pu être lues. Réessaie.'),
        ),
      ]);
    }
    final (verdictColor, verdictLabel) = switch (_healthKind(snapshot)) {
      CockpitKind.warn => (AppTheme.warning, 'Orange · à surveiller'),
      CockpitKind.ok => (AppTheme.success, 'Vert · tout va bien'),
      _ => (AppTheme.error, 'Rouge · à regarder'),
    };
    return _panel('Santé', [
      ListTile(
        key: const Key('platform-health-verdict'),
        leading: Icon(Icons.circle, color: verdictColor),
        title: Text(verdictLabel),
        subtitle: Text('Mesuré le ${_date(health.checkedAt)}'),
      ),
      _detail('Tâches en échec (1 h)', _count(health.failedJobs)),
      _detail('Notifications en échec (1 h)', _count(health.failedPush)),
      _detail('Notifications envoyées (1 h)', _count(health.sentPush)),
      _detail(
        'Dernière sauvegarde',
        health.lastBackupAt == null
            ? 'Aucune trouvée'
            : _date(health.lastBackupAt),
      ),
      _detail('Base de données', _megabytes(health.databaseBytes)),
      _detail('Stockage fichiers', _megabytes(health.storageBytes)),
      _detail('Clubs', _count(totals.clubs)),
      _detail('Comptes', _count(totals.members)),
      _detail('Effectif total', _count(totals.players)),
      _detail('Visites aujourd’hui', _count(totals.visitsToday)),
      _detail('Personnes sur 7 jours', _count(totals.people7d)),
    ]);
  }

  Widget _actionTile({
    String? key,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      ListTile(
        key: key == null ? null : Key(key),
        leading: Icon(icon, color: color),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );

  Widget _dueTile(PlatformTeam team, DateTime now) => ListTile(
        key: ValueKey('platform-due-${team.id}'),
        leading: Icon(
          team.isTrial
              ? Icons.card_giftcard_outlined
              : Icons.autorenew_outlined,
          color: _dueColor(team.daysUntilDue(now)),
        ),
        title: Text(team.name),
        subtitle: Text(
          '${team.isTrial ? 'Fin du mois gratuit' : 'Renouvellement'} le ${_day(team.nextDueAt)} '
          '(${formatDueIn(team.daysUntilDue(now))})',
        ),
        trailing: Text(_euros(team.amountDueCents)),
        onTap: () => _openTeam(team.id),
      );

  // -------------------------------------------------------------------------
  // Clubs
  // -------------------------------------------------------------------------

  Widget _clubs(PlatformSnapshot snapshot) {
    final now = snapshot.fetchedAt;
    final clubs = selectPlatformClubs(
      snapshot.teams,
      now: now,
      query: _search.text,
      filter: _filter,
      sort: _sort,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: TextField(
                key: const Key('platform-club-search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Rechercher un club',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: DropdownButton<PlatformClubSort>(
                key: const Key('platform-club-sort'),
                isExpanded: true,
                value: _sort,
                onChanged: (value) {
                  if (value != null) setState(() => _sort = value);
                },
                items: [
                  for (final sort in PlatformClubSort.values)
                    DropdownMenuItem(
                      value: sort,
                      child: Text(
                        'Trier : ${sort.label}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final filter in PlatformClubFilter.values)
              ChoiceChip(
                key: Key('platform-filter-${filter.name}'),
                label: Text(filter.label),
                selected: _filter == filter,
                onSelected: (_) => setState(() => _filter = filter),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
            '${AppFormats.counted(clubs.length, 'club')} sur ${snapshot.teams.length}'),
        const SizedBox(height: 8),
        if (snapshot.teams.isEmpty)
          const _Empty('Aucun club inscrit pour le moment.')
        else if (clubs.isEmpty)
          const _Empty('Aucun club ne correspond à cette recherche.')
        else
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final table = constraints.maxWidth >= 860;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (table) const _ClubHeader(),
                    for (final team in clubs) ...[
                      table ? _clubRow(team, now) : _clubTile(team, now),
                      const Divider(height: 1),
                    ],
                  ],
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _clubRow(PlatformTeam team, DateTime now) {
    final days = team.daysUntilDue(now);
    return InkWell(
      key: ValueKey('platform-team-${team.id}'),
      onTap: () => _openTeam(team.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              flex: _columns[0].$2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(team.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  _StateLabel(team),
                ],
              ),
            ),
            _cell(1, '${_count(team.players)} joueurs',
                '${_count(team.members)} comptes'),
            _cell(2, _rate(team.visitsPerDay), 'par jour'),
            _cell(
                3, formatSeniority(team.createdAt, now), _day(team.createdAt)),
            Expanded(
              flex: _columns[4].$2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_day(team.nextDueAt)),
                  Text(
                    team.nextDueAt == null
                        ? '—'
                        : '${team.isTrial ? 'fin d’essai' : 'renouvellement'} ${formatDueIn(days)}',
                    style: TextStyle(fontSize: 12, color: _dueColor(days)),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: _columns[5].$2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(_euros(team.amountDueCents)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(int column, String value, String detail) => Expanded(
        flex: _columns[column].$2,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (detail.isNotEmpty)
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: AppTheme.textFaint),
              ),
          ],
        ),
      );

  Widget _clubTile(PlatformTeam team, DateTime now) {
    final days = team.daysUntilDue(now);
    return ListTile(
      key: ValueKey('platform-team-${team.id}'),
      onTap: () => _openTeam(team.id),
      title: Text(team.name),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StateLabel(team),
          Text(
            '${_count(team.players)} joueurs · ${_rate(team.visitsPerDay)} visites/jour · '
            'depuis ${formatSeniority(team.createdAt, now).toLowerCase()}',
          ),
          Text(
            team.nextDueAt == null
                ? 'Pas d’échéance'
                : 'Échéance le ${_day(team.nextDueAt)} (${formatDueIn(days)}) · ${_euros(team.amountDueCents)}',
            style: TextStyle(color: _dueColor(days)),
          ),
        ],
      ),
      isThreeLine: true,
      trailing: const Icon(Icons.chevron_right),
    );
  }

  // -------------------------------------------------------------------------
  // Fiche club
  // -------------------------------------------------------------------------

  Widget _teamDetail(PlatformTeam team, DateTime now) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _selectedTeamId = null),
              child: const Text('Retour à la liste'),
            ),
          ),
          _metrics([
            (
              'Prochaine échéance',
              _day(team.nextDueAt),
              team.nextDueAt == null
                  ? 'Aucune'
                  : '${team.isTrial ? 'Fin du mois gratuit' : 'Fin de l’année payée'} · ${formatDueIn(team.daysUntilDue(now))}',
            ),
            (
              'À payer à l’échéance',
              _euros(team.amountDueCents),
              'Tarif ${_euros(team.basePriceCents)} par an',
            ),
            (
              'Visites par jour',
              _rate(team.visitsPerDay),
              '${_count(team.visits30d)} visites sur 30 jours',
            ),
            (
              'Effectif',
              _count(team.players),
              'joueurs · ${_count(team.members)} comptes actifs',
            ),
          ]),
          const SizedBox(height: 16),
          _panel('Fiche club', [
            _detail('Accès', team.statusLabel),
            _detail('Abonnement', team.subscriptionLabel),
            _detail(
              'Sur l’appli depuis',
              '${formatSeniority(team.createdAt, now)} (${_day(team.createdAt)})',
            ),
            _detail('Fin du mois gratuit', _day(team.trialEndsAt)),
            _detail('Fin de l’année payée', _day(team.currentPeriodEnd)),
            _detail('Total payé', _euros(team.paidCents)),
            _detail('Dernier paiement', _day(team.lastPaymentOn)),
            _detail('Personnes venues cette semaine', _count(team.people7d)),
            _detail('Dernière visite', _day(team.lastVisitOn)),
            _detail('Matchs créés', _count(team.matches)),
            if (team.deletionAt != null)
              _detail('Effacement prévu si impayé', _day(team.deletionAt)),
          ]),
          const SizedBox(height: 16),
          PlatformBillingPanel(team: team),
        ],
      );

  Widget _metrics(List<(String, String, String)> values) => LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 850
              ? 4
              : constraints.maxWidth >= 500
                  ? 2
                  : 1;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: values
                .map(
                  (value) => SizedBox(
                    width:
                        (constraints.maxWidth - 12 * (columns - 1)) / columns,
                    child: Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              value.$1,
                              style: const TextStyle(
                                  color: AppTheme.textSecondary),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              value.$2,
                              style: TextStyle(
                                fontSize: value.$2 == 'Non mesuré' ? 22 : 30,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              value.$3,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textFaint,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          );
        },
      );

  Widget _panel(String title, List<Widget> children) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w400),
                ),
              ),
              ...children,
            ],
          ),
        ),
      );

  Widget _detail(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 20,
          runSpacing: 4,
          children: [
            Text(label),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w400)),
          ],
        ),
      );
}

const _columns = [
  ('Club', 5),
  ('Effectif', 3),
  ('Visites', 2),
  ('Ancienneté', 3),
  ('Prochaine échéance', 4),
  ('À payer', 2),
];

class _ClubHeader extends StatelessWidget {
  const _ClubHeader();

  @override
  Widget build(BuildContext context) => Container(
        color: AppTheme.surfaceHigh,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            for (var i = 0; i < _columns.length; i++)
              Expanded(
                flex: _columns[i].$2,
                child: Text(
                  _columns[i].$1,
                  textAlign: i == _columns.length - 1
                      ? TextAlign.end
                      : TextAlign.start,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
          ],
        ),
      );
}

class _StateLabel extends StatelessWidget {
  const _StateLabel(this.team);

  final PlatformTeam team;

  @override
  Widget build(BuildContext context) {
    final (label, kind) = _clubState(team);
    return Text(label,
        style: TextStyle(fontSize: 12, color: cockpitColor(kind)));
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Text(text, textAlign: TextAlign.center),
      );
}

/// Les clubs effacés dans moins de 90 jours.
List<PlatformTeam> _toDelete(PlatformSnapshot snapshot) => snapshot.teams
    .where(
      (team) =>
          team.deletionAt != null &&
          team.deletionAt!.isBefore(
            snapshot.fetchedAt.add(const Duration(days: 90)),
          ),
    )
    .toList();

/// Rouge : sauvegarde absente ou de plus de 36 h. Orange : un échec dans
/// l'heure, ou sauvegarde de plus de 30 h.
CockpitKind _healthKind(PlatformSnapshot snapshot) {
  final health = snapshot.health;
  if (health == null) return CockpitKind.unknown;
  final age = health.lastBackupAt == null
      ? null
      : snapshot.fetchedAt.difference(health.lastBackupAt!);
  if (age == null || age > const Duration(hours: 36)) return CockpitKind.bad;
  final failed = (health.failedJobs ?? 0) + (health.failedPush ?? 0);
  return failed > 0 || age > const Duration(hours: 30)
      ? CockpitKind.warn
      : CockpitKind.ok;
}

(String, CockpitKind) _clubState(PlatformTeam team) =>
    team.status == 'suspended'
        ? ('Suspendu', CockpitKind.bad)
        : team.isTrial
            ? ('Mois gratuit', CockpitKind.warn)
            : team.subscriptionStatus == 'active'
                ? ('Abonné', CockpitKind.ok)
                : (team.subscriptionLabel, CockpitKind.unknown);

Color _dueColor(int? days) {
  if (days == null) return AppTheme.textFaint;
  if (days <= 3) return AppTheme.error;
  if (days <= 10) return AppTheme.warning;
  return AppTheme.textFaint;
}

String _megabytes(int? bytes) =>
    bytes == null ? 'Non mesuré' : '${(bytes / 1048576).round()} Mo';
String _count(int? value) => value == null ? 'Non mesuré' : '$value';
String _euros(int? cents) => cents == null ? 'Non mesuré' : formatEuros(cents);
String _rate(double? value) => value == null
    ? 'Non mesuré'
    : value.toStringAsFixed(1).replaceAll('.', ',');

String _day(DateTime? date) {
  if (date == null) return 'Non renseigné';
  final local = date.toClub();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
}

String _date(DateTime? date) {
  if (date == null) return 'Non renseigné';
  final local = date.toClub();
  return '${_day(date)} à ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
