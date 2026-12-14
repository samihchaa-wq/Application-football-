import 'package:flutter/material.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/pf_card_border.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/calendar_scoreline.dart'
    show calendarFixtureScoreWeight;
import 'package:petit_filet/core/widgets/fixture_score.dart';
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
    this.dayActions,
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

  /// Petits boutons (cloche, crayon admin) rangés en bas de la bulle de la
  /// date, pour laisser toute la largeur de l'autre bulle aux équipes et à
  /// Présent / Absent.
  final List<Widget>? dayActions;

  /// Phrase lue par un lecteur d'écran : type, date, adversaire, lieu.
  final String? semanticLabel;

  /// Score (déjà dans l'ordre du match) ou tiret, au milieu de la rencontre.
  static Widget fixtureCenter(String text, {required Color color}) =>
      FixtureScore(
        text: text,
        color: color,
        fontSize: 14,
        fontWeight: calendarFixtureScoreWeight,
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
    // Chaque nom est coupé en 2 lignes équilibrées au plus, puis rétréci si
    // besoin pour tenir sans « … ». La place de 2 lignes est toujours
    // réservée : toutes les cartes ont la même hauteur, quel que soit le nom.
    final teamLineHeight = MediaQuery.textScalerOf(context).scale(14 * 1.15);
    Widget team(String name) => SizedBox(
          height: teamLineHeight * 2,
          child: Center(
            // Nom très long : 2 lignes puis « … », jamais rétréci à 5 px.
            child: name.length > 28
                ? Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: text.bodyLarge?.copyWith(
                      color: strikeTitle
                          ? AppTheme.textSecondary
                          : AppTheme.textPrimary,
                      fontSize: 13,
                      height: 1.15,
                      fontWeight: FontWeight.w400,
                    ),
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _balancedLines(name),
                      textAlign: TextAlign.center,
                      style: text.bodyLarge?.copyWith(
                        color: strikeTitle
                            ? AppTheme.textSecondary
                            : AppTheme.textPrimary,
                        fontSize: 14,
                        height: 1.15,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
          ),
        );
    final isFixture = homeName != null && awayName != null;

    final dayBubble = Container(
      width: 78,
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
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
        children: [
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                      color: AppTheme.textPrimary,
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
            ),
          ),
          // Cloche et crayon : petits, côte à côte, dans la place qui reste
          // sous la date (la date garde le centre de la bulle).
          if (dayActions != null && dayActions!.isNotEmpty)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final action in dayActions!)
                    SizedBox.square(
                      dimension: 34,
                      child: FittedBox(
                        child: SizedBox.square(dimension: 40, child: action),
                      ),
                    ),
                ],
              ),
            ),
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
              if (trailing != null && !isFixture) ...[
                const SizedBox(width: 6),
                trailing!,
              ],
            ],
          ),
          // Hors rencontre (événement), la mention reste sous le titre.
          if (note != null && !isFixture)
            SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  note!,
                  textAlign: TextAlign.center,
                  style: text.labelMedium?.copyWith(
                    color: noteColor ?? AppTheme.textSecondary,
                    fontSize: 12.5,
                    height: 1.25,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ),
          if (actions != null) ...[const SizedBox(height: 8), actions!],
        ],
      ),
    );

    final body =
        onTap == null ? matchBody : InkWell(onTap: onTap, child: matchBody);
    // Le type du match (et « Match annulé » si besoin) a sa propre bande,
    // avec le crayon admin : plus sombre que le match, centrée, en blanc.
    final typeBand = !isFixture || (note == null && trailing == null)
        ? null
        : Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: 8,
              vertical: trailing == null ? 4 : 0,
            ),
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                Colors.black.withValues(alpha: .2),
                surface,
              ),
              border: Border(top: BorderSide(color: border, width: 1.2)),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (note != null)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: trailing == null ? 0 : 24,
                    ),
                    child: Text(
                      note!,
                      textAlign: TextAlign.center,
                      style: text.labelMedium?.copyWith(
                        color: noteColor ?? AppTheme.textPrimary,
                        fontSize: 12,
                        height: 1.2,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                if (trailing != null)
                  // Bande fine : le crayon (prévu pour 40 px) est réduit à 22.
                  Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox.square(
                      dimension: 22,
                      child: FittedBox(child: trailing!),
                    ),
                  ),
              ],
            ),
          );

    // L'adresse a sa propre bande, plus sombre, collée sous la bulle du
    // match : toujours en dessous, même avec Présent / Absent.
    final addressBand = addressText == null
        ? null
        : Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                Colors.black.withValues(alpha: .34),
                surface,
              ),
              border: Border(top: BorderSide(color: border, width: 1.2)),
            ),
            child: InkWell(
              onTap: onAddressTap ?? onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: addressText,
              ),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: body),
          if (typeBand != null) typeBand,
          if (addressBand != null) addressBand,
        ],
      ),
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

/// Coupe un nom long en 2 lignes de longueurs voisines (aux espaces).
String _balancedLines(String name) {
  final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
  final words = clean.split(' ');
  if (clean.length <= 12 || words.length < 2) return clean;
  var best = clean;
  var bestMax = clean.length;
  for (var k = 1; k < words.length; k++) {
    final a = words.sublist(0, k).join(' ');
    final b = words.sublist(k).join(' ');
    final longest = a.length > b.length ? a.length : b.length;
    if (longest < bestMax) {
      bestMax = longest;
      best = '$a\n$b';
    }
  }
  return best;
}
