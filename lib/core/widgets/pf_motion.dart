import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Mouvement de l'appli : sobre, court, jamais en boucle.
///
/// Tout se coupe si le téléphone demande de réduire les animations.
bool pfReduceMotion(BuildContext context) =>
    MediaQuery.maybeOf(context)?.disableAnimations ?? false;

/// Petit retour vibrant au toucher (sans effet sur le web et les appareils
/// sans moteur de vibration).
void pfTapFeedback() => HapticFeedback.selectionClick();

/// Fait apparaître son contenu une seule fois : fondu et montée de 10 px.
/// [index] décale l'entrée des éléments d'une liste (40 ms par rang, plafonné
/// à 8 rangs) pour qu'ils arrivent en cascade et non d'un bloc.
class PfReveal extends StatefulWidget {
  const PfReveal({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<PfReveal> createState() => _PfRevealState();
}

class _PfRevealState extends State<PfReveal>
    with SingleTickerProviderStateMixin {
  static const _base = 260;
  late final AnimationController _controller;
  late final Animation<double> _curve;
  bool _started = false;

  int get _delay => widget.index.clamp(0, 8).toInt() * 40;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _base + _delay),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(_delay / (_base + _delay), 1, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // « Réduire les animations » peut être activé pendant l'entrée : on
    // affiche alors le contenu tout de suite.
    if (pfReduceMotion(context)) {
      _started = true;
      _controller.value = 1;
      return;
    }
    if (_started) return;
    _started = true;
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _curve.value) * 10),
          child: child,
        ),
      ),
    );
  }
}

/// Entier qui monte jusqu'à sa valeur (et glisse d'une valeur à l'autre
/// quand elle change).
class PfCountUp extends StatelessWidget {
  const PfCountUp({super.key, required this.value, this.style, this.semantics});

  final int value;
  final TextStyle? style;
  final String? semantics;

  @override
  Widget build(BuildContext context) {
    final duration = pfReduceMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 600);
    final text = TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.round()}', style: style),
    );
    if (semantics == null) return text;
    return Semantics(
      container: true,
      label: semantics,
      excludeSemantics: true,
      child: text,
    );
  }
}

/// Barre de progression qui se remplit (et se réajuste quand la valeur change).
class PfFillBar extends StatelessWidget {
  const PfFillBar({
    super.key,
    required this.fraction,
    required this.color,
    this.height = 6,
  });

  final double fraction;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final duration = pfReduceMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 600);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: fraction.clamp(0, 1).toDouble()),
        duration: duration,
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: LinearProgressIndicator(
            value: v,
            minHeight: height,
            backgroundColor: Colors.white.withValues(alpha: .08),
            color: color,
          ),
        ),
      ),
    );
  }
}

/// S'enfonce légèrement (0,97) pendant l'appui.
class PfPressable extends StatefulWidget {
  const PfPressable({super.key, required this.child});

  final Widget child;

  @override
  State<PfPressable> createState() => _PfPressableState();
}

class _PfPressableState extends State<PfPressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final still = pfReduceMotion(context);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !still ? .97 : 1,
        duration: still ? Duration.zero : const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
