import 'package:petit_filet/features/badges/presentation/badge_text_editor.dart';
import 'package:petit_filet/features/badges/presentation/badge_threshold_editor.dart';
import 'package:petit_filet/features/players/presentation/photo_membre.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'dart:typed_data';

import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/equal_height_column.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_detail_sheet.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/badges/presentation/badge_image_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'badge_admin_nuit.dart';

/// Écran admin : créer un badge manuel dans le format visuel actuel et le
/// décerner à une personne.
class BadgeAdminPage extends ConsumerStatefulWidget {
  const BadgeAdminPage({super.key});

  @override
  ConsumerState<BadgeAdminPage> createState() => _BadgeAdminPageState();
}

class _BadgeAdminPageState extends ConsumerState<BadgeAdminPage> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  Uint8List? _badgeImageBytes;
  bool _creating = false;

  /// Sous-onglet des badges mystères : Manuel (faux) ou Automatique (vrai).
  bool _mysteryAutomatic = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _editNewBadgeImage() async {
    if (_creating) return;
    final badgeColor =
        parseBadgeColor(kCustomBadgeColorHex) ?? kDefaultBadgeColor;
    final edited = await showBadgeImageCropDialog(
      context,
      badgeColor: badgeColor,
      initialBytes: _badgeImageBytes,
    );
    if (edited == null || !mounted) return;
    setState(() => _badgeImageBytes = edited);
  }

  Future<bool> _createBadge() async {
    final name = _nameController.text.trim();
    final imageBytes = _badgeImageBytes;
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Donne un nom au badge.')));
      return false;
    }
    if (imageBytes == null || imageBytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choisis et recadre l’image du badge.')),
      );
      return false;
    }

    setState(() => _creating = true);
    try {
      final repo = ref.read(badgeAdminRepositoryProvider);
      await repo.createCustomBadge(
        name: name,
        description: _descController.text.trim(),
        imageBytes: imageBytes,
      );
      ref.invalidate(badgeCatalogProvider);
      if (mounted) {
        _nameController.clear();
        _descController.clear();
        setState(() => _badgeImageBytes = null);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Badge «\u00A0$name\u00A0» créé.')));
      }
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(humanizeError(error))));
      }
      return false;
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Widget _buildBadgeList(
    BuildContext context,
    AsyncValue<List<BadgeDef>> badgesAsync, {
    required bool mystery,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      children: [
        if (mystery) ...[
          _MysteryModeBar(
            automatic: _mysteryAutomatic,
            onChanged: (automatic) =>
                setState(() => _mysteryAutomatic = automatic),
          ),
          const SizedBox(height: 10),
        ],
        badgesAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: PfProgressIndicator()),
          ),
          error: (e, _) => Text(humanizeError(e)),
          data: (badges) {
            final filtered = badges.where((badge) {
              if (mystery != badge.isMystery) return false;
              return !mystery ||
                  badge.awardedAutomatically == _mysteryAutomatic;
            }).toList();
            if (mystery) {
              filtered.sort((a, b) => compareBadgeNames(a.name, b.name));
            }

            if (filtered.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Aucun badge.'),
              );
            }

            return EqualHeightColumn(
              spacing: 8,
              children: [
                for (final badge in filtered) _buildBadgeCard(context, badge),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildBadgeCard(BuildContext context, BadgeDef badge) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showBadgeDetailSheet(
          context,
          badge,
          onAward: () {
            Navigator.of(context).pop();
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (_) => _AwardSheet(badge: badge),
            );
          },
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: BadgeEmblem(
                  emoji: badge.emoji,
                  imageUrl: badge.imageUrl,
                  color: badge.color,
                  baremeLabel: baremeLabelFor(
                    badge.metric,
                    badge.threshold,
                  ),
                  descriptor: badgeDescriptorFor(
                    code: badge.code,
                    metric: badge.metric,
                    category: badge.category,
                    name: badge.name,
                  ),
                  showStar: badge.hasStar,
                  size: 81,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      badge.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (badge.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(badge.description),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BadgeImageEditorButton(
                    badge: badge,
                    compact: true,
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Libellé lu par le lecteur d'écran plus explicite que le mot affiché.
  Widget _tabLabel(String label, String spoken) {
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final badgesAsync = ref.watch(badgeCatalogProvider);

    return UnsavedChangesGuard(
      // L'image recadrée se perdait avec le reste.
      hasChanges: () =>
          _badgeImageBytes != null ||
          _nameController.text.trim().isNotEmpty ||
          _descController.text.trim().isNotEmpty,
      saving: _creating,
      confirm: (context) => NouveauDesign.actif
          ? confirmDiscardChanges(
              context,
              title: 'Quitter sans créer le badge\u00A0?',
              reste: 'Rester',
            )
          : confirmDiscardChanges(context),
      child: NouveauDesign.actif
          ? _BadgesNuit(
              badges: badgesAsync,
              nom: _nameController,
              description: _descController,
              image: _badgeImageBytes,
              cree: _creating,
              surImage: _editNewBadgeImage,
              surCree: _createBadge,
              relit: () => ref.invalidate(badgeCatalogProvider),
            )
          : DefaultTabController(
              length: 3,
              child: Scaffold(
                appBar: PfAppBar(title: const Text('Badges')),
                body: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: TabBar(
                          indicatorSize: TabBarIndicatorSize.tab,
                          indicatorColor: AppTheme.primaryBright,
                          labelColor: AppTheme.primaryBright,
                          unselectedLabelColor: AppTheme.textSecondary,
                          dividerColor: Colors.transparent,
                          tabs: [
                            Tab(
                                child:
                                    _tabLabel('Mystères', 'Badges mystères')),
                            Tab(child: _tabLabel('Communs', 'Badges communs')),
                            Tab(child: _tabLabel('Créer', 'Créer un badge')),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _buildBadgeList(
                            context,
                            badgesAsync,
                            mystery: true,
                          ),
                          _buildBadgeList(
                            context,
                            badgesAsync,
                            mystery: false,
                          ),
                          ListView(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                            children: [
                              _CreateBadgeCard(
                                nameController: _nameController,
                                descController: _descController,
                                imageBytes: _badgeImageBytes,
                                creating: _creating,
                                onEditImage: _editNewBadgeImage,
                                onCreate: _createBadge,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// Bande coupée en deux sous les onglets, visible dans « Mystères » :
/// Manuel à gauche, Automatique à droite.
class _MysteryModeBar extends StatelessWidget {
  const _MysteryModeBar({required this.automatic, required this.onChanged});

  final bool automatic;
  final ValueChanged<bool> onChanged;

  Widget _half(BuildContext context, String label, bool value) {
    final selected = automatic == value;
    return Expanded(
      // Un nœud d'accessibilité par moitié : les deux libellés étaient
      // fusionnés en un seul (« Manuel Automatique ») sans dire lequel
      // était choisi.
      child: Semantics(
        container: true,
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: Material(
          // Même apparence que les autres onglets sélectionnés de l'appli.
          color: selected ? AppTheme.selectedSurface : Colors.transparent,
          child: InkWell(
            onTap: selected ? null : () => onChanged(value),
            child: Container(
              height: 40,
              alignment: Alignment.center,
              child: Text(
                label,
                semanticsLabel: 'Badges mystères : $label',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: selected
                          ? AppTheme.primaryBright
                          : AppTheme.textSecondary,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final border = Theme.of(context).colorScheme.outlineVariant;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          _half(context, 'Manuel', false),
          Container(width: 1, height: 40, color: border),
          _half(context, 'Automatique', true),
        ],
      ),
    );
  }
}

class _CreateBadgeCard extends StatelessWidget {
  const _CreateBadgeCard({
    required this.nameController,
    required this.descController,
    required this.imageBytes,
    required this.creating,
    required this.onEditImage,
    required this.onCreate,
  });

  final TextEditingController nameController;
  final TextEditingController descController;
  final Uint8List? imageBytes;
  final bool creating;
  final VoidCallback onEditImage;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageBytes?.isNotEmpty == true;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Illustration',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  AnimatedBuilder(
                    animation: nameController,
                    builder: (context, _) => BadgeEmblem(
                      emoji: '🏅',
                      imageBytes: imageBytes,
                      color: kCustomBadgeColorHex,
                      descriptor: BadgeDescriptor(
                        nameController.text.trim().isEmpty
                            ? 'NOM DU BADGE'
                            : nameController.text.trim().toUpperCase(),
                      ),
                      size: 92,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: creating ? null : onEditImage,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Choisir et recadrer'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Information',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nameController,
              enabled: !creating,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nom du badge',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descController,
              enabled: !creating,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Description',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: creating || !hasImage ? null : onCreate,
                icon: creating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: PfProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add),
                label: const Text('Créer le badge'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Feuille pour décerner un badge.
///
/// Un badge décerné ne se retire plus : la liste ne propose donc que les
/// personnes qui ne l'ont pas encore, et chaque attribution est confirmée
/// avant d'être envoyée.
class _AwardSheet extends ConsumerStatefulWidget {
  const _AwardSheet({required this.badge});
  final BadgeDef badge;

  @override
  ConsumerState<_AwardSheet> createState() => _AwardSheetState();
}

class _AwardSheetState extends ConsumerState<_AwardSheet> {
  Set<String> _awardees = {};
  final Set<String> _busy = {};
  String _query = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final awardees = await ref
          .read(badgeAdminRepositoryProvider)
          .fetchAwardees(widget.badge.code);
      if (mounted) {
        setState(() {
          _awardees = awardees;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = humanizeError(e);
          _loading = false;
        });
      }
    }
  }

  void _relit() {
    setState(() {
      _error = null;
      _loading = true;
    });
    _load();
  }

  void _cherche(String v) => setState(() => _query = v.trim());

  Future<bool> _confirm(AdminPerson person) async {
    if (NouveauDesign.actif) {
      return nuitQuestion(
        context,
        titre: 'Décerner «\u00A0${widget.badge.name}\u00A0»\u00A0?',
        texte: '${person.name} recevra ce badge. Une fois décerné, il ne '
            'pourra plus lui être retiré.',
        oui: 'Décerner le badge',
      );
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => PfDialogue(
        scrollable: true,
        title: Text('Décerner «\u00A0${widget.badge.name}\u00A0» ?'),
        content: Text(
          '${person.name} recevra ce badge. Une fois décerné, il ne pourra '
          'plus lui être retiré.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Décerner'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _award(AdminPerson person) async {
    if (!await _confirm(person) || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy.add(person.id));
    try {
      await ref
          .read(badgeAdminRepositoryProvider)
          .awardBadge(widget.badge.code, person.id);
      if (!mounted) return;
      // La personne disparaît de la liste : elle a désormais le badge.
      setState(() => _awardees.add(person.id));
      messenger.showSnackBar(
        SnackBar(content: Text('Badge décerné à ${person.name}.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(humanizeError(e))));
    } finally {
      if (mounted) setState(() => _busy.remove(person.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final peopleAsync = ref.watch(adminPeopleProvider);
    if (NouveauDesign.actif) return _nuit(peopleAsync);
    final goalkeeperOnly = widget.badge.code == 'role_goalkeeper';
    final holders = _awardees.length;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: BadgeEmblem(
                  emoji: widget.badge.emoji,
                  imageUrl: widget.badge.imageUrl,
                  color: widget.badge.color,
                  baremeLabel: baremeLabelFor(
                    widget.badge.metric,
                    widget.badge.threshold,
                  ),
                  descriptor: badgeDescriptorFor(
                    code: widget.badge.code,
                    metric: widget.badge.metric,
                    category: widget.badge.category,
                    name: widget.badge.name,
                  ),
                  showStar: widget.badge.hasStar,
                  size: 81,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.badge.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (!_loading && _error == null) ...[
                      const SizedBox(height: 4),
                      Text(
                        switch (holders) {
                          0 => 'Encore décerné à personne.',
                          1 => 'Déjà décerné à 1 personne.',
                          _ => 'Déjà décerné à $holders personnes.',
                        },
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: 'Rechercher',
            ),
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
          const SizedBox(height: 8),
          if (_loading || _error != null)
            Padding(
              padding: const EdgeInsets.all(20),
              child: _error != null
                  ? Text(_error!)
                  : const Center(child: PfProgressIndicator()),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.5,
              ),
              child: peopleAsync.when(
                loading: () => const Center(child: PfProgressIndicator()),
                error: (e, _) => Text(humanizeError(e)),
                data: (people) {
                  final candidates = people
                      .where((p) => !goalkeeperOnly || p.isGoalkeeper)
                      .where((p) => !_awardees.contains(p.id))
                      .toList();
                  final filtered = _query.isEmpty
                      ? candidates
                      : candidates
                          .where((p) => nameContains(p.name, _query))
                          .toList();
                  return ListView(
                    shrinkWrap: true,
                    children: [
                      for (final p in filtered)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(p.name),
                          trailing: _busy.contains(p.id)
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: PfProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : FilledButton.tonal(
                                  onPressed:
                                      _busy.isEmpty ? () => _award(p) : null,
                                  child: const Text('Décerner'),
                                ),
                        ),
                      if (filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            candidates.isEmpty
                                ? goalkeeperOnly
                                    ? 'Tous les gardiens ont déjà ce badge.'
                                    : 'Tout le monde a déjà ce badge.'
                                : goalkeeperOnly
                                    ? 'Aucun gardien trouvé.'
                                    : 'Aucune personne trouvée.',
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
