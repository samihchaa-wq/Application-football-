import 'package:petit_filet/features/badges/presentation/badge_text_editor.dart';
import 'package:petit_filet/features/badges/presentation/badge_threshold_editor.dart';
import 'package:petit_filet/features/players/presentation/photo_membre.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'dart:typed_data';

import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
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
      confirm: (context) => confirmDiscardChanges(
        context,
        title: 'Quitter sans créer le badge\u00A0?',
        reste: 'Rester',
      ),
      child: _BadgesNuit(
        badges: badgesAsync,
        nom: _nameController,
        description: _descController,
        image: _badgeImageBytes,
        cree: _creating,
        surImage: _editNewBadgeImage,
        surCree: _createBadge,
        relit: () => ref.invalidate(badgeCatalogProvider),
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
    return nuitQuestion(
      context,
      titre: 'Décerner «\u00A0${widget.badge.name}\u00A0»\u00A0?',
      texte: '${person.name} recevra ce badge. Une fois décerné, il ne '
          'pourra plus lui être retiré.',
      oui: 'Décerner le badge',
    );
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
    return _nuit(peopleAsync);
  }
}
