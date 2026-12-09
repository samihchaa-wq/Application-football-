import 'package:flutter/widgets.dart';

/// Texte dont les nombres « défilent » de 0 à leur valeur à l'affichage.
/// Les autres caractères restent fixes ; sans nombre ou animations
/// désactivées par le système, le texte s'affiche tel quel.
class CountUpText extends StatelessWidget {
  const CountUpText(
    this.text, {
    super.key,
    this.suffix = '',
    this.style,
    this.textAlign,
    this.duration = const Duration(milliseconds: 700),
  });

  final String text;

  /// Fin de texte qui ne défile pas (ex. « /14 »).
  final String suffix;
  final TextStyle? style;
  final TextAlign? textAlign;
  final Duration duration;

  static final _number = RegExp(r'\d+');

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final matches = _number.allMatches(text).toList();
    if (reduce || matches.isEmpty) {
      return Text('$text$suffix', style: style, textAlign: textAlign);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        final b = StringBuffer();
        var last = 0;
        for (final m in matches) {
          b.write(text.substring(last, m.start));
          final target = int.parse(m.group(0)!);
          b.write((target * t).round());
          last = m.end;
        }
        b.write(text.substring(last));
        b.write(suffix);
        return Text(b.toString(), style: style, textAlign: textAlign);
      },
    );
  }
}
