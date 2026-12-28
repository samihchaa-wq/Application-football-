import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/utils/homonyms.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:petit_filet/features/admin/presentation/admin_profile_policy.dart';
import 'package:petit_filet/features/admin/presentation/ballon_dor_admin.dart';
import 'package:petit_filet/features/admin/presentation/season_recap_settings.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/notifications/presentation/notification_seen_marker.dart';
import 'package:petit_filet/features/players/data/member_contacts_repository.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/players/presentation/member_contact_dialog.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:petit_filet/features/players/presentation/club_roster_page.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/features/players/presentation/players_registry_page.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/copy_link_or_show.dart';
import 'package:petit_filet/features/admin/presentation/expired_invite_notice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/dispose_with.dart';
import 'package:petit_filet/core/theme/pf_button_styles.dart';
import 'package:petit_filet/features/auth/presentation/two_factor_prompt.dart';

part 'admin_season_section.dart';
part 'admin_profiles_section_v2.dart';
part 'admin_profile_actions.dart';
part 'admin_profile_dialogs.dart';
part 'admin_membres_nuit.dart';

enum _UsersSection { validated, pending }

/// Effectif du club : les comptes et les fiches joueurs de la saison.
class AdminPage extends ConsumerStatefulWidget {
  const AdminPage({super.key});

  @override
  ConsumerState<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends ConsumerState<AdminPage> {
  // Tant que l'admin n'a pas choisi : « En attente » s'il y a des inscriptions
  // à valider, sinon « Validés ».
  _UsersSection? _usersSection;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return _MembresNuit(
        choisie: _usersSection,
        surChoix: (value) => setState(() => _usersSection = value),
      );
    }
    return Scaffold(
      appBar: PfAppBar(title: const Text('Effectif')),
      body: _AdminDashboardBody(
        builder: (dashboard) => _UsersAdminSection(
          dashboard: dashboard,
          selected: _usersSection,
          onSelected: (value) => setState(() => _usersSection = value),
        ),
      ),
    );
  }
}

Future<void> _copieLienInscription(BuildContext context, WidgetRef ref) async {
  // Même bouton que dans l'administration d'origine, mais l'invitation doit
  // rester propre au club courant de Petit Filet.
  final String link;
  try {
    final club = await ref.read(clubRepositoryProvider).fetchMyClub();
    if (club.inviteCodeIsExpired()) {
      if (context.mounted) await showExpiredInviteNotice(context);
      return;
    }
    link = club.inviteLink;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Le lien d’inscription n’a pas pu être préparé.'),
        ),
      );
    }
    return;
  }
  if (!context.mounted) return;
  // Copie refusée par le navigateur : le lien s'affiche pour être copié à la
  // main.
  await copyLinkOrShow(
    context,
    link: link,
    title: 'Lien d’inscription',
    copiedMessage: NouveauDesign.actif
        ? 'Lien d’inscription copié. Partage-le sur WhatsApp.'
        : 'Lien d’inscription copié — partage-le sur WhatsApp.',
  );
}

/// L'effectif de la saison ouverte, croisé avec les comptes : chaque compte
/// affiche sa fiche joueur, et les fiches sans compte restent visibles.
({
  _EffectifContext? effectif,
  AsyncValue<List<RosterPlayer>>? lecture,
  Map<String, RosterPlayer> parCompte,
}) _croiseEffectif(WidgetRef ref) {
  final seasonId = ref.watch(openSeasonIdProvider).asData?.value;
  final lecture = seasonId == null ? null : ref.watch(rosterProvider(seasonId));
  final roster = lecture?.asData?.value;
  return (
    effectif: seasonId == null || roster == null
        ? null
        : _EffectifContext(seasonId: seasonId, roster: roster),
    lecture: lecture,
    parCompte: {
      for (final player in roster ?? const <RosterPlayer>[])
        if (player.linkedProfileId != null) player.linkedProfileId!: player,
    },
  );
}

/// « En attente » s'ouvre tout seul quand quelqu'un attend.
_UsersSection _sectionVue(_UsersSection? choisie, AdminProfileGroups groups) =>
    choisie ??
    (groups.pending.isNotEmpty
        ? _UsersSection.pending
        : _UsersSection.validated);

Map<String, String> _nomsMembres(List<AdminProfileItem> profiles) =>
    distinctNamesById(
      profiles,
      id: (profile) => profile.id,
      name: (profile) => profile.displayName,
      whenShared: (profile) => profile.fullName,
    );

