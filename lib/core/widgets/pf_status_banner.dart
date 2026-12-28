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
}
