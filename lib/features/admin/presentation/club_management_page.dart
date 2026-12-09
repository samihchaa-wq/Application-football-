import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_bubble.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';

/// Point d'entrée de l'espace gestionnaire : quatre bulles, une ligne par
/// sujet. Chaque ligne ouvre l'écran qui existait déjà.
class ClubManagementPage extends ConsumerWidget {
  const ClubManagementPage({super.key});

  static const double _maxWidth = 760;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(adminDashboardProvider).valueOrNull;
    String? seasonName;
    for (final season in dashboard?.seasons ?? const <AdminSeasonItem>[]) {
      if (season.status == 'open') {
        seasonName = season.name;
        break;
      }
    }
    final seasonValue =
        dashboard == null ? null : (seasonName ?? 'Aucune saison ouverte');

    return Scaffold(
      appBar: PfAppBar(title: const Text('Gestion du club')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: ListView(
            key: const Key('club-management-list'),
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 24),
            children: [
              _Group(
                title: 'Club',
                rows: [
                  _Row(
                    key: const Key('management-settings'),
                    label: 'Réglages du club',
                    onTap: () => context.push('/admin/club'),
                  ),
                  _Row(
                    key: const Key('management-kits'),
                    label: 'Maillots',
                    onTap: () => context.push('/admin/club/maillots'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _Group(
                title: 'Effectif et saison',
                rows: [
                  _Row(
                    key: const Key('management-roster'),
                    label: 'Effectif',
                    onTap: () => context.push('/admin'),
                  ),
                  _Row(
                    key: const Key('management-season'),
                    label: 'Saison',
                    value: seasonValue,
                    onTap: () => context.push('/admin/season'),
                  ),
                  _Row(
                    key: const Key('management-history'),
                    label: 'Ajouter des matchs passés',
                    onTap: () => context.push('/admin/history'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _Group(
                title: 'Équipes et stades',
                rows: [
                  _Row(
                    key: const Key('management-teams'),
                    label: 'Équipes adverses',
                    onTap: () => _openTeamsStadiums(
                      context,
                      ref,
                      '/admin/stadiums',
                    ),
                  ),
                  _Row(
                    key: const Key('management-venues'),
                    label: 'Stades du club',
                    onTap: () => _openTeamsStadiums(
                      context,
                      ref,
                      '/admin/stadiums?onglet=stades',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _Group(
                title: 'Abonnement et données',
                rows: [
                  _Row(
                    key: const Key('management-subscription'),
                    label: 'Abonnement',
                    onTap: () => context.push('/admin/abonnement'),
                  ),
                  _Row(
                    key: const Key('management-license'),
                    label: 'Licence',
                    onTap: () => context.push('/admin/licence'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _openTeamsStadiums(
  BuildContext context,
  WidgetRef ref,
  String location,
) async {
  await context.push(location);
  if (!context.mounted) return;
  // Rafraîchir les cartes de matchs après une modification.
  try {
    await ref.read(matchesControllerProvider.notifier).load(
          allSeasons: true,
          forceRefresh: true,
        );
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(humanizeError(error))),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.rows});

  final String title;
  final List<_Row> rows;

  @override
  Widget build(BuildContext context) {
    return PfBubble(
      surface: CalendarCardPalette.matchSurface('championnat'),
      border: CalendarCardPalette.matchBorder('championnat'),
      title: title.toUpperCase(),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 14),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.label, required this.onTap, this.value});

  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      title: Text(label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: AppTheme.textSecondary),
              ),
            ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: onTap,
    );
  }
}
