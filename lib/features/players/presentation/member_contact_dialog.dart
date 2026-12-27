import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:flutter/material.dart';

/// Saisie du téléphone d'un membre par un
/// administrateur. Renvoie les nouvelles valeurs, ou null si on annule.
Future<PrivateDetails?> showMemberContactDialog(
  BuildContext context, {
  required String memberName,
  PrivateDetails? initial,
}) {
  if (NouveauDesign.actif) {
    return nuitFeuilleLibre<PrivateDetails>(
      context,
      contenu: (_) => _MemberContactDialog(
        memberName: memberName,
        initial: initial ?? const PrivateDetails(),
      ),
    );
  }
  return showDialog<PrivateDetails>(
    context: context,
    builder: (_) => _MemberContactDialog(
      memberName: memberName,
      initial: initial ?? const PrivateDetails(),
    ),
  );
}

class _MemberContactDialog extends StatefulWidget {
  const _MemberContactDialog({required this.memberName, required this.initial});

  final String memberName;
  final PrivateDetails initial;

  @override
  State<_MemberContactDialog> createState() => _MemberContactDialogState();
}

class _MemberContactDialogState extends State<_MemberContactDialog> {
  late final _phone = TextEditingController(text: widget.initial.phone ?? '');
  String? _phoneError;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    final phone = _phone.text.trim();
    if (phone.isNotEmpty && !phoneNumberPattern.hasMatch(phone)) {
      setState(() => _phoneError =
          'Numéro invalide : chiffres, espaces et «\u00A0+\u00A0» uniquement.');
      return;
    }
    Navigator.pop(
      context,
      PrivateDetails(phone: phone.isEmpty ? null : phone),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Téléphone de ${widget.memberName}', style: NuitTexte.grand),
          const SizedBox(height: 8),
          Text(
            'Visible seulement par ce membre et par les administrateurs du '
            'club.',
            style: NuitTexte.texte.enGris,
          ),
          const SizedBox(height: 14),
          NuitChamp(
            champKey: const Key('member-contact-phone'),
            nom: 'Numéro',
            controleur: _phone,
            clavier: TextInputType.phone,
            erreur: _phoneError,
            autofocus: true,
            surEnvoi: (_) => _submit(),
          ),
          const SizedBox(height: 20),
          NuitDuo(
            NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
            NuitBouton.rouge(
              'Enregistrer',
              key: const Key('member-contact-save'),
              onTap: _submit,
            ),
          ),
        ],
      );
    }
    return PfDialogue(
      scrollable: true,
      title: Text('Coordonnées de ${widget.memberName}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('member-contact-phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'Téléphone',
              errorText: _phoneError,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Visible seulement par ce membre et par les administrateurs du '
            'club.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          key: const Key('member-contact-save'),
          onPressed: _submit,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
