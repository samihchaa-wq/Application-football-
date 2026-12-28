import 'package:petit_filet/core/theme/app_theme.dart';
import 'dart:math' as math;

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/home/presentation/home_zone.dart'
    show matchFromHistory, teamStreaks;
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:petit_filet/features/statistics/presentation/statistics_offline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'team_statistics_nuit.dart';

const _teamGreen = AppTheme.resultWin;
const _teamYellow = AppTheme.resultDraw;
const _teamRed = AppTheme.resultLoss;

class TeamStatisticsPanel extends ConsumerWidget {
  const TeamStatisticsPanel({required this.period, super.key});

  final StatisticsPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataAsync = ref.watch(teamStatisticsPeriodProvider(period));

    Future<void> refresh() async {
      ref.invalidate(teamStatisticsPeriodProvider(period));
      await ref.read(teamStatisticsPeriodProvider(period).future);
    }

    refreshStatisticsWhenOnline(ref, teamStatisticsPeriodProvider(period));
    final offline = watchStatisticsOffline(ref);
    final s = dataAsync.valueOrNull;
    return s == null
        ? statistiquesAbsentesNuit(dataAsync, offline, refresh)
        : _EquipeNuit(s, derniers: period == StatisticsPeriod.current);
  }
}

/// Pourcentages entiers dont la somme fait toujours 100 (méthode du plus
/// fort reste), pour ne jamais afficher 68 % + 15 % + 18 % = 101 %.
List<int> _roundedPercents(List<int> values) {
  final total = values.fold<int>(0, (sum, value) => sum + value);
  if (total == 0) return [for (final _ in values) 0];
  final exact = [for (final value in values) value * 100 / total];
  final rounded = [for (final value in exact) value.floor()];
  final byRemainder = List.generate(values.length, (index) => index)
    ..sort(
      (a, b) => (exact[b] - rounded[b]).compareTo(exact[a] - rounded[a]),
    );
  var missing = 100 - rounded.fold<int>(0, (sum, value) => sum + value);
  for (final index in byRemainder) {
    if (missing == 0) break;
    rounded[index]++;
    missing--;
  }
  return rounded;
}

/// Un seul anneau découpé en victoires, nuls et défaites, dans cet ordre.
class _ResultsDonutPainter extends CustomPainter {
  const _ResultsDonutPainter({
    required this.values,
    required this.trackColor,
    this.colors = _colors,
    this.gap = .04,
  });

  final List<int> values;
  final Color trackColor;
  final List<Color> colors;

  /// Le petit espace entre deux parts, en radians.
  final double gap;

  static const _colors = [_teamGreen, _teamYellow, _teamRed];

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    final strokeWidth = side * .12;
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    ).deflate(strokeWidth / 2);
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = color;

    canvas.drawArc(rect, 0, math.pi * 2, false, stroke(trackColor));

    final total = values.fold<int>(0, (sum, value) => sum + value);
    if (total == 0) return;
    final visible = values.where((value) => value > 0).length;
    // Un petit espace sépare les parts, sauf quand une seule existe.
    final gap = visible > 1 ? this.gap : 0.0;
    var start = -math.pi / 2;
    for (var index = 0; index < values.length; index++) {
      if (values[index] == 0) continue;
      final sweep = math.pi * 2 * values[index] / total;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(0.0, sweep - gap),
        false,
        stroke(colors[index]),
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_ResultsDonutPainter oldDelegate) =>
      oldDelegate.trackColor != trackColor ||
      oldDelegate.values.length != values.length ||
      [
        for (var index = 0; index < values.length; index++)
          oldDelegate.values[index] != values[index],
      ].contains(true);
}

String _moyenne(double value) => value.toStringAsFixed(2).replaceAll('.', ',');

/// Une colonne par écart, de la plus large défaite à la plus large
/// victoire réellement observées, en passant toujours par le nul.
List<_MarginBucket> _barresPour(Map<int, int> distribution) {
  final observed = [
    for (final entry in distribution.entries)
      if (entry.value > 0) entry.key,
  ];
  final lowest = observed.fold<int>(0, math.min);
  final highest = observed.fold<int>(0, math.max);

  return [
    for (var margin = lowest; margin <= highest; margin++)
      _MarginBucket(
        '${margin.abs()}',
        distribution[margin] ?? 0,
        margin < 0
            ? _teamRed
            : margin == 0
                ? _teamYellow
                : _teamGreen,
      ),
  ];
}

class _MarginBucket {
  const _MarginBucket(this.label, this.count, this.color);

  final String label;
  final int count;
  final Color color;
}

/// « 1 matchs sans victoire » : accord au singulier (0 aussi).
String _streakLabel(TeamStreak streak, String label) => streak.length <= 1
    ? label
        .replaceFirst('matchs', 'match')
        .replaceFirst('défaites', 'défaite')
        .replaceFirst('victoires', 'victoire')
    : label;
