import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/data/featured_badges_repository.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Action d'administration : changer le nombre à atteindre pour un badge à
/// paliers (par exemple 50 buts → 40 buts), pour le club seulement.
class BadgeThresholdEditorButton extends StatelessWidget {
  const BadgeThresholdEditorButton({
    super.key,
    required this.badge,
    this.compte = 'Nombre à atteindre',
    this.min = 1,
    this.max = 10000,
  });

  final BadgeDef badge;

  /// Ce que le badge compte, et les nombres permis entre ses voisins
  /// (nouveau design : l'ancien écran laisse le serveur refuser).
  final String compte;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    final boite = _BadgeThresholdDialog(
      badge: badge,
      compte: compte,
      min: min,
      max: max,
    );
    void ouvre() => NouveauDesign.actif
        ? nuitFeuilleLibre<void>(context, contenu: (_) => boite)
        : showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => boite,
          );
    if (NouveauDesign.actif) {
      return NuitLigne(
        key: const Key('badge-threshold-edit'),
        icone: NuitIcones.trophy,
        nom: 'Nombre à atteindre',
        etat: '${badge.threshold}',
        onTap: ouvre,
      );
    }
    return OutlinedButton(
      key: const Key('badge-threshold-edit'),
      onPressed: ouvre,
      child: Text('Seuil : ${badge.threshold}'),
    );
  }
}

class _BadgeThresholdDialog extends ConsumerStatefulWidget {
  const _BadgeThresholdDialog({
    required this.badge,
    required this.compte,
    required this.min,
    required this.max,
  });

  final BadgeDef badge;
  final String compte;
  final int min;
  final int max;

  @override
  ConsumerState<_BadgeThresholdDialog> createState() =>
      _BadgeThresholdDialogState();
}

class _BadgeThresholdDialogState extends ConsumerState<_BadgeThresholdDialog> {
  late final TextEditingController _value =
      TextEditingController(text: '${widget.badge.threshold ?? ''}');
  bool _saving = false;

  /// La faute se dit quand on enregistre, pas pendant la frappe.
  bool _verifie = false;

  @override
  void initState() {
    super.initState();
    _value.addListener(_refresh);
  }

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  int? get _parsed => int.tryParse(_value.text.trim());

  bool get _canSave {
    final value = _parsed;
    return !_saving &&
        value != null &&
        value >= widget.min &&
        value <= widget.max &&
        value != widget.badge.threshold;
  }

  bool get _hors {
    final v = _parsed;
    return v == null || v < widget.min || v > widget.max;
  }

  void _valide() {
    if (_hors) {
      setState(() => _verifie = true);
    } else {
      _canSave ? _save() : Navigator.of(context).pop();
    }
  }

  Future<void> _save() async {
    final value = _parsed;
    if (!_canSave || value == null) return;
    // La fenêtre peut être fermée avant la réponse.
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _saving = true);
    try {
      await ref.read(badgeAdminRepositoryProvider).updateBadgeThreshold(
            badgeCode: widget.badge.code,
            threshold: value,
          );
      container.invalidate(badgeCatalogProvider);
      container.invalidate(myArmoireProvider);
      container.invalidate(featuredBadgesProvider);
      container.invalidate(statisticsBadgeEmblemsProvider);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      closeWindow(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            NouveauDesign.actif
                ? 'Nouveau nombre à atteindre : $value.'
                : 'Nouveau seuil : $value.',
          ),
        ),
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
      final libre = widget.max >= 10000;
      return NuitCorps(
        titre: 'Nombre à atteindre',
        texte: 'Plus bas, ceux qui l’atteignent gagnent le badge tout de '
            'suite. Plus haut, personne ne perd un badge déjà gagné.',
        contenu: NuitChamp(
          champKey: const Key('badge-threshold-field'),
          nom: widget.compte,
          controleur: _value,
          actif: !_saving,
          clavier: TextInputType.number,
          formats: [FilteringTextInputFormatter.digitsOnly],
          aide: libre
              ? widget.min == 1
                  ? null
                  : '${widget.min} ou plus, à cause du palier d’avant.'
              : 'Entre ${widget.min} et ${widget.max}, à cause des paliers '
                  'voisins.',
          erreur: !_hors || !_verifie
              ? null
              : libre
                  ? 'Choisis un nombre à partir de ${widget.min}.'
                  : 'Choisis un nombre entre ${widget.min} et '
                      '${widget.max}.',
        ),
        bas: NuitDuo(
          NuitBouton.noir(
            'Annuler',
            onTap: _saving ? null : () => Navigator.of(context).pop(),
          ),
          NuitBouton.rouge(
            'Enregistrer',
            key: const Key('badge-threshold-save'),
            occupe: _saving,
            onTap: _valide,
          ),
        ),
      );
    }
    return PfDialogue(
      scrollable: true,
      title: Text('Seuil de «\u00A0${widget.badge.name}\u00A0»'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Le nombre à atteindre pour gagner ce badge dans ton club. Il '
            'doit rester entre les paliers voisins. Un seuil abaissé décerne '
            'aussitôt le badge à ceux qui l’atteignent ; un seuil relevé ne '
            'retire pas un badge déjà gagné.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('badge-threshold-field'),
            controller: _value,
            enabled: !_saving,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Seuil'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          key: const Key('badge-threshold-save'),
          onPressed: _canSave ? _save : null,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
