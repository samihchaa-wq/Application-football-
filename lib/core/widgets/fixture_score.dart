import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/count_up.dart';

/// Score (« 2 – 0 ») ou simple tiret d'une rencontre « Club — Adversaire ».
///
/// Il a la taille des noms des équipes. Le tiret est dessiné au milieu de la
/// ligne : score et tiret restent alignés avec les noms.
class FixtureScore extends StatelessWidget {
  const FixtureScore({
    super.key,
    required this.text,
    required this.color,
    this.fontSize = 17,
    this.fontWeight,
    this.countUp = false,
  });

  /// « 2 – 0 » (déjà dans l'ordre du match) ou « — » quand il n'y a pas de score.
  final String text;
  final Color color;
  final double fontSize;

  /// Les chiffres défilent de 0 au score à l'affichage (Accueil).
  final bool countUp;

  /// Sans valeur : la graisse du thème, comme les noms des équipes.
  final FontWeight? fontWeight;

  static final _dash = RegExp(r'\s*[–—-]\s*');

  @override
  Widget build(BuildContext context) {
    final parts = text.trim().split(_dash);
    final hasScore = parts.length == 2 && parts[0].isNotEmpty;
    // Même police, même taille et même graisse que les noms des équipes.
    final digitStyle =
        (Theme.of(context).textTheme.titleMedium ?? const TextStyle()).copyWith(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: 1.15,
      color: color,
    );
    Widget digits(String s) => countUp
        ? CountUpText(s, style: digitStyle)
        : Text(s, maxLines: 1, softWrap: false, style: digitStyle);
    final bar = Container(
      width: fontSize * (hasScore ? .6 : 1.0),
      height: 2,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
    final gap = SizedBox(width: fontSize * .4);
    return Semantics(
      label: hasScore ? '${parts[0]} à ${parts[1]}' : 'contre',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: hasScore
            ? [digits(parts[0]), gap, bar, gap, digits(parts[1])]
            : [bar],
      ),
    );
  }
}
