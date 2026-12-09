import 'package:flutter/material.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/widgets/pf_bubble.dart';

/// Groupe fixe d'un formulaire de match : une bulle à bandeau titre sombre,
/// comme les cartes de l'Accueil et du Calendrier. Jamais repliée : aucun
/// appui de plus pour atteindre un champ.
class MatchFormSection extends StatelessWidget {
  const MatchFormSection({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return PfBubble(
      surface: CalendarCardPalette.matchSurface('championnat'),
      border: CalendarCardPalette.matchBorder('championnat'),
      title: title.toUpperCase(),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

/// Compact tap target used to place Date and Heure side by side while keeping
/// the same wheel-picker interaction as before.
class MatchFormPickerTile extends StatelessWidget {
  const MatchFormPickerTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final String value;
  final IconData? icon;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(11, 10, 8, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.65),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  const Icon(Icons.unfold_more_outlined, size: 18),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
