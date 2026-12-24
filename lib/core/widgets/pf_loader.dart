import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Barre de progression réservée au démarrage de l'application.
///
/// C'est le seul indicateur de chargement visuel autorisé dans l'application.
class PfStartupProgressBar extends StatelessWidget {
  const PfStartupProgressBar({
    super.key,
    this.width = 132,
    this.semanticLabel = 'Démarrage de l’application',
  });

  final double width;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      liveRegion: true,
      child: ExcludeSemantics(
        child: SizedBox(
          width: width,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 4,
              backgroundColor: AppTheme.primaryBright.withValues(alpha: 0.2),
              color: AppTheme.accent,
            ),
          ),
        ),
      ),
    );
  }
}

/// Délai avant d'afficher un indicateur d'attente : une réponse rapide ne
/// fait ainsi jamais clignoter l'écran.
const Duration pfLoadingRevealDelay = Duration(milliseconds: 400);

/// Affiche [child] seulement une fois [delay] écoulé.
class PfDelayedReveal extends StatefulWidget {
  const PfDelayedReveal({
    super.key,
    required this.child,
    this.delay = pfLoadingRevealDelay,
  });

  final Widget child;
  final Duration delay;

  @override
  State<PfDelayedReveal> createState() => _PfDelayedRevealState();
}

class _PfDelayedRevealState extends State<PfDelayedReveal> {
  Timer? _timer;
  late bool _visible = widget.delay == Duration.zero;

  @override
  void initState() {
    super.initState();
    if (!_visible) {
      _timer = Timer(widget.delay, () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _visible ? widget.child : const SizedBox.shrink();
}

/// Barre fine d'attente, annoncée aux lecteurs d'écran.
class _PfThinBar extends StatelessWidget {
  const _PfThinBar({
    required this.width,
    required this.semanticLabel,
    this.message,
  });

  final double? width;
  final String semanticLabel;
  final String? message;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return Semantics(
        label: semanticLabel,
        liveRegion: true,
        child: ExcludeSemantics(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                NuitAttend(taille: (width ?? 100) < 80 ? 18 : 30),
                if (message != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    message!,
                    textAlign: TextAlign.center,
                    style: NuitTexte.texte.enGris,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    // Center : sans lui, un parent à taille imposée (ex. un bloc de 96 px de
    // haut dans une carte) étirait la barre en énorme gélule.
    final bar = Center(
      child: SizedBox(
        width: width,
        height: 3,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            minHeight: 3,
            backgroundColor: AppTheme.primaryBright.withValues(alpha: 0.2),
            color: AppTheme.accent,
          ),
        ),
      ),
    );
    return Semantics(
      label: semanticLabel,
      liveRegion: true,
      child: ExcludeSemantics(
        child: message == null
            ? bar
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  bar,
                  const SizedBox(height: 10),
                  Text(
                    message!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
      ),
    );
  }
}

/// Indicateur de chargement après le démarrage : une barre fine, affichée
/// seulement si l'attente dépasse [pfLoadingRevealDelay] (immédiate pour un
/// bouton, qui doit répondre au toucher).
class PfLoader extends StatelessWidget {
  const PfLoader.page({
    super.key,
    this.message,
    this.semanticLabel = 'Chargement de la page',
  })  : size = 92,
        _delay = pfLoadingRevealDelay;

  const PfLoader.inline({
    super.key,
    this.message,
    this.semanticLabel = 'Chargement en cours',
  })  : size = 58,
        _delay = pfLoadingRevealDelay;

  const PfLoader.button({
    super.key,
    this.semanticLabel = 'Action en cours',
  })  : size = 32,
        message = null,
        _delay = Duration.zero;

  final double size;
  final String? message;
  final String semanticLabel;
  final Duration _delay;

  @override
  Widget build(BuildContext context) => PfDelayedReveal(
        delay: _delay,
        child: _PfThinBar(
          width: size + 40,
          semanticLabel: semanticLabel,
          message: message,
        ),
      );
}

/// Remplacement compatible des anciens [CircularProgressIndicator].
///
/// Les valeurs déterminées (statistique, jauge) s'affichent telles quelles.
/// Un indicateur indéterminé devient une barre fine après 400 ms.
class PfProgressIndicator extends StatelessWidget {
  const PfProgressIndicator({
    super.key,
    this.value,
    this.backgroundColor,
    this.color,
    this.valueColor,
    this.strokeWidth = 4,
    this.strokeAlign = 0,
    this.semanticsLabel,
    this.semanticsValue,
    this.strokeCap,
    this.constraints,
    this.padding,
    this.year2023,
  });

  final double? value;
  final Color? backgroundColor;
  final Color? color;
  final Animation<Color?>? valueColor;
  final double strokeWidth;
  final double strokeAlign;
  final String? semanticsLabel;
  final String? semanticsValue;
  final StrokeCap? strokeCap;
  final BoxConstraints? constraints;
  final EdgeInsetsGeometry? padding;
  final bool? year2023;

  @override
  Widget build(BuildContext context) {
    if (value == null) {
      // Petit indicateur dans un bouton (trait fin) : le bouton change déjà de
      // libellé et se désactive, pas de barre en plus.
      if (strokeWidth <= 2) return const SizedBox.shrink();
      return PfDelayedReveal(
        child: _PfThinBar(
          width: 40,
          semanticLabel: semanticsLabel ?? 'Chargement en cours',
        ),
      );
    }

    return CircularProgressIndicator(
      value: value,
      backgroundColor: backgroundColor,
      color: color,
      valueColor: valueColor,
      strokeWidth: strokeWidth,
      strokeAlign: strokeAlign,
      semanticsLabel: semanticsLabel,
      semanticsValue: semanticsValue,
      strokeCap: strokeCap,
      constraints: constraints,
      padding: padding,
    );
  }
}

/// Barre déterminée telle quelle ; barre indéterminée : barre fine après
/// 400 ms.
class PfLinearProgressIndicator extends StatelessWidget {
  const PfLinearProgressIndicator({
    super.key,
    this.value,
    this.backgroundColor,
    this.color,
    this.valueColor,
    this.minHeight,
    this.semanticsLabel,
    this.semanticsValue,
    this.borderRadius,
    this.stopIndicatorColor,
    this.stopIndicatorRadius,
    this.trackGap,
    this.year2023,
  });

  final double? value;
  final Color? backgroundColor;
  final Color? color;
  final Animation<Color?>? valueColor;
  final double? minHeight;
  final String? semanticsLabel;
  final String? semanticsValue;
  final BorderRadiusGeometry? borderRadius;
  final Color? stopIndicatorColor;
  final double? stopIndicatorRadius;
  final double? trackGap;
  final bool? year2023;

  @override
  Widget build(BuildContext context) {
    if (value == null) {
      return PfDelayedReveal(
        child: _PfThinBar(
          width: null,
          semanticLabel: semanticsLabel ?? 'Chargement en cours',
        ),
      );
    }

    return LinearProgressIndicator(
      value: value,
      backgroundColor: backgroundColor,
      color: color,
      valueColor: valueColor,
      minHeight: minHeight,
      semanticsLabel: semanticsLabel,
      semanticsValue: semanticsValue,
    );
  }
}
