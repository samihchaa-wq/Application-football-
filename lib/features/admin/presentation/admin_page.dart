import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/utils/homonyms.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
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
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/copy_link_or_show.dart';
import 'package:petit_filet/features/admin/presentation/expired_invite_notice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/dispose_with.dart';
import 'package:petit_filet/features/auth/presentation/two_factor_prompt.dart';

part 'admin_season_section.dart';
part 'admin_profiles_section_v2.dart';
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
    return _MembresNuit(
      choisie: _usersSection,
      surChoix: (value) => setState(() => _usersSection = value),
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
    copiedMessage: 'Lien d’inscription copié. Partage-le sur WhatsApp.',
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
}

/// Saison ouverte et son effectif, nécessaires aux actions « effectif ».
class _EffectifContext {
  const _EffectifContext({required this.seasonId, required this.roster});

  final String seasonId;
  final List<RosterPlayer> roster;
}
