import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Message vide, informatif, positif ou d'erreur cohérent dans l'application.
class PfEmptyState extends StatelessWidget {
  const PfEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.compact = false,
    this.tone = PfEmptyTone.neutral,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  final bool compact;
  final PfEmptyTone tone;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return Center(
        child: NuitSeule(
          icone: tone == PfEmptyTone.alert ? NuitIcones.erreur : icon,
          titre: title,
          texte: (message?.trim().isEmpty ?? true) ? null : message,
          bouton: action,
        ),
      );
    }
    final theme = Theme.of(context);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final accent = switch (tone) {
      PfEmptyTone.neutral => AppTheme.primaryBright,
      PfEmptyTone.success => AppTheme.success,
      PfEmptyTone.warning => AppTheme.warning,
      PfEmptyTone.alert => theme.colorScheme.error,
    };
    final badge = compact ? 54.0 : 76.0;
    final iconSize = compact ? 27.0 : 36.0;

    final content = Semantics(
      container: true,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 18 : 24,
          vertical: compact ? 20 : 40,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: badge,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: accent.withValues(alpha: .22),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: .08),
                          blurRadius: 24,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Icon(icon, size: iconSize, color: accent),
                  ),
                ),
                SizedBox(height: compact ? 14 : 20),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: (compact
                          ? theme.textTheme.titleMedium
                          : theme.textTheme.titleLarge)
                      ?.copyWith(
                    fontWeight: FontWeight.w400,
                    color: AppTheme.textPrimary,
                  ),
                ),
                if (message case final value? when value.trim().isNotEmpty) ...[
                  SizedBox(height: compact ? 6 : 8),
                  Text(
                    value,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textFaint,
                      height: 1.45,
                    ),
                  ),
                ],
                if (action != null) ...[
                  SizedBox(height: compact ? 18 : 24),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 168,
                      maxWidth: 280,
                    ),
                    child: action!,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 8),
          child: child,
        ),
      ),
      child: content,
    );
  }
}

enum PfEmptyTone { neutral, success, warning, alert }
