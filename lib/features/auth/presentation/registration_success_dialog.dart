import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Montre l'identifiant tout juste créé, puis rend la main. Une page au nouveau
/// design : un doigt à côté ne la ferme pas avant d'avoir noté l'identifiant.
Future<void> showRegistrationSuccess(
  BuildContext context,
  RegistrationSuccessDialog contenu,
) =>
    NouveauDesign.actif
        ? Navigator.of(context, rootNavigator: true).push<void>(
            MaterialPageRoute(builder: (_) => contenu),
          )
        : showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => contenu,
          );

/// Confirmation commune aux inscriptions, sans dépendance au réseau.
class RegistrationSuccessDialog extends StatefulWidget {
  const RegistrationSuccessDialog({
    super.key,
    required this.username,
    required this.teamName,
    required this.isActive,
    required this.emailConfirmationSent,
  });

  final String username;
  final String teamName;
  final bool isActive;
  final bool emailConfirmationSent;

  @override
  State<RegistrationSuccessDialog> createState() =>
      _RegistrationSuccessDialogState();
}

class _RegistrationSuccessDialogState extends State<RegistrationSuccessDialog> {
  String? _copyStatus;
  bool _copying = false;

  Future<void> _copyUsername() async {
    setState(() => _copying = true);
    String status;
    try {
      await Clipboard.setData(ClipboardData(text: widget.username));
      status = 'Identifiant copié.';
    } catch (_) {
      status = 'Copie impossible. Sélectionne ton identifiant pour le copier.';
    }
    if (!mounted) return;
    setState(() {
      _copying = false;
      _copyStatus = status;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
    return PfDialogue(
      scrollable: true,
      title: Text(
        widget.isActive ? 'Équipe créée : ${widget.teamName}' : 'Compte créé',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Retiens bien ton identifiant, tu en auras besoin pour te '
            'connecter :',
          ),
          const SizedBox(height: 12),
          SelectableText(
            widget.username,
            style: const TextStyle(fontWeight: FontWeight.w400, fontSize: 20),
          ),
          TextButton(
            onPressed: _copying ? null : _copyUsername,
            child: const Text('Copier mon identifiant'),
          ),
          if (_copyStatus != null)
            Semantics(liveRegion: true, child: Text(_copyStatus!)),
          const SizedBox(height: 12),
          Text(
            widget.isActive
                ? 'Tu es l’administrateur de l’équipe. Connecte-toi, puis '
                    'ouvre Paramètres → Effectif → Lien d’inscription '
                    'pour inviter tes joueurs.'
                : 'Ton compte chez ${widget.teamName} restera en attente '
                    'jusqu’à sa validation par un admin.',
          ),
          if (widget.emailConfirmationSent) ...[
            const SizedBox(height: 12),
            const Text(
              'Un e-mail vient d’être envoyé à ton adresse : ouvre-le. S’il '
              'te donne un identifiant différent de celui-ci, c’est que '
              'cette adresse avait déjà un compte : connecte-toi avec cet '
              'autre identifiant.',
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Compris'),
        ),
      ],
    );
  }

  Widget _nuit() => NuitPage(
        titre: widget.isActive ? 'Équipe créée' : 'Compte créé',
        retour: false,
        bas: NuitBouton.rouge(
          'Se connecter',
          onTap: () => Navigator.pop(context),
        ),
        enfants: [
          NuitBulle(
            titre: 'Ton identifiant',
            interieur: NuitBulle.dans,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Retiens bien ton identifiant, tu en auras besoin pour te '
                  'connecter\u00A0:',
                  style: NuitTexte.texte.enGris,
                ),
                const SizedBox(height: 10),
                SelectableText(
                  widget.username,
                  style: NuitTexte.grand.copyWith(height: 30 / 24),
                ),
                const SizedBox(height: 12),
                NuitBouton.noir(
                  'Copier mon identifiant',
                  icone: NuitIcones.copier,
                  onTap: _copying ? null : _copyUsername,
                ),
                if (_copyStatus != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(_copyStatus!, style: NuitTexte.petit.enGris),
                  ),
                ],
              ],
            ),
          ),
          if (widget.isActive)
            NuitAvis(
              or: false,
              icone: NuitIcones.groupe,
              texte: 'Tu es l’administrateur de l’équipe ${widget.teamName}. '
                  '${sansCoupe('Connecte-toi')}, puis ouvre Paramètres, Effectif, Lien '
                  'd’inscription pour inviter tes joueurs.',
            )
          else
            NuitAvis(
              icone: NuitIcones.hourglass,
              texte: 'Ton compte chez ${widget.teamName} restera en attente '
                  'jusqu’à sa validation par un admin.',
            ),
          if (widget.emailConfirmationSent)
            NuitAvis(
              or: false,
              icone: NuitIcones.mail,
              texte: sansCoupe(
                'Un e-mail vient d’être envoyé à ton adresse\u00A0: '
                'ouvre-le. S’il te donne un identifiant différent de '
                'celui-ci, c’est que cette adresse avait déjà un '
                'compte\u00A0: connecte-toi avec cet autre identifiant.',
              ),
            ),
        ],
      );
}
