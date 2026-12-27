import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';

/// État d'un indicateur : vert, orange, rouge, ou « pas mesuré ».
enum CockpitKind { ok, warn, bad, unknown }

Color cockpitColor(CockpitKind kind) => switch (kind) {
      CockpitKind.ok => AppTheme.success,
      CockpitKind.warn => AppTheme.warning,
      CockpitKind.bad => AppTheme.error,
      CockpitKind.unknown => AppTheme.textFaint,
    };

class StatusDot extends StatelessWidget {
  const StatusDot(this.kind, {super.key});

  final CockpitKind kind;

  @override
  Widget build(BuildContext context) {
    final color = cockpitColor(kind);
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: kind == CockpitKind.unknown
            ? null
            : [BoxShadow(color: color.withValues(alpha: .6), blurRadius: 8)],
      ),
    );
  }
}

/// Tuile « un service, une valeur ». Touchable quand [onTap] est donné.
class CockpitTile extends StatelessWidget {
  const CockpitTile({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.kind,
    this.onTap,
    super.key,
  });

  final String title;
  final String value;
  final String subtitle;
  final CockpitKind kind;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final warn = kind == CockpitKind.warn || kind == CockpitKind.bad;
    return Material(
      color: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color:
              warn ? cockpitColor(kind).withValues(alpha: .5) : Colors.white10,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textFaint,
                      ),
                    ),
                  ),
                  StatusDot(kind),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 24,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textFaint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grille de tuiles : 2 colonnes sur téléphone, 3 sur grand écran.
class CockpitGrid extends StatelessWidget {
  const CockpitGrid({required this.tiles, super.key});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 720 ? 3 : 2;
          const gap = 12.0;
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final tile in tiles) SizedBox(width: width, child: tile),
            ],
          );
        },
      );
}

class CockpitCard extends StatelessWidget {
  const CockpitCard({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 1.4,
                    color: AppTheme.textFaint,
                  ),
                ),
              ),
              ...children,
            ],
          ),
        ),
      );
}

class CockpitRow extends StatelessWidget {
  const CockpitRow(this.label, this.value, {this.kind, super.key});

  final String label;
  final String value;
  final CockpitKind? kind;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: AppTheme.textSecondary),
              ),
            ),
            if (kind != null) ...[
              Padding(
                padding: const EdgeInsets.only(top: 5, right: 8),
                child: StatusDot(kind!),
              ),
            ],
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      );
}

/// Anneau de jauge : [fraction] entre 0 et 1, texte au centre.
class RingGauge extends StatelessWidget {
  const RingGauge({
    required this.fraction,
    required this.center,
    required this.label,
    this.color = AppTheme.success,
    super.key,
  });

  final double fraction;
  final String center;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 84,
          height: 84,
          child: CustomPaint(
            painter: _RingPainter(fraction.clamp(0, 1).toDouble(), color),
            child: Center(
              child: Text(
                center,
                style: const TextStyle(
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppTheme.textFaint),
        ),
      ],
    );
  }

  Widget _nuit() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 76,
            child: CustomPaint(
              painter: _RingPainter(
                fraction.clamp(0, 1).toDouble(),
                color,
                fond: NuitCouleurs.sol,
                trait: 7,
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(center, style: NuitTexte.petit.enDemi),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          NuitEquilibre(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: NuitTexte.petit.enGris,
            ),
          ),
        ],
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(
    this.fraction,
    this.color, {
    this.fond = Colors.white12,
    this.trait = 8,
  });

  final Color fond;
  final double trait;

  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = trait;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = fond;
    canvas.drawArc(arc, 0, math.pi * 2, false, track);
    if (fraction <= 0) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke
      ..color = color;
    // Un trait minimal reste visible pour une valeur très basse.
    final sweep = math.max(fraction, .02) * math.pi * 2;
    canvas.drawArc(arc, -math.pi / 2, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color;
}

/// Pastille « Non relié » / « Indisponible ».
class NotLinkedChip extends StatelessWidget {
  const NotLinkedChip(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: AppTheme.warning.withValues(alpha: .5)),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppTheme.warning),
        ),
      );
}
