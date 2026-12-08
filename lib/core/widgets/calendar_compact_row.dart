import 'package:flutter/material.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/pf_card_border.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';

/// Ligne du Défilé : deux bulles côte à côte, pour tous les rendez-vous.
///
/// À gauche une petite bulle avec le jour, la date (JJ/MM/AA) et l'heure. À
/// droite la bulle du rendez-vous : adversaire, adresse en entier, et sur une
/// ligne à part ce que le joueur peut faire (cloche, Présent / Absent). Le
/// score coloré d'un match joué ou les options admin se posent en haut à
/// droite. La couleur de fond et le liseré disent le type (championnat,
/// amical, entre nous, événement), comme sur les anciennes cartes.
class CalendarCompactRow extends StatelessWidget {
  const CalendarCompactRow({
    super.key,
    required this.surface,
    required this.border,
    required this.when,
    required this.title,
    this.showTime = true,
    this.homeName,
    this.awayName,
    this.center,
    this.address,
    this.onAddressTap,
    this.onTap,
    this.score,
    this.scoreColor,
    this.note,
    this.noteColor,
    this.strikeTitle = false,
    this.trailing,
    this.actions,
    this.semanticLabel,
  });

  final Color surface;
  final Color border;

  /// Moment du rendez-vous ; la bulle de gauche en tire jour, date et heure.
  final DateTime when;

  /// Faux pour une archive sans heure connue : la bulle n'affiche pas d'heure.
  final bool showTime;
  final String title;

  /// Rencontre « Club — Adversaire » dans l'ordre du match (domicile à
  /// gauche). Quand les deux noms sont donnés, ils remplacent [title] et
  /// [score], et [center] (score ou tiret) tombe au milieu de la ligne.
  final String? homeName;
  final String? awayName;
  final Widget? center;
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

  /// En haut à droite de la bulle, après le score (options admin, cloche).
  final Widget? trailing;

  /// Ligne d'actions sous l'adresse (cloche à gauche, Présent / Absent à
  /// droite). Absente : la bulle ne réserve aucune place pour elle.
  final Widget? actions;

  /// Phrase lue par un lecteur d'écran : type, date, adversaire, lieu.
  final String? semanticLabel;

  /// Score (déjà dans l'ordre du match) ou tiret, au milieu de la rencontre.
  static Widget fixtureCenter(String text, {required Color color}) => Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontFamily: AppTheme.displayFont,
          fontSize: 22,
          fontWeight: FontWeight.w400,
          height: 1.1,
          color: color,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cleanAddress = address?.trim();
    final hasAddress = cleanAddress != null && cleanAddress.isNotEmpty;
    final addressText = hasAddress
        ? Text(
            cleanAddress,
            style: text.labelMedium?.copyWith(
              color: AppTheme.textSecondary,
              fontSize: 12.5,
              height: 1.25,
              fontWeight: FontWeight.w400,
            ),
          )
        : null;

    // Pas de CalendarTeamName ici : il mesure sa largeur dans un
    // LayoutBuilder, que l'IntrinsicHeight de la ligne ne sait pas calculer.
    Widget team(String name) => Text(
          name,
          textAlign: TextAlign.center,
          style: text.bodyLarge?.copyWith(
            color: strikeTitle ? AppTheme.textSecondary : AppTheme.textPrimary,
            fontSize: 15,
            height: 1.15,
            fontWeight: FontWeight.w400,
          ),
        );

    final dayBubble = Container(
      width: 84,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: ShapeDecoration(
        color: Color.alphaBlend(Colors.black.withValues(alpha: .28), surface),
        shape: PfCardBorder(
          radius: AppTheme.radiusSm,
          borderColor: border,
          borderWidth: 1.2,
          flat: true,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${AppFormats.weekdayShort(when).toUpperCase()}.',
            maxLines: 1,
            style: TextStyle(
              fontFamily: AppTheme.displayFont,
              fontSize: 13,
              fontWeight: FontWeight.w400,
              letterSpacing: 1.2,
              height: 1.1,
              color: border,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              AppFormats.calendarDayNumeric(when),
              maxLines: 1,
              style: const TextStyle(
                fontFamily: AppTheme.displayFont,
                fontSize: 16,
                fontWeight: FontWeight.w400,
                height: 1.1,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          if (showTime) ...[
            const SizedBox(height: 2),
            Text(
              AppFormats.hourMinute(when.toClub()),
              maxLines: 1,
              style: text.labelMedium?.copyWith(
                color: AppTheme.textSecondary,
                fontSize: 13,
                height: 1.1,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ],
      ),
    );

    final matchBody = Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (homeName != null && awayName != null)
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: Center(child: team(homeName!))),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: center ?? const SizedBox.shrink(),
                      ),
                      Expanded(child: Center(child: team(awayName!))),
                    ],
                  ),
                )
              else
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyLarge?.copyWith(
                      color: AppTheme.textPrimary,
                      fontSize: 16,
                      height: 1.2,
                      fontWeight: FontWeight.w400,
                      decoration:
                          strikeTitle ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
              if (score != null && homeName == null) ...[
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
          ),
          if (note != null)
            Text(
              note!,
              style: text.labelMedium?.copyWith(
                color: noteColor ?? AppTheme.textSecondary,
                fontSize: 12.5,
                height: 1.25,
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
          if (actions != null) ...[const SizedBox(height: 8), actions!],
        ],
      ),
    );

    final matchBubble = Card(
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
      child:
          onTap == null ? matchBody : InkWell(onTap: onTap, child: matchBody),
    );

    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            dayBubble,
            const SizedBox(width: 10),
            Expanded(child: matchBubble),
          ],
        ),
      ),
    );
    final label = semanticLabel;
    if (label == null) return row;
    return Semantics(label: label, child: row);
  }
}
