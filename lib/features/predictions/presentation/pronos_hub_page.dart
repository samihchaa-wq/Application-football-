import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/utils/ranking.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_skeleton.dart';
import 'package:petit_filet/core/widgets/sticky_header_table.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/presentation/badge_display_scope.dart';
import 'package:petit_filet/features/badges/presentation/name_with_badges.dart';
import 'package:petit_filet/features/matches/presentation/calendar_matches_view.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
import 'package:petit_filet/features/players/presentation/photo_membre.dart';
import 'package:petit_filet/features/players/presentation/player_card_link.dart';
import 'package:petit_filet/features/predictions/data/leaderboard_repository.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'pronos_hub_ranking_sections.dart';
part 'pronos_hub_components.dart';
part 'pronos_hub_nuit.dart';

enum _PronosCategory { matches, general }

class PronosHubPage extends ConsumerStatefulWidget {
  const PronosHubPage({super.key, this.initialCategory, this.focusMatchId});

  final String? initialCategory;

  /// Match sur lequel ouvrir le calendrier, sinon le dernier match joué.
  final String? focusMatchId;

  @override
  ConsumerState<PronosHubPage> createState() => _PronosHubPageState();
}

class _PronosHubPageState extends ConsumerState<PronosHubPage> {
  late _PronosCategory _category;

  @override
  void initState() {
    super.initState();
    _category = _categoryFrom(widget.initialCategory);
  }

  @override
  void didUpdateWidget(covariant PronosHubPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCategory != widget.initialCategory) {
      _category = _categoryFrom(widget.initialCategory);
    }
  }

  _PronosCategory _categoryFrom(String? value) {
    return switch (value) {
      'general' => _PronosCategory.general,
      _ => _PronosCategory.matches,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return switch (_category) {
        _PronosCategory.matches =>
          CalendrierNuit(focusMatchId: widget.focusMatchId),
        _PronosCategory.general => const NuitPage(
            titre: 'Classements',
            corps: _GeneralRankingsSection(),
          ),
      };
    }
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final content = switch (_category) {
      _PronosCategory.matches =>
        CalendarMatchesView(focusMatchId: widget.focusMatchId),
      _PronosCategory.general => const _GeneralRankingsSection(),
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: PfAppBar(
        title: switch (_category) {
          _PronosCategory.matches => const Text('Calendrier'),
          _PronosCategory.general => const Text('Classements'),
        },
        actions: pfHomeActions(context),
      ),
      body: Material(
        type: MaterialType.transparency,
        child: AnimatedSwitcher(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 240),
          reverseDuration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            final offset = Tween<Offset>(
              begin: const Offset(.025, 0),
              end: Offset.zero,
            ).animate(animation);
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(position: offset, child: child),
            );
          },
          child: KeyedSubtree(
            key: ValueKey(_category),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Panneau de classement réutilisable dans l'onglet Stats.
class RankingsPanel extends StatelessWidget {
  const RankingsPanel({super.key, this.period});

  final StatisticsPeriod? period;

  @override
  Widget build(BuildContext context) {
    return _GeneralRankingsSection(
      badgeSize: statisticsBadgeSize,
      period: period,
    );
  }
}
