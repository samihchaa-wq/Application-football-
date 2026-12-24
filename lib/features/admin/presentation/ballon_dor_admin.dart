import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/widgets/dispose_with.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/widgets/pf_switch_tile.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/badges/presentation/badge_image_editor.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/presentation/club_rules_sync.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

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
        builder: (context, setLocal) => PfDialogue(
          scrollable: true,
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
              Flexible(
                child: Text(
                  '$days jour${days > 1 ? 's' : ''}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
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
        builder: (context, setLocal) => PfDialogue(
          scrollable: true,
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
      builder: (context) => PfDialogue(
        scrollable: true,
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
      final closed = await ref.read(ceremonyRepositoryProvider).adminClose();
      _say(
        closed ? 'Vote clôturé.' : 'Aucun vote n’est ouvert pour le moment.',
      );
    } catch (_) {
      _say('Impossible de clôturer le vote.');
    }
  }

  Future<void> _editCategory([CeremonyCategorySetup? category]) async {
    var label = category?.label ?? '';
    var hint = category?.hint ?? '';
    final labelController = TextEditingController(text: label);
    final hintController = TextEditingController(text: hint);
    final existingBadge = category == null ? null : _badges[category.key];
    Uint8List? newImage;
    final action = await showDialog<String>(
      context: context,
      builder: (context) => DisposeWith(
        onDispose: () {
          labelController.dispose();
          hintController.dispose();
        },
        child: StatefulBuilder(
          builder: (context, setLocal) => PfDialogue(
            title: Text(category == null ? 'Nouvelle catégorie' : 'Catégorie'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: labelController,
                    maxLength: 60,
                    onChanged: (_) => setLocal(() {}),
                    decoration: const InputDecoration(labelText: 'Nom'),
                  ),
                  TextField(
                    controller: hintController,
                    maxLength: 120,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  if (category != null) ...[
                    const SizedBox(height: 12),
                    BadgeEmblem(
                      emoji: '🏆',
                      imageBytes: newImage,
                      imageUrl: existingBadge?.imageUrl,
                      color: kBallonDorBadgeColorHex,
                      descriptor: BadgeDescriptor(
                        labelController.text.trim().toUpperCase(),
                        category.year?.toString(),
                        true,
                      ),
                      size: 150,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Badge du vainqueur : il reprend le nom et la '
                      'description de la catégorie.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final edited = await showBadgeImageCropDialog(
                          context,
                          badgeColor: const Color(0xFF14161C),
                          initialBytes: newImage,
                          transparentBackground: true,
                        );
                        if (edited != null) setLocal(() => newImage = edited);
                      },
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Image du badge'),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              // Supprimer et Annuler sur une même ligne ; Enregistrer
              // dessous, à droite.
              SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        children: [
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
      ),
    );
    label = labelController.text;
    hint = hintController.text;
    if (action == null) return;
    final repository = ref.read(ceremonyRepositoryProvider);
    try {
      if (action == 'delete') {
        final votes = await repository.adminCategoryVoteCount(category!.key);
        if (!mounted) return;
        if (!await _confirmDelete(category.label, votes)) return;
        await repository.adminDeleteCategory(category.key);
      } else {
        await repository.adminSaveCategory(
          key: category?.key,
          label: label,
          hint: hint,
          kind: 'general',
          auto: false,
        );
        // Le badge porte toujours le nom et la description de la catégorie.
        if (category != null) {
          final name = label.trim();
          final text = hint.trim();
          final changed = existingBadge != null &&
              (existingBadge.name != name || existingBadge.description != text);
          if (newImage != null || changed) {
            final badgeRepository = ref.read(badgeAdminRepositoryProvider);
            final code = await badgeRepository.upsertBallonDorBadge(
              categoryKey: category.key,
              name: name,
              description: text,
              imageBytes: newImage,
              currentImageUrl: existingBadge?.imageUrl,
              existingCode: existingBadge?.code,
            );
            if (existingBadge == null) {
              await repository.adminSetBadge(category.key, code);
            }
          }
        }
      }
      await _load();
    } catch (_) {
      _say('Enregistrement impossible. Vérifie le nom.');
    }
  }

  Future<bool> _confirmDelete(String label, int votes) async {
    final lost = votes == 0
        ? 'Aucun vote n’a été donné dans cette catégorie.'
        : votes == 1
            ? '1 vote donné dans cette catégorie sera perdu.'
            : '$votes votes donnés dans cette catégorie seront perdus.';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => PfDialogue(
        scrollable: true,
        title: Text('Supprimer «\u00A0$label\u00A0» ?'),
        content: Text(
          '$lost Les nominés de la catégorie seront aussi '
          'supprimés. Cette action est définitive.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            key: const ValueKey('ceremony-confirm-delete'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    return ok == true;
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
        builder: (context, setLocal) => PfDialogue(
          title: Text(
            category.year == null
                ? 'Nominés · ${category.label}'
                : 'Nominés ${category.year} · ${category.label}',
          ),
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
      await repository.adminSetNominees(category.key, chosen.toList());
      _say('Nominés enregistrés.');
    } on PostgrestException catch (error) {
      // Vote terminé : le serveur dit pourquoi la liste ne change plus.
      _say(
        error.code == '22023' ? error.message : 'Enregistrement impossible.',
      );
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
                const Divider(height: 32),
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
                    // Pas « bouton » : la ligne en contient trois autres, qu'un
                    // lecteur d'écran ne lirait plus.
                    internalAddSemanticForOnTap: false,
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
