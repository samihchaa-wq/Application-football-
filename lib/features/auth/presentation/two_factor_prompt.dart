import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/features/auth/data/mfa_repository.dart';

/// Demande le code à 6 chiffres. Retourne null si la personne annule.
Future<String?> askTwoFactorCode(
  BuildContext context, {
  String title = 'Code de sécurité',
  String message =
      'Saisis le code à 6 chiffres de ton application d’authentification.',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TwoFactorCodeDialog(title: title, message: message),
  );
}

class _TwoFactorCodeDialog extends StatefulWidget {
  const _TwoFactorCodeDialog({required this.title, required this.message});

  final String title;
  final String message;

  @override
  State<_TwoFactorCodeDialog> createState() => _TwoFactorCodeDialogState();
}

class _TwoFactorCodeDialogState extends State<_TwoFactorCodeDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final code = _controller.text.replaceAll(' ', '');
    if (!isValidTotpCode(code)) {
      setState(() => _error = 'Le code contient 6 chiffres.');
      return;
    }
    Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.message),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: 7,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
            ],
            decoration: InputDecoration(
              labelText: 'Code à 6 chiffres',
              counterText: '',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Valider')),
      ],
    );
  }
}

/// Avant une action sensible d'admin : si la double authentification est
/// activée et que le code n'a pas encore été saisi dans cette session, le
/// demande. Retourne false si la personne annule ou si le code est refusé
/// (un message est alors affiché).
Future<bool> confirmTwoFactorForSensitiveAction(
  BuildContext context,
  WidgetRef ref,
) async {
  final MfaRepository repository;
  final bool needed;
  try {
    repository = ref.read(mfaRepositoryProvider);
    needed = repository.needsCodeForSensitiveAction();
  } catch (_) {
    // Sans session lisible, le serveur tranchera.
    return true;
  }
  if (!needed) return true;
  final code = await askTwoFactorCode(context);
  if (code == null) return false;
  try {
    await repository.verifyCode(code);
    return true;
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mfaErrorMessage(error))),
      );
    }
    return false;
  }
}
