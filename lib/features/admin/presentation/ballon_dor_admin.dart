import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/widgets/pf_switch_tile.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/presentation/club_rules_sync.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';

/// Réglages du Ballon d'or, dans la même section que ceux du récap (Saison) : l'administrateur active la
/// cérémonie, crée ses catégories, choisit les nominés de chacune et clôture
/// le vote.
class BallonDorAdminSection extends ConsumerStatefulWidget {
  const BallonDorAdminSection({super.key});

  @override
  ConsumerState<BallonDorAdminSection> createState() =>
      _BallonDorAdminSectionState();
}

class _BallonDorAdminSectionState extends ConsumerState<BallonDorAdminSection> {
  ClubRule? _enabled;
  List<CeremonyCategorySetup> _categories = const [];
  bool _loading = true;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _load() async {
    try {
      final rules = await ref.read(clubRepositoryProvider).fetchRules();
      final categories =
          await ref.read(ceremonyRepositoryProvider).adminSetup();
      if (!mounted) return;
      setState(() {
        _enabled = rules
            .where((r) => r.key == ClubRules.yearCeremonyEnabledKey)
            .firstOrNull;
        _categories = categories;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _toggle(ClubRule rule, bool value) async {
    setState(() => _busy = true);
    try {
      final rules = await ref
          .read(clubRepositoryProvider)
          .setRule(rule.key, value ? 1 : 0);
      applyClubRules(rules);
      refreshClubConfiguration(ref.invalidate);
      if (mounted) {
        setState(() {
          _enabled = rules
              .where((r) => r.key == ClubRules.yearCeremonyEnabledKey)
              .firstOrNull;
        });
      }
    } catch (_) {
      _say('Le réglage n’a pas pu être enregistré.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clôturer le vote ?'),
        content: const Text(
          'Les votes sont figés et les joueurs reçoivent les résultats.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clôturer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(ceremonyRepositoryProvider).adminClose();
      _say('Vote clôturé.');
    } catch (_) {
      _say('Impossible de clôturer le vote.');
    }
  }

  Future<void> _editCategory([CeremonyCategorySetup? category]) async {
    var label = category?.label ?? '';
    var hint = category?.hint ?? '';
    var kind = category?.kind ?? 'attaque';
    var auto = category?.auto ?? true;
    final labelController = TextEditingController(text: label);
    final hintController = TextEditingController(text: hint);
    final action = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(category == null ? 'Nouvelle catégorie' : 'Catégorie'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: labelController,
                  maxLength: 60,
                  decoration: const InputDecoration(labelText: 'Nom'),
                ),
                TextField(
                  controller: hintController,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: kind,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Joueurs et statistiques',
                  ),
                  items: [
                    for (final e in CeremonyCategorySetup.kindLabels.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setLocal(() => kind = v ?? kind),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Nominés automatiques'),
                  subtitle: const Text('Les 5 meilleurs sur leurs stats'),
                  value: auto,
                  onChanged: (v) => setLocal(() => auto = v),
                ),
              ],
            ),
          ),
          actions: [
            if (category != null)
              TextButton(
                onPressed: () => Navigator.pop(context, 'delete'),
                child: const Text('Supprimer'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'save'),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    label = labelController.text;
    hint = hintController.text;
    labelController.dispose();
    hintController.dispose();
    if (action == null) return;
    final repository = ref.read(ceremonyRepositoryProvider);
    try {
      if (action == 'delete') {
        await repository.adminDeleteCategory(category!.key);
      } else {
        await repository.adminSaveCategory(
          key: category?.key,
          label: label,
          hint: hint,
          kind: kind,
          auto: auto,
        );
      }
      await _load();
    } catch (_) {
      _say('Enregistrement impossible. Vérifie le nom.');
    }
  }

  Future<void> _editNominees(CeremonyCategorySetup category) async {
    final repository = ref.read(ceremonyRepositoryProvider);
    CeremonyNominees nominees;
    try {
      nominees = await repository.adminNominees(category.key);
    } catch (_) {
      _say('Liste indisponible.');
      return;
    }
    if (!mounted) return;
    final chosen = {
      for (final p in nominees.players)
        if (p.nominated) p.id,
    };
    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text('Nominés · ${category.label}'),
          content: SizedBox(
            width: 320,
            child: ListView(
              shrinkWrap: true,
              children: [
                Text(
                  nominees.custom
                      ? 'Liste choisie à la main.'
                      : category.auto
                          ? 'Sélection automatique sur les stats.'
                          : 'Aucun nominé : choisis-les.',
                ),
                for (final p in nominees.players)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(p.name),
                    value: chosen.contains(p.id),
                    onChanged: (v) => setLocal(() {
                      if (v == true) {
                        chosen.add(p.id);
                      } else {
                        chosen.remove(p.id);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'auto'),
              child: const Text('Automatique'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'save'),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    try {
      await repository.adminSetNominees(
        category.key,
        result == 'auto' ? const [] : chosen.toList(),
      );
      _say('Nominés enregistrés.');
    } catch (_) {
      _say('Enregistrement impossible.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_failed) {
      return const Text('Impossible de charger la cérémonie.');
    }
    final enabled = _enabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Cérémonie de fin d’année',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (enabled != null)
                  PfSwitchTile(
                    key: const ValueKey('club-rule-year_ceremony_enabled'),
                    label: 'Activer la cérémonie',
                    hint: enabled.description,
                    value: enabled.value == 1,
                    onChanged: _busy ? null : (v) => _toggle(enabled, v),
                  ),
                if (enabled != null && enabled.value == 1)
                  ListTile(
                    key: const ValueKey('ceremony-close'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Clôturer le vote maintenant'),
                    subtitle: const Text('Les résultats sont alors dévoilés'),
                    trailing: const Icon(Icons.flag_outlined),
                    onTap: _close,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Catégories et nominés',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Crée tes catégories. La dernière est dévoilée en finale.',
                ),
                const SizedBox(height: 8),
                for (final category in _categories)
                  ListTile(
                    key: ValueKey('ceremony-category-${category.key}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(category.label),
                    subtitle: Text(
                      CeremonyCategorySetup.kindLabels[category.kind] ?? '',
                    ),
                    onTap: () => _editCategory(category),
                    trailing: TextButton(
                      onPressed: () => _editNominees(category),
                      child: const Text('Nominés'),
                    ),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const ValueKey('ceremony-add-category'),
                  onPressed: () => _editCategory(),
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter une catégorie'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
