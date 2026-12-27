import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/features/auth/data/mfa_repository.dart';

/// Demande le code à 6 chiffres et le fait contrôler par [verify]. Un code
/// refusé se corrige sur place : la fenêtre reste ouverte et dit pourquoi.
/// Retourne false si la personne annule.
Future<bool> askTwoFactorCode(
  BuildContext context, {
  required Future<void> Function(String code) verify,
  String title = 'Code de sécurité',
  String message =
      'Saisis le code à 6 chiffres de ton application d’authentification.',
}) async {
  final verified = await showDialog<bool>(
    context: context,
    builder: (_) =>
        _TwoFactorCodeDialog(verify: verify, title: title, message: message),
  );
  return verified ?? false;
}

class _TwoFactorCodeDialog extends StatefulWidget {
  const _TwoFactorCodeDialog({
    required this.verify,
    required this.title,
    required this.message,
  });

  final Future<void> Function(String code) verify;
  final String title;
  final String message;

  @override
  State<_TwoFactorCodeDialog> createState() => _TwoFactorCodeDialogState();
}

class _TwoFactorCodeDialogState extends State<_TwoFactorCodeDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _checking = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_checking) return;
    final code = _controller.text.replaceAll(' ', '');
    if (!isValidTotpCode(code)) {
      setState(() => _error = 'Le code contient 6 chiffres.');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      await widget.verify(code);
      if (mounted) closeWindow(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = mfaErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return NuitBoite(
        titre: widget.title,
        texte: widget.message,
        ecart: 16,
        contenu: NuitChamp(
          nom: 'Code à 6 chiffres',
          controleur: _controller,
          autofocus: true,
          clavier: TextInputType.number,
          remplissage: const [AutofillHints.oneTimeCode],
          max: 7,
          formats: [FilteringTextInputFormatter.allow(RegExp('[0-9 ]'))],
          erreur: _error,
          surEnvoi: (_) => _submit(),
        ),
        bas: NuitDuo(
          NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
          NuitBouton.rouge('Valider', occupe: _checking, onTap: _submit),
        ),
      );
    }
    return PfDialogue(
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
        FilledButton(
          onPressed: _checking ? null : _submit,
          child: const Text('Valider'),
        ),
      ],
    );
  }
}

/// Avant une action sensible d'admin : si la double authentification est
/// activée et que le code n'a pas encore été saisi dans cette session, le
/// demande. Retourne false si la personne annule.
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
  return askTwoFactorCode(context, verify: repository.verifyCode);
}
