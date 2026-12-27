import 'package:petit_filet/features/players/presentation/photo_membre.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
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

  // Nouveau design.
  bool _ordre = false;
  int? _clos;
  Map<String, CeremonyNominees> _nomines = const {};

  /// Un réglage part parfois après la fermeture de la page : il s'enregistre
  /// quand même.
  late final ProviderContainer _boite =
      ProviderScope.containerOf(context, listen: false);

  @override
  void initState() {
    super.initState();
    _boite;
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
      if (NouveauDesign.actif) await _lisNomines();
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
    if (mounted) setState(() => _busy = true);
    try {
      final rules =
          await _boite.read(clubRepositoryProvider).setRule(rule.key, value);
      applyClubRules(rules);
      refreshClubConfiguration(_boite.invalidate);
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
            child: Text(
              NouveauDesign.actif ? 'Clôturer le vote' : 'Clôturer',
            ),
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
        await _sauveCategorie(category, label, hint, newImage);
      }
      await _load();
    } catch (_) {
      _say('Enregistrement impossible. Vérifie le nom.');
    }
  }

  Future<void> _sauveCategorie(
    CeremonyCategorySetup? category,
    String label,
    String hint,
    Uint8List? newImage,
  ) async {
    final depot = ref.read(ceremonyRepositoryProvider);
    final badge = category == null ? null : _badges[category.key];
    await depot.adminSaveCategory(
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
      final changed =
          badge != null && (badge.name != name || badge.description != text);
      if (newImage != null || changed) {
        final badgeRepository = ref.read(badgeAdminRepositoryProvider);
        final code = await badgeRepository.upsertBallonDorBadge(
          categoryKey: category.key,
          name: name,
          description: text,
          imageBytes: newImage,
          currentImageUrl: badge?.imageUrl,
          existingCode: badge?.code,
        );
        if (badge == null) {
          await depot.adminSetBadge(category.key, code);
        }
      }
    }
  }

  /// Nouveau design : la page d'une catégorie, avec ses nominés et son badge.
  Future<void> _ouvre([CeremonyCategorySetup? category]) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _PageCategorie(
          category: category,
          badge: category == null ? null : _badges[category.key],
          clos: _clos,
          nomines: _nomines[category?.key],
          lit: () => ref.read(ceremonyRepositoryProvider).adminNominees(
                category?.key ?? _categories.firstOrNull?.key ?? '',
              ),
          enregistre: (label, hint, image, nomines) async {
            final depot = ref.read(ceremonyRepositoryProvider);
            await _sauveCategorie(category, label, hint, image);
            var cle = category?.key;
            if (cle == null && nomines != null && nomines.isNotEmpty) {
              // La catégorie vient d'être créée : le serveur a choisi sa clé.
              final avant = {for (final c in _categories) c.key};
              cle = (await depot.adminSetup())
                  .where((c) => !avant.contains(c.key))
                  .firstOrNull
                  ?.key;
            }
            if (cle != null && nomines != null) {
              await depot.adminSetNominees(cle, nomines.toList());
            }
          },
          supprime: () async {
            final depot = ref.read(ceremonyRepositoryProvider);
            final votes = await depot.adminCategoryVoteCount(category!.key);
            if (!mounted || !await _confirmDelete(category.label, votes)) {
              return false;
            }
            await depot.adminDeleteCategory(category.key);
            return true;
          },
          fini: (mot) {
            _load();
            _say(mot);
          },
        ),
      ),
    );
  }

  /// Le nombre de nominés de chaque catégorie, et si le vote est terminé : un
  /// plus, dont l'absence ne bloque rien.
  Future<void> _lisNomines() async {
    final depot = ref.read(ceremonyRepositoryProvider);
    final categories = _categories;
    try {
      final lus = await Future.wait([
        for (final c in categories) depot.adminNominees(c.key),
      ]);
      if (!mounted) return;
      setState(() => _nomines = {
            for (final (i, c) in categories.indexed) c.key: lus[i],
          });
    } catch (_) {}
    try {
      final etat = await depot.fetchState();
      if (mounted) setState(() => _clos = etat.isClosed ? etat.year : null);
    } catch (_) {}
  }

  Widget _nuit() {
    final actif = _rules[ClubRules.yearCeremonyEnabledKey];
    final jours = _rules[ClubRules.yearCeremonyDaysKey];
    final heure = _rules[ClubRules.yearCeremonyEndHourKey];
    final ouvert = actif?.value == 1;
    String? dit(int i, CeremonyCategorySetup c) {
      final n = _nomines[c.key]?.players.where((p) => p.nominated).length;
      final finale = i > 0 && i == _categories.length - 1;
      final mots = n == null
          ? null
          : n == 0
              ? 'Aucun nominé pour l’instant'
              : AppFormats.counted(n, 'nominé');
      if (!finale) return mots;
      return mots == null ? 'Dévoilée en finale' : '$mots, dévoilée en finale';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NuitBulle(
          titre: 'Ballon d’or',
          child: NuitLignes([
            if (actif != null)
              NuitInterrupteur(
                key: const ValueKey('club-rule-year_ceremony_enabled'),
                texte: 'Cérémonie de fin d’année',
                dit: 'Les joueurs votent pour les nominés de chaque '
                    'catégorie.',
                marge: NuitMesures.marge,
                valeur: ouvert,
                occupe: _busy,
                onChange: (v) => _toggle(actif, v),
              ),
            if (ouvert && jours != null)
              NuitPas(
                key: const ValueKey('ceremony-days'),
                nom: 'Durée du vote',
                dit: (v) =>
                    'Le vote reste ouvert ${AppFormats.counted(v, 'jour')}.',
                valeur: jours.value,
                min: jours.min,
                max: jours.max,
                enregistre: (v) => _setRule(jours, v),
              ),
            if (ouvert && heure != null)
              NuitPas(
                key: const ValueKey('ceremony-end-hour'),
                nom: 'Fin du vote',
                dit: (v) => 'Les résultats sont dévoilés à ${v}h00.',
                montre: (v) => '${v}h',
                valeur: heure.value,
                min: heure.min,
                max: heure.max,
                enregistre: (v) => _setRule(heure, v),
              ),
            if (ouvert)
              NuitLigne(
                key: const ValueKey('ceremony-close'),
                nom: 'Clôturer le vote maintenant',
                dit: 'Les résultats sont dévoilés aussitôt',
                onTap: _close,
              ),
          ]),
        ),
        if (ouvert)
          NuitBulle(
            titre: 'Catégories du Ballon d’or',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_categories.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                    child: Text(
                      'Crée une première catégorie, puis choisis ses nominés.',
                      style: NuitTexte.texte.enGris,
                    ),
                  )
                else ...[
                  NuitLignes([
                    for (final (i, c) in _categories.indexed)
                      if (_ordre)
                        _LigneOrdre(
                          key: ValueKey('ceremony-order-${c.key}'),
                          nom: c.label,
                          dit: i > 0 && i == _categories.length - 1
                              ? 'Dévoilée en finale'
                              : null,
                          monte: i == 0 ? null : () => _move(c, -1),
                          descend: i == _categories.length - 1
                              ? null
                              : () => _move(c, 1),
                        )
                      else
                        NuitLigne(
                          key: ValueKey('ceremony-category-${c.key}'),
                          nom: c.label,
                          dit: dit(i, c),
                          onTap: () => _ouvre(c),
                        ),
                  ]),
                ],
                Padding(
                  padding: NuitBulle.dans,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_ordre)
                        NuitBouton.noir(
                          'Terminer',
                          icone: NuitIcones.check,
                          onTap: () => setState(() => _ordre = false),
                        )
                      else ...[
                        NuitBouton.noir(
                          'Ajouter une catégorie',
                          key: const ValueKey('ceremony-add-category'),
                          icone: NuitIcones.ajouter,
                          onTap: _ouvre,
                        ),
                        if (_categories.length > 1) ...[
                          const SizedBox(height: 8),
                          NuitBouton.noir(
                            'Changer l’ordre',
                            onTap: () => setState(() => _ordre = true),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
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
          NouveauDesign.actif
              ? '$lost Ses nominés seront aussi supprimés. C’est définitif.'
              : '$lost Les nominés de la catégorie seront aussi '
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
            child: Text(
              NouveauDesign.actif ? 'Supprimer la catégorie' : 'Supprimer',
            ),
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
    if (NouveauDesign.actif) {
      if (!_loading && !_failed) return _nuit();
      return NuitBulle(
        titre: 'Ballon d’or',
        interieur: NuitBulle.dans,
        child: _loading
            ? const Center(child: PfProgressIndicator())
            : Text(
                'Impossible de charger la cérémonie.',
                style: NuitTexte.texte.enGris,
              ),
      );
    }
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

class _LigneOrdre extends StatelessWidget {
  const _LigneOrdre({
    required this.nom,
    required this.dit,
    required this.monte,
    required this.descend,
    super.key,
  });

  final String nom;
  final String? dit;
  final VoidCallback? monte;
  final VoidCallback? descend;

  Widget _fleche(IconData icone, String mot, VoidCallback? onTap) => Semantics(
        button: true,
        enabled: onTap != null,
        label: '$mot $nom',
        excludeSemantics: true,
        onTap: onTap,
        child: NuitAppui(
          onTap: onTap,
          child: Opacity(
            opacity: onTap == null ? .35 : 1,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: NuitCouleurs.sol,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icone, size: 24),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nom, style: NuitTexte.texte),
                  if (dit != null) Text(dit!, style: NuitTexte.petit.enGris),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _fleche(NuitIcones.monte, 'Monter', monte),
            const SizedBox(width: 8),
            _fleche(NuitIcones.descend, 'Descendre', descend),
          ],
        ),
      );
}

/// Nouveau design : une catégorie, son nom, ses nominés et son badge.
class _PageCategorie extends StatefulWidget {
  const _PageCategorie({
    required this.category,
    required this.badge,
    required this.clos,
    required this.nomines,
    required this.lit,
    required this.enregistre,
    required this.supprime,
    required this.fini,
  });

  final CeremonyCategorySetup? category;
  final CeremonyBadge? badge;

  /// L'année dont le vote est terminé.
  final int? clos;
  final CeremonyNominees? nomines;
  final Future<CeremonyNominees> Function() lit;

  /// `nomines` vide : la liste n'a pas changé.
  final Future<void> Function(
    String label,
    String hint,
    Uint8List? image,
    Set<String>? nomines,
  ) enregistre;
  final Future<bool> Function() supprime;

  /// La page se ferme : la liste se relit et dit [mot].
  final void Function(String mot) fini;

  @override
  State<_PageCategorie> createState() => _PageCategorieState();
}

class _PageCategorieState extends State<_PageCategorie> {
  late final _nom = TextEditingController(text: widget.category?.label);
  late final _dit = TextEditingController(text: widget.category?.hint);
  List<CeremonyPlayerChoice>? _joueurs;
  bool _panne = false;
  Set<String> _avant = const {};
  final Set<String> _choisis = {};
  Uint8List? _image;
  bool _occupe = false;
  String? _fauteNom;
  String? _faute;

  bool get _neuve => widget.category == null;
  bool get _clos => widget.clos != null && widget.category?.year == widget.clos;
  bool get _nominesChanges =>
      _choisis.length != _avant.length || !_choisis.containsAll(_avant);
  bool get _change => _neuve
      ? _nom.text.trim().isNotEmpty || _choisis.isNotEmpty
      : _nom.text.trim() != widget.category!.label.trim() ||
          _dit.text.trim() != widget.category!.hint.trim() ||
          _image != null ||
          _nominesChanges;

  @override
  void initState() {
    super.initState();
    if (widget.nomines case final n?) {
      _recoit(n);
    } else {
      _lit();
    }
  }

  @override
  void dispose() {
    _nom.dispose();
    _dit.dispose();
    super.dispose();
  }

  void _recoit(CeremonyNominees n) {
    _joueurs = n.players;
    if (_neuve) return;
    _avant = {
      for (final p in n.players)
        if (p.nominated) p.id,
    };
    _choisis
      ..clear()
      ..addAll(_avant);
  }

  Future<void> _lit() async {
    setState(() => _panne = false);
    try {
      final n = await widget.lit();
      if (mounted) setState(() => _recoit(n));
    } catch (_) {
      if (mounted) setState(() => _panne = true);
    }
  }

  Future<void> _enregistre() async {
    if (_nom.text.trim().isEmpty) {
      setState(() => _fauteNom = 'Donne un nom à la catégorie.');
      return;
    }
    setState(() {
      _occupe = true;
      _faute = null;
    });
    try {
      await widget.enregistre(
        _nom.text,
        _dit.text,
        _image,
        _nominesChanges ? _choisis : null,
      );
      if (!mounted) return;
      Navigator.pop(context);
      widget.fini(_neuve ? 'Catégorie créée.' : 'Catégorie enregistrée.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _occupe = false;
        // Le serveur dit pourquoi il refuse (vote terminé, nom trop long).
        _faute = error is PostgrestException && error.code == '22023'
            ? error.message
            : 'Enregistrement impossible. Réessaie.';
      });
    }
  }

  Future<void> _supprime() async {
    try {
      if (!await widget.supprime() || !mounted) return;
      Navigator.pop(context);
      widget.fini('Catégorie supprimée.');
    } catch (_) {
      if (mounted) setState(() => _faute = 'Suppression impossible. Réessaie.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    final joueurs = _clos
        ? _joueurs?.where((p) => _choisis.contains(p.id)).toList()
        : _joueurs;
    return UnsavedChangesGuard(
      saving: _occupe,
      hasChanges: () => _change,
      confirm: confirmDiscardEdits,
      child: NuitPage(
        titre: category?.label ?? 'Nouvelle catégorie',
        enfants: [
          NuitBulle(
            titre: 'Catégorie',
            interieur: NuitBulle.dans,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NuitChamp(
                  nom: 'Nom',
                  controleur: _nom,
                  actif: !_occupe,
                  max: 60,
                  majuscules: TextCapitalization.sentences,
                  erreur: _fauteNom,
                  surChange: (_) => setState(() => _fauteNom = null),
                ),
                const SizedBox(height: 12),
                NuitChamp(
                  nom: 'Description',
                  controleur: _dit,
                  actif: !_occupe,
                  max: 120,
                  aide: 'Facultatif.',
                  majuscules: TextCapitalization.sentences,
                  surChange: (_) => setState(() {}),
                ),
              ],
            ),
          ),
          NuitBulle(
            titre:
                'Nominés${category?.year == null ? '' : ' ${category!.year}'}',
            droite: _choisis.isEmpty
                ? 'Aucun nominé'
                : AppFormats.counted(_choisis.length, 'nominé'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_clos) ...[
                  Padding(
                    padding: NuitBulle.dans,
                    child: Text(
                      'Le vote ${widget.clos} est terminé\u00A0: ses nominés '
                      'ne changent plus.',
                      style: NuitTexte.texte.enGris,
                    ),
                  ),
                ],
                if (_panne)
                  Padding(
                    padding: NuitBulle.dans,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Liste indisponible.',
                            style: NuitTexte.texte.enGris),
                        const SizedBox(height: 12),
                        NuitBouton.noir('Réessayer', onTap: _lit),
                      ],
                    ),
                  )
                else if (joueurs == null)
                  const Padding(
                    padding: NuitBulle.dans,
                    child: Center(child: PfProgressIndicator()),
                  )
                else if (joueurs.isEmpty)
                  Padding(
                    padding: NuitBulle.dans,
                    child: Text(
                      _clos ? 'Aucun nominé.' : 'Aucun joueur à proposer.',
                      style: NuitTexte.texte.enGris,
                    ),
                  )
                else
                  NuitLignes([
                    for (final p in joueurs)
                      if (_clos)
                        NuitLigne(
                          avant: PhotoMembre(
                            profil: p.id,
                            nom: p.name,
                            taille: 44,
                          ),
                          nom: p.name,
                        )
                      else
                        NuitCoche(
                          avant: PhotoMembre(
                            profil: p.id,
                            nom: p.name,
                            taille: 44,
                          ),
                          texte: p.name,
                          marge: NuitMesures.marge,
                          valeur: _choisis.contains(p.id),
                          onChange: _occupe
                              ? null
                              : (v) => setState(
                                    () => v
                                        ? _choisis.add(p.id)
                                        : _choisis.remove(p.id),
                                  ),
                        ),
                  ]),
              ],
            ),
          ),
          if (category != null) ...[
            NuitBulle(
              titre: 'Badge du vainqueur',
              interieur: const EdgeInsets.all(NuitMesures.marge),
              child: Row(
                children: [
                  BadgeEmblem(
                    emoji: '🏆',
                    imageBytes: _image,
                    imageUrl: widget.badge?.imageUrl,
                    color: kBallonDorBadgeColorHex,
                    descriptor: BadgeDescriptor(
                      _nom.text.trim().toUpperCase(),
                      category.year?.toString(),
                      true,
                    ),
                    size: 104,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Il reprend le nom et la description de la '
                          'catégorie.',
                          style: NuitTexte.texte,
                        ),
                        const SizedBox(height: 12),
                        NuitBouton.noir(
                          'Changer l’image',
                          onTap: _occupe
                              ? null
                              : () async {
                                  final image = await showBadgeImageCropDialog(
                                    context,
                                    badgeColor: const Color(0xFF14161C),
                                    initialBytes: _image,
                                    transparentBackground: true,
                                  );
                                  if (image != null && mounted) {
                                    setState(() => _image = image);
                                  }
                                },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NuitMesures.espace,
              ),
              child: NuitBouton.noir(
                'Supprimer cette catégorie',
                onTap: _occupe ? null : _supprime,
              ),
            ),
          ],
        ],
        bas: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_faute != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 2, 6, 10),
                  child: Text(
                    _faute!,
                    style: NuitTexte.texte.copyWith(color: NuitCouleurs.non),
                  ),
                ),
              ),
            NuitBouton.rouge(
              'Enregistrer',
              occupe: _occupe,
              onTap: _change ? _enregistre : null,
            ),
          ],
        ),
      ),
    );
  }
}
