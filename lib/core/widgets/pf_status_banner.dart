import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

enum PfStatusTone { info, success, warning, error }

class PfStatusBanner extends StatelessWidget {
  const PfStatusBanner({
    super.key,
    required this.message,
    this.title,
    this.tone = PfStatusTone.info,
    this.action,
    this.compact = false,
  });

  final String? title;
  final String message;
  final PfStatusTone tone;
  final Widget? action;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return Semantics(
        container: true,
        liveRegion: tone == PfStatusTone.error,
        child: NuitAvis(
          titre: (title?.trim().isEmpty ?? true) ? null : title,
          texte: message,
          icone: switch (tone) {
            PfStatusTone.info => NuitIcones.info,
            PfStatusTone.success => NuitIcones.valide,
            PfStatusTone.warning => NuitIcones.alerte,
            PfStatusTone.error => NuitIcones.erreur,
          },
          or: tone == PfStatusTone.warning,
          dehors: EdgeInsets.zero,
          dessous: action,
        ),
      );
    }
    final theme = Theme.of(context);
    final accent = switch (tone) {
      PfStatusTone.info => AppTheme.info,
      PfStatusTone.success => AppTheme.success,
      PfStatusTone.warning => AppTheme.warning,
      PfStatusTone.error => theme.colorScheme.error,
    };

    return Semantics(
      container: true,
      liveRegion: tone == PfStatusTone.error,
      label: [if (title != null) title!, message].join('. '),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            accent.withValues(alpha: .06),
            AppTheme.surface,
          ),
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: Colors.white.withValues(alpha: .09)),
          boxShadow: AppTheme.cardShadows,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Liseré de couleur : le ton du message se lit avant le texte.
                ColoredBox(color: accent, child: const SizedBox(width: 4)),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 12 : 14,
                      vertical: compact ? 10 : 12,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Textes exclus de l'arbre d'accessibilité :
                              // le libellé du bandeau les dit déjà, sinon le
                              // lecteur d'écran lisait le message deux fois.
                              if (title case final value?
                                  when value.trim().isNotEmpty) ...[
                                ExcludeSemantics(
                                  child: Text(
                                    value,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: AppTheme.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                              ],
                              ExcludeSemantics(
                                child: Text(
                                  message,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppTheme.textSecondary,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                              if (action != null) ...[
                                const SizedBox(height: 2),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: action!,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
