import 'package:petit_filet/core/security/captcha_controller.dart';
import 'package:flutter/widgets.dart';

/// Hors navigateur, pas de vérification anti-robot à afficher.
class CaptchaField extends StatelessWidget {
  const CaptchaField({
    super.key,
    required this.siteKey,
    required this.onToken,
    required this.controller,
  });

  final String siteKey;
  final ValueChanged<String?> onToken;
  final CaptchaController controller;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
