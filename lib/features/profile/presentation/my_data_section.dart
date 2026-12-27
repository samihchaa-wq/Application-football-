import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:petit_filet/core/theme/pf_button_styles.dart';

/// Mot à recopier pour confirmer la suppression du compte.
const String deleteAccountConfirmationWord = 'SUPPRIMER';

/// Les droits du membre sur ses données, depuis son profil : télécharger ses
/// données, lire les textes légaux, supprimer son compte.
class MyDataSection extends ConsumerStatefulWidget {
  const MyDataSection({super.key});

  @override
  ConsumerState<MyDataSection> createState() => _MyDataSectionState();
}

class _MyDataSectionState extends ConsumerState<MyDataSection> {
  bool _exporting = false;
  bool _deleting = false;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final json =
          await ref.read(personalDataRepositoryProvider).exportMyData();
      const name = 'mes-donnees.json';
      await Share.shareXFiles(
        [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(json)),
            mimeType: 'application/json',
            name: name,
          ),
        ],
        fileNameOverrides: [name],
      );
    } catch (_) {
      if (mounted) _showMessage('Tes données n’ont pas pu être préparées.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await nuitFenetre<bool>(
      context,
      (_) => const DeleteAccountDialog(feuille: true),
    );
    if (confirmed != true || !mounted) return;

    // Page quittée avant la réponse : le compte supprimé est déconnecté aussi.
    final auth = ref.read(authControllerProvider.notifier);
    setState(() => _deleting = true);
    try {
      await ref.read(personalDataRepositoryProvider).deleteMyAccount();
      // Le message s'affiche sur l'écran de connexion : un message éphémère
      // ici disparaissait avec la page au moment de la déconnexion.
      await auth.signOutAfterAccountDeletion();
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) _showMessage('La suppression du compte a échoué.');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return NuitBulle(
        titre: 'Mes données',
        child: NuitLignes([
          NuitLigne(
            key: const Key('profile-export-data'),
            icone: NuitIcones.telecharger,
            nom: 'Télécharger mes données',
            occupe: _exporting,
            onTap: _export,
          ),
          NuitLigne(
            key: const Key('profile-delete-account'),
            icone: NuitIcones.poubelle,
            nom: 'Supprimer mon compte',
            occupe: _deleting,
            onTap: _delete,
          ),
        ]),
      );
    }
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Mes données', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              key: const Key('profile-export-data'),
              onPressed: _exporting ? null : _export,
              child: Text(
                _exporting ? 'Préparation…' : 'Télécharger mes données',
              ),
            ),
            // Confidentialité, CGU et mentions légales : dans Paramètres.
          ],
        ),
        const SizedBox(height: 8),
        TextButton(
          key: const Key('profile-delete-account'),
          style: TextButton.styleFrom(
            foregroundColor: theme.colorScheme.error,
          ),
          onPressed: _deleting ? null : _delete,
          child: Text(_deleting ? 'Suppression…' : 'Supprimer mon compte'),
        ),
      ],
    );
  }
}

/// Confirmation de la suppression : il faut recopier un mot, pour éviter une
/// suppression par erreur.
class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({this.feuille = false, super.key});

  /// Nouveau design : une feuille du Profil, au lieu d'une question.
  final bool feuille;

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _controller = TextEditingController();
  bool _faute = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canDelete =
        _controller.text.trim().toUpperCase() == deleteAccountConfirmationWord;
    if (NouveauDesign.actif) {
      const titre = 'Supprimer ton compte\u00A0?';
      const texte = 'Ton compte, ta photo, tes pronostics et tes préférences '
          'seront effacés. Dans l’historique des matchs déjà joués, ton nom '
          'est remplacé par «\u00A0Ancien joueur\u00A0»\u00A0; tes '
          'statistiques restent. Cette action est définitive.';
      final champ = NuitChamp(
        champKey: const Key('delete-account-confirmation'),
        nom: 'Écris $deleteAccountConfirmationWord',
        controleur: _controller,
        majuscules: TextCapitalization.characters,
        erreur: _faute
            ? 'Écris $deleteAccountConfirmationWord en majuscules.'
            : null,
        surChange: (_) => setState(() => _faute = false),
      );
      void efface() => Navigator.pop(context, true);
      final bas = NuitDuo(
        NuitBouton.noir(
          'Annuler',
          onTap: () => Navigator.pop(context, false),
        ),
        NuitBouton.rouge(
          widget.feuille ? 'Supprimer' : 'Supprimer mon compte',
          key: const Key('delete-account-confirm'),
          onTap: canDelete
              ? efface
              : widget.feuille
                  ? () => setState(() => _faute = true)
                  : null,
        ),
      );
      return widget.feuille
          ? NuitCorps(titre: titre, texte: texte, contenu: champ, bas: bas)
          : NuitBoite(
              titre: titre,
              texte: texte,
              ecart: 16,
              contenu: champ,
              bas: bas,
            );
    }
    return PfDialogue(
      scrollable: true,
      title: const Text('Supprimer ton compte\u00A0?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ton compte, ta photo, tes pronostics et tes préférences seront '
            'effacés. Dans l’historique des matchs déjà joués, ton nom est '
            'remplacé par «\u00A0Ancien joueur\u00A0» ; tes statistiques restent. '
            'Cette action est définitive.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('delete-account-confirmation'),
            controller: _controller,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Écris $deleteAccountConfirmationWord',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          style: PfButtonStyles.danger,
          key: const Key('delete-account-confirm'),
          onPressed: canDelete ? () => Navigator.pop(context, true) : null,
          child: const Text('Supprimer'),
        ),
      ],
    );
  }
}
