import 'package:flutter/material.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/pf_card_border.dart';

/// Ligne serrée du Défilé : une seule forme pour tous les rendez-vous.
///
/// Ligne 1 : date, heure et adversaire. Ligne 2 : adresse. À droite : le score
/// coloré d'un match joué, ou ce que le joueur peut faire (Présent / Absent,
/// cloche, options admin). La couleur de fond et le liseré disent le type
/// (championnat, amical, entre nous, événement), comme sur les anciennes cartes.
class CalendarCompactRow extends StatelessWidget {
  const CalendarCompactRow({
    super.key,
    required this.surface,
    required this.border,
    required this.date,
    required this.title,
    this.address,
    this.onAddressTap,
    this.onTap,
    this.score,
    this.scoreColor,
    this.note,
    this.noteColor,
    this.strikeTitle = false,
    this.trailing,
    this.semanticLabel,
  });

  final Color surface;
  final Color border;
  final String date;
  final String title;
  final String? address;
  final VoidCallback? onAddressTap;
  final VoidCallback? onTap;

  /// Score déjà mis en forme (« 3 – 1 »), pour un match joué.
  final String? score;
  final Color? scoreColor;

  /// Mention courte sous le titre (« Match annulé »).
  final String? note;
  final Color? noteColor;
  final bool strikeTitle;

  /// Actions à droite du score (boutons Présent / Absent, cloche, options).
  final Widget? trailing;

  /// Phrase lue par un lecteur d'écran : type, date, adversaire, lieu.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cleanAddress = address?.trim();
    final hasAddress = cleanAddress != null && cleanAddress.isNotEmpty;
    final addressText = hasAddress
        ? Text(
            cleanAddress,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.labelMedium?.copyWith(
              color: AppTheme.textSecondary,
              fontSize: 12,
              height: 1.15,
              fontWeight: FontWeight.w400,
            ),
          )
        : null;

    final body = Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Date et adversaire sur une même ligne quand ils tiennent ;
              // sinon (nom long, texte agrandi) l'adversaire passe dessous
              // au lieu de déborder.
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    date,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      letterSpacing: .3,
                      height: 1.15,
                      color: border,
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyLarge?.copyWith(
                      color: AppTheme.textPrimary,
                      fontSize: 15,
                      height: 1.15,
                      fontWeight: FontWeight.w400,
                      decoration:
                          strikeTitle ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ],
              ),
              if (note != null)
                Text(
                  note!,
                  style: text.labelMedium?.copyWith(
                    color: noteColor ?? AppTheme.textSecondary,
                    fontSize: 12,
                    height: 1.15,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              if (addressText != null) ...[
                const SizedBox(height: 3),
                if (onAddressTap == null)
                  addressText
                else
                  InkWell(onTap: onAddressTap, child: addressText),
              ],
            ],
          ),
        ),
        if (score != null) ...[
          const SizedBox(width: 8),
          Text(
            score!,
            style: TextStyle(
              fontFamily: AppTheme.displayFont,
              fontSize: 22,
              fontWeight: FontWeight.w400,
              height: 1.1,
              color: scoreColor ?? AppTheme.textPrimary,
            ),
          ),
        ],
        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
      ],
    );

    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
        child: body,
      ),
    );

    final card = Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: surface,
      shape: PfCardBorder(
        radius: AppTheme.radiusSm,
        borderColor: border,
        borderWidth: 1.2,
        flat: true,
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
    final label = semanticLabel;
    if (label == null) return card;
    return Semantics(label: label, child: card);
  }
}