Future<void> _relitMembres(WidgetRef ref) async {
  final seasonId = ref.read(openSeasonIdProvider).asData?.value;
  ref.invalidate(adminDashboardProvider);
  ref.invalidate(openSeasonIdProvider);
  if (seasonId != null) ref.invalidate(rosterProvider(seasonId));
  await ref.read(adminDashboardProvider.future);
}

/// Charge le tableau d'administration, avec attente et nouvel essai.
class _AdminDashboardBody extends ConsumerWidget {
  const _AdminDashboardBody({required this.builder});

  final Widget Function(AdminDashboardData dashboard) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardAsync = ref.watch(adminDashboardProvider);
    return dashboardAsync.when(
      loading: () => const Center(child: PfProgressIndicator()),
      error: (error, _) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Impossible de charger l’administration. ${humanizeError(error)}',
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => ref.invalidate(adminDashboardProvider),
            child: const Text('Réessayer'),
          ),
        ],
      ),
      data: builder,
    );
  }
}

class _UsersAdminSection extends ConsumerWidget {
  const _UsersAdminSection({
    required this.dashboard,
    required this.selected,
    required this.onSelected,
  });

  final AdminDashboardData dashboard;
  final _UsersSection? selected;
  final ValueChanged<_UsersSection> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = groupAdminProfiles(dashboard.profiles);
    final selected = _sectionVue(this.selected, groups);
    final profiles =
        selected == _UsersSection.validated ? groups.validated : groups.pending;
    final emptyMessage = selected == _UsersSection.validated
        ? 'Aucun compte validé.'
        : 'Aucun compte en attente.';

    final (:effectif, lecture: rosterState, parCompte: rosterByProfileId) =
        _croiseEffectif(ref);
    final playersWithoutAccount = selected == _UsersSection.validated
        ? (effectif?.roster ?? const <RosterPlayer>[])
            .where((player) => player.linkedProfileId == null)
            .toList()
        : const <RosterPlayer>[];
    final memberNames = _nomsMembres(profiles);
    final playerNames = rosterNames(playersWithoutAccount);

    return RefreshIndicator(
      onRefresh: () => _relitMembres(ref),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
        children: [
          // Retour à la ligne plutôt qu'un lien coupé au bord (375 px).
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Toujours affiché (grisé le temps du chargement) : sinon il
              // apparaissait après 1 s et poussait l'autre bouton.
              OutlinedButton(
                onPressed: effectif == null
                    ? null
                    : () => showRosterPlayerDialog(
                          context,
                          ref,
                          seasonId: effectif.seasonId,
                        ),
                child: const Text('Ajouter un joueur sans compte'),
              ),
              OutlinedButton(
                onPressed: () => _copieLienInscription(context, ref),
                child: const Text('Lien d’inscription'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // « Nouveau compte en attente » devient lu ici, et de nouveau à
          // chaque inscription reçue ou traitée pendant que la page est
          // ouverte (d'où la clé).
          NotificationSeenMarker(
            key: ValueKey('pending-signups-${groups.pending.length}'),
            kinds: const ['admin_pending_signup'],
            child: _SegmentedBar<_UsersSection>(
              selected: selected,
              onSelected: onSelected,
              items: [
                (_UsersSection.validated, 'Validés'),
                (
                  _UsersSection.pending,
                  groups.pending.isEmpty
                      ? 'En attente'
                      : 'En attente (${groups.pending.length})',
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (selected == _UsersSection.validated && rosterState != null)
            if (rosterState.hasError)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'Effectif indisponible : '
                  '${humanizeError(rosterState.error!)}',
                ),
              ),
          if (profiles.isEmpty && playersWithoutAccount.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(emptyMessage),
              ),
            )
          else ...[
            ...profiles.map(
              (profile) => _ProfileCard(
                profile: profile,
                name: memberNames[profile.id]!,
                effectif: effectif,
                rosterPlayer: rosterByProfileId[profile.id],
              ),
            ),
            if (effectif != null)
              for (final (title, isActive) in const [
                ('Dans l’effectif, sans compte', true),
                ('Hors effectif, sans compte', false),
              ])
                if (playersWithoutAccount
                    .any((p) => p.isActive == isActive)) ...[
                  const SizedBox(height: 8),
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  for (final player in playersWithoutAccount)
                    if (player.isActive == isActive)
                      _RosterOnlyCard(
                        player: player,
                        name: playerNames[player.id]!,
                        effectif: effectif,
                      ),
                ],
          ],
        ],
      ),
    );
  }
}

/// Gestion des saisons propre à Petit Filet, isolée de l'écran « Effectif ».
/// L'administration principale reste visuellement identique à l'administration d'origine.
/// On préserve ici la création/clôture de saison nécessaire au multiclub.
class AdminSeasonPage extends ConsumerWidget {
  const AdminSeasonPage({super.key, this.resumesEntry = false});

