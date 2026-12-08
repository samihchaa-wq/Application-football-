import 'package:flutter/material.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/pf_card_border.dart';

/// Bulle commune des écrans : un bandeau titre sombre (comme les cartes du
/// Calendrier), puis un corps teinté avec un liseré clair. La couleur dit le
/// sens (marine = championnat, bleu clair = amical, or = récompense…).
class PfBubble extends StatelessWidget {
  const PfBubble({
    super.key,
    required this.surface,
    required this.border,
    required this.title,
    required this.child,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.fromLTRB(14, 12, 14, 12),
  });

  final Color surface;
  final Color border;

  /// Titre du bandeau, en capitales espacées.
  final String title;

  /// Mention à droite du bandeau (type de match, date…).
  final String? trailing;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final band = Container(
      color: Colors.black.withValues(alpha: .24),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: AppTheme.displayFont,
              fontSize: 12,
              fontWeight: FontWeight.w400,
              letterSpacing: 1.4,
              height: 1.1,
              color: border,
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                trailing!,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelMedium?.copyWith(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ],
      ),
    );
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        band,
        Padding(padding: padding, child: child),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: surface,
      shape: PfCardBorder(
        radius: AppTheme.radiusMd,
        borderColor: border,
        borderWidth: 1.2,
        flat: true,
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}
