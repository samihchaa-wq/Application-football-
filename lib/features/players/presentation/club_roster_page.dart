import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/utils/homonyms.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_skeleton.dart';
import 'package:petit_filet/features/players/data/member_contacts_repository.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Effectif de la saison en lecture seule, pour tous les membres : nom et
/// photo. Le téléphone n'est montré qu'aux administrateurs (et à soi-même).
/// Les admins modifient l'effectif depuis leur propre écran.
class ClubRosterPage extends ConsumerWidget {
  const ClubRosterPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seasonAsync = ref.watch(openSeasonIdProvider);
    return Scaffold(
      appBar: PfAppBar(title: const Text('Effectif')),
      body: seasonAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: PfSkeleton.rows(itemCount: 8),
        ),
        error: (error, _) => PfErrorRetry(
          message: humanizeError(error),
          onRetry: () => ref.invalidate(openSeasonIdProvider),
        ),
        data: (seasonId) => seasonId == null
            ? const Center(
                child: PfEmptyState(
                  icon: Icons.calendar_month_outlined,
                  title: 'Aucune saison ouverte',
                ),
              )
            : _RosterList(seasonId: seasonId),
      ),
    );
  }
}

class _RosterList extends ConsumerWidget {
  const _RosterList({required this.seasonId});

  final String seasonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rosterAsync = ref.watch(rosterProvider(seasonId));
    // Sans coordonnées (erreur réseau), la liste s'affiche quand même.
    final contactsAsync = ref.watch(clubMemberContactsProvider);
    final contacts = contactsAsync.asData?.value ?? const {};
    final isAdmin = ref.watch(isAdminViewProvider);
    final contactsFailed = contactsAsync.hasError;

    return rosterAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: PfSkeleton.rows(itemCount: 8),
      ),
      error: (error, _) => PfErrorRetry(
        message: humanizeError(error),
        onRetry: () => ref.invalidate(rosterProvider(seasonId)),
      ),
      data: (all) {
        final players = [
          for (final player in all)
            if (player.isActive) player,
        ]..sort(
            (a, b) => compareNames(a.displayName, b.displayName),
          );
        if (players.isEmpty) {
          return const Center(
            child: PfEmptyState(
              icon: Icons.groups_outlined,
              title: 'Effectif vide',
            ),
          );
        }
        final names = distinctNamesById(
          players,
          id: (player) => player.id,
          name: (player) => player.displayName,
          whenShared: (player) => statisticsName(
            player.displayName,
            lastInitial: player.lastName,
            isHomonym: true,
          ),
        );
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(rosterProvider(seasonId));
            ref.invalidate(clubMemberContactsProvider);
            await ref.read(rosterProvider(seasonId).future);
          },
          child: ListView.separated(
            key: const Key('club-roster-list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            itemCount: players.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final player = players[index];
              final details = player.linkedProfileId == null
                  ? null
                  : contacts[player.linkedProfileId];
              return _PlayerTile(
                player: player,
                name: names[player.id]!,
                details: details,
                isAdmin: isAdmin,
                contactsFailed: contactsFailed,
              );
            },
          ),
        );
      },
    );
  }
}

class _PlayerTile extends StatelessWidget {
  const _PlayerTile({
    required this.player,
    required this.name,
    required this.details,
    required this.isAdmin,
    required this.contactsFailed,
  });

  final RosterPlayer player;

  /// Nom affiché, avec l'initiale du nom de famille pour deux homonymes.
  final String name;
  final PrivateDetails? details;
  final bool isAdmin;
  final bool contactsFailed;

  Future<void> _call(BuildContext context, String phone) async {
    final uri =
        Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[ .()-]'), ''));
    final opened = await launchUrl(uri).catchError((_) => false);
    if (opened || !context.mounted) return;
    // Pas d'appli téléphone (ordinateur) : on copie le numéro.
    await Clipboard.setData(ClipboardData(text: phone));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Numéro copié : $phone')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = details?.phone;
    final role = [
      if (player.isGoalkeeper) 'Gardien',
      if (player.isCoach) 'Coach',
    ].join(' · ');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: ExcludeSemantics(
        child: PlayerAvatar(
          photoUrl: player.photoUrl,
          name: player.displayName,
          lastName: player.lastName,
          isGoalkeeper: player.isGoalkeeper,
          size: 44,
        ),
      ),
      title: Text(name),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (role.isNotEmpty)
            Text(role, style: TextStyle(color: AppTheme.textFaint)),
          if (phone != null) Text(phone),
          // Un joueur ne voit pas le numéro des autres : on ne dit pas
          // « pas de coordonnées », ce serait faux.
          if (phone == null && (isAdmin || contactsFailed))
            Text(
              contactsFailed
                  ? 'Numéros indisponibles pour le moment'
                  : 'Aucun numéro renseigné',
              style: TextStyle(color: AppTheme.textFaint),
            ),
        ],
      ),
      trailing: phone == null
          ? null
          : IconButton(
              tooltip: 'Appeler $name',
              icon: const Icon(Icons.phone_outlined),
              onPressed: () => _call(context, phone),
            ),
    );
  }
}
