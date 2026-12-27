import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/data/featured_badges_repository.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _maxNameLength = 60;
const _maxDescriptionLength = 300;

/// Action d'administration pour corriger le nom et le descriptif d'un badge.
class BadgeTextEditorButton extends StatelessWidget {
  const BadgeTextEditorButton({super.key, required this.badge});

  final BadgeDef badge;

  @override
  Widget build(BuildContext context) {
    void ouvre() => NouveauDesign.actif
        ? nuitFeuilleLibre<void>(
            context,
            contenu: (_) => _BadgeTextDialog(badge: badge),
          )
        : showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => _BadgeTextDialog(badge: badge),
          );
    if (NouveauDesign.actif) {
      return NuitLigne(
        icone: NuitIcones.modifier,
        nom: 'Nom et descriptif',
        onTap: ouvre,
      );
    }
    return OutlinedButton(
      onPressed: ouvre,
      child: const Text('Texte'),
    );
  }
}

class _BadgeTextDialog extends ConsumerStatefulWidget {
  const _BadgeTextDialog({required this.badge});

  final BadgeDef badge;

  @override
  ConsumerState<_BadgeTextDialog> createState() => _BadgeTextDialogState();
}

class _BadgeTextDialogState extends ConsumerState<_BadgeTextDialog> {
  late final TextEditingController _name =
      TextEditingController(text: widget.badge.name);
  late final TextEditingController _description =
      TextEditingController(text: widget.badge.description);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(_refresh);
    _description.addListener(_refresh);
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  bool get _canSave {
    final name = _name.text.trim();
    final description = _description.text.trim();
    final changed = name != widget.badge.name.trim() ||
        description != widget.badge.description.trim();
    return !_saving && name.isNotEmpty && changed;
  }

  /// Nouveau design : rien de changé, la feuille se ferme.
  void _valide() {
    if (_name.text.trim().isEmpty) return;
    _canSave ? _save() : Navigator.of(context).pop();
  }

  Future<void> _save() async {
    if (!_canSave) return;
    // La fenêtre peut être fermée avant la réponse.
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _saving = true);
    try {
      await ref.read(badgeAdminRepositoryProvider).updateBadgeText(
            badgeCode: widget.badge.code,
            name: _name.text,
            description: _description.text,
          );
      container.invalidate(badgeCatalogProvider);
      container.invalidate(myArmoireProvider);
      container.invalidate(featuredBadgesProvider);
      container.invalidate(statisticsBadgeEmblemsProvider);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      closeWindow(context);
      messenger.showSnackBar(
        const SnackBar(content: Text('Badge mis à jour.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(humanizeError(error))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return NuitCorps(
        titre: 'Nom et descriptif',
        contenu: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NuitChamp(
              nom: 'Nom',
              controleur: _name,
              actif: !_saving,
              max: _maxNameLength,
              majuscules: TextCapitalization.sentences,
              erreur:
                  _name.text.trim().isEmpty ? 'Donne un nom au badge.' : null,
            ),
            const SizedBox(height: 14),
            NuitChamp(
              nom: 'Descriptif',
              controleur: _description,
              actif: !_saving,
              grandit: true,
              max: _maxDescriptionLength,
              majuscules: TextCapitalization.sentences,
            ),
          ],
        ),
        bas: NuitDuo(
          NuitBouton.noir(
            'Annuler',
            onTap: _saving ? null : () => Navigator.of(context).pop(),
          ),
          NuitBouton.rouge(
            'Enregistrer',
            occupe: _saving,
            onTap: _valide,
          ),
        ),
      );
    }
    return PfDialogue(
      title: const Text('Modifier le badge'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              enabled: !_saving,
              autofocus: true,
              maxLength: _maxNameLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nom'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _description,
              enabled: !_saving,
              minLines: 2,
              maxLines: 5,
              maxLength: _maxDescriptionLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Descriptif'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _canSave ? _save : null,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
