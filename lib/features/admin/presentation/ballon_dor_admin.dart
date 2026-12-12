import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/widgets/pf_switch_tile.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/badges/presentation/badge_image_editor.dart';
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
  Map<String, ClubRule> _rules = const {};
  List<CeremonyCategorySetup> _categories = const [];
  Map<String, CeremonyBadge> _badges = const {};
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
      Map<String, CeremonyBadge> badges = const {};
      try {
        badges = await ref.read(ceremonyRepositoryProvider).adminBadges();
      } catch (_) {
        // Les badges sont un bonus : leur absence ne bloque pas les réglages.
      }
      if (!mounted) return;
      setState(() {
        _rules = _mine(rules);
        _categories = categories;
        _badges = badges;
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

  static const _ruleKeys = {
    ClubRules.yearCeremonyEnabledKey,
    ClubRules.yearCeremonyDaysKey,
    ClubRules.yearCeremonyEndHourKey,
  };

  Map<String, ClubRule> _mine(List<ClubRule> rules) => {
        for (final r in rules)
          if (_ruleKeys.contains(r.key)) r.key: r,
      };

  Future<void> _toggle(ClubRule rule, bool value) async =>
      _setRule(rule, value ? 1 : 0);

  Future<void> _setRule(ClubRule rule, int value) async {
    setState(() => _busy = true);
    try {
      final rules =
          await ref.read(clubRepositoryProvider).setRule(rule.key, value);
      applyClubRules(rules);
      refreshClubConfiguration(ref.invalidate);
      if (mounted) {
        setState(() => _rules = _mine(rules));
      }
    } catch (_) {
      _say('Le réglage n’a pas pu être enregistré.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseDays(ClubRule rule) async {
    var days = rule.value;
    final chosen = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Durée du vote'),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Moins',
                onPressed:
                    days > rule.min ? () => setLocal(() => days--) : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text(
                '$days jour${days > 1 ? 's' : ''}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              IconButton(
                tooltip: 'Plus',
                onPressed:
                    days < rule.max ? () => setLocal(() => days++) : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, days),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (chosen != null && chosen != rule.value) await _setRule(rule, chosen);
  }

  Future<void> _chooseHour(ClubRule rule) async {
    var hour = rule.value;
    final chosen = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Fin du vote et révélation'),
          content: DropdownButtonFormField<int>(
            initialValue: hour,
            decoration: const InputDecoration(labelText: 'Heure (en France)'),
            items: [
              for (var h = rule.min; h <= rule.max; h++)
                DropdownMenuItem(value: h, child: Text('$h h')),
            ],
            onChanged: (v) => setLocal(() => hour = v ?? hour),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, hour),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (chosen != null && chosen != rule.value) await _setRule(rule, chosen);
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
              ],
            ),
          ),
          actions: [
            // Badge, Supprimer et Annuler sur une même ligne ; Enregistrer
            // dessous, à droite.
            SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (category != null)
                        TextButton(
                          onPressed: () => Navigator.pop(context, 'badge'),
                          child: const Text('Badge'),
                        ),
                      if (category != null)
                        TextButton(
                          onPressed: () => Navigator.pop(context, 'delete'),
                          child: const Text('Supprimer'),
                        ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Annuler'),
                      ),
                    ],
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, 'save'),
                    child: const Text('Enregistrer'),
                  ),
                ],
              ),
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
    if (action == 'badge') {
      await _editBadge(category!);
      return;
    }
    final repository = ref.read(ceremonyRepositoryProvider);
    try {
      if (action == 'delete') {
        await repository.adminDeleteCategory(category!.key);
      } else {
        await repository.adminSaveCategory(
          key: category?.key,
          label: label,
          hint: hint,
          kind: 'general',
          auto: false,
        );
        // Le badge porte toujours le nom de la catégorie.
        final badge = category == null ? null : _badges[category.key];
        if (badge != null && badge.name != label.trim()) {
          await ref.read(badgeAdminRepositoryProvider).upsertBallonDorBadge(
                categoryKey: category!.key,
                name: label.trim(),
                description: badge.description,
                currentImageUrl: badge.imageUrl,
                existingCode: badge.code,
              );
        }
      }
      await _load();
    } catch (_) {
      _say('Enregistrement impossible. Vérifie le nom.');
    }
  }

  /// Badge du vainqueur : même formulaire que la création d'un badge (image
  /// recadrée, description). Le nom est celui de la catégorie.
  Future<void> _editBadge(CeremonyCategorySetup category) async {
    final existing = _badges[category.key];
    final descController = TextEditingController(
      text: existing?.description ?? '',
    );
    Uint8List? newImage;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocal) => AlertDialog(
          title: const Text('Badge du vainqueur'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BadgeEmblem(
                  emoji: '🏆',
                  imageBytes: newImage,
                  imageUrl: existing?.imageUrl,
                  color: kBallonDorBadgeColorHex,
                  descriptor: BadgeDescriptor(category.label.toUpperCase()),
                  size: 150,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Le nom du badge est celui de la catégorie.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: () async {
                    final edited = await showBadgeImageCropDialog(
                      dialogContext,
                      badgeColor: const Color(0xFF14161C),
                      initialBytes: newImage,
                      transparentBackground: true,
                    );
                    if (edited != null) setLocal(() => newImage = edited);
                  },
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Choisir et recadrer'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Enregistrer le badge'),
            ),
          ],
        ),
      ),
    );
    final description = descController.text.trim();
    descController.dispose();
    if (saved != true) return;
    try {
      final code =
          await ref.read(badgeAdminRepositoryProvider).upsertBallonDorBadge(
                categoryKey: category.key,
                name: category.label,
                description: description,
                imageBytes: newImage,
                currentImageUrl: existing?.imageUrl,
                existingCode: existing?.code,
              );
      await ref
          .read(ceremonyRepositoryProvider)
          .adminSetBadge(category.key, code);
      _say('Badge enregistré.');
      await _load();
    } catch (_) {
      _say('Enregistrement du badge impossible.');
    }
  }

  Future<void> _move(CeremonyCategorySetup category, int delta) async {
    try {
      await ref
          .read(ceremonyRepositoryProvider)
          .adminMoveCategory(category.key, delta);
      await _load();
    } catch (_) {
      _say('Déplacement impossible.');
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
                      ? 'Coche les joueurs nominés.'
                      : 'Aucun nominé : coche les joueurs de ton choix.',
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
        chosen.toList(),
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
    final enabled = _rules[ClubRules.yearCeremonyEnabledKey];
    final days = _rules[ClubRules.yearCeremonyDaysKey];
    final endHour = _rules[ClubRules.yearCeremonyEndHourKey];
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
                    label: 'Cérémonie Ballon d’or',
                    hint: enabled.description,
                    value: enabled.value == 1,
                    onChanged: _busy ? null : (v) => _toggle(enabled, v),
                  ),
                if (enabled != null && enabled.value == 1 && days != null)
                  ListTile(
                    key: const ValueKey('ceremony-days'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Durée du vote'),
                    subtitle: Text(
                      '${days.value} jour${days.value > 1 ? 's' : ''}',
                    ),
                    trailing: const Icon(Icons.timelapse_outlined),
                    onTap: _busy ? null : () => _chooseDays(days),
                  ),
                if (enabled != null && enabled.value == 1 && endHour != null)
                  ListTile(
                    key: const ValueKey('ceremony-end-hour'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Fin du vote et révélation'),
                    subtitle: Text('À ${endHour.value} h (heure de France)'),
                    trailing: const Icon(Icons.schedule_outlined),
                    onTap: _busy ? null : () => _chooseHour(endHour),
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
                  'Crée tes catégories et classe-les : la dernière est dévoilée en finale.',
                ),
                const SizedBox(height: 8),
                for (final category in _categories)
                  ListTile(
                    key: ValueKey('ceremony-category-${category.key}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(category.label),
                    subtitle:
                        category.hint.isEmpty ? null : Text(category.hint),
                    onTap: () => _editCategory(category),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Monter',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _move(category, -1),
                          icon: const Icon(Icons.arrow_upward, size: 20),
                        ),
                        IconButton(
                          tooltip: 'Descendre',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _move(category, 1),
                          icon: const Icon(Icons.arrow_downward, size: 20),
                        ),
                        TextButton(
                          onPressed: () => _editNominees(category),
                          child: const Text('Nominés'),
                        ),
                      ],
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