  /// Page ouverte depuis un ajout en cours (match, événement) : la saison
  /// créée, on revient au formulaire au lieu de partir vers l'effectif.
  final bool resumesEntry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardAsync = ref.watch(adminDashboardProvider);
    void creee() => resumesEntry && context.canPop()
        ? context.pop(true)
        : context.go('/players');
    if (NouveauDesign.actif) {
      return NuitPage(
        titre: 'Saison et cérémonie',
        centre: !dashboardAsync.hasValue,
        enfants: dashboardAsync.when(
          skipLoadingOnReload: true,
          loading: () => [const PfDelayedReveal(child: NuitSeule.attend())],
          error: (error, _) => [
            NuitSeule(
              icone: NuitIcones.sansReseau,
              titre: 'Impossible de charger les saisons',
              texte: humanizeError(error),
              bouton: NuitBouton.noir(
                'Réessayer',
                onTap: () => ref.invalidate(adminDashboardProvider),
              ),
            ),
          ],
          data: (dashboard) => [
            _SeasonCard(
              dashboard: dashboard,
              resumesEntry: resumesEntry,
              onSeasonCreated: creee,
            ),
            const SeasonRecapSettingsCard(),
            const BallonDorAdminSection(),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: PfAppBar(title: const Text('Saison')),
      body: dashboardAsync.when(
        // Un rafraîchissement en arrière-plan ne doit pas remettre la page en
        // haut : on garde la liste affichée pendant le rechargement.
        skipLoadingOnReload: true,
        loading: () => const Center(child: PfProgressIndicator()),
        error: (error, _) => Center(
          child: Text(
            'Impossible de charger les saisons. ${humanizeError(error)}',
          ),
        ),
        data: (dashboard) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _SeasonCard(
              dashboard: dashboard,
              resumesEntry: resumesEntry,
              onSeasonCreated: creee,
            ),
            const SizedBox(height: 16),
            const SeasonRecapSettingsCard(),
            const SizedBox(height: 16),
            const BallonDorAdminSection(),
          ],
        ),
      ),
    );
  }
}

/// Saison ouverte et son effectif, nécessaires aux actions « effectif ».
class _EffectifContext {
  const _EffectifContext({required this.seasonId, required this.roster});

  final String seasonId;
  final List<RosterPlayer> roster;
}

/// Fiche de l'effectif qui n'est reliée à aucun compte.
class _RosterOnlyCard extends StatelessWidget {
  const _RosterOnlyCard({
    required this.player,
    required this.name,
    required this.effectif,
  });

  final RosterPlayer player;
  final String name;
  final _EffectifContext effectif;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: PlayerAvatar(
          photoUrl: player.photoUrl,
          name: player.displayName,
          lastName: player.lastName,
          isGoalkeeper: player.isGoalkeeper,
          size: 40,
        ),
        title: Text(name),
        subtitle: Text(
          [
            if (player.isCoach) 'Coach',
            if (player.isGoalkeeper) 'Gardien',
            'Aucun compte lié',
          ].join(' · '),
        ),
        trailing: RosterPlayerMenu(
          seasonId: effectif.seasonId,
          player: player,
          roster: effectif.roster,
          showTextLabel: true,
        ),
      ),
    );
  }
}

class _SegmentedBar<T> extends StatelessWidget {
  const _SegmentedBar({
    required this.selected,
    required this.onSelected,
    required this.items,
  });

  final T selected;
  final ValueChanged<T> onSelected;
  final List<(T, String)> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .52),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0)
              Container(width: 1, height: 38, color: scheme.outlineVariant),
            Expanded(
              child: InkWell(
                onTap: () => onSelected(items[index].$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                  color: selected == items[index].$1
                      ? scheme.primaryContainer
                      : Colors.transparent,
                  child: Text(
                    items[index].$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: selected == items[index].$1
                              ? FontWeight.w400
                              : FontWeight.w400,
                          // Même rouge que tous les onglets de l'appli.
                          color: selected == items[index].$1
                              ? AppTheme.primaryBright
                              : scheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
