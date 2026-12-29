import 'package:image_picker/image_picker.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'dart:convert';

import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/features/players/data/kit_photos_repository.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/widgets/kit_jersey.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'club_kits_nuit.dart';

/// Maillots du club, réservés aux administrateurs : ajout libre de maillots,
/// chacun avec les couleurs des joueurs et du gardien, et proposé ou non
/// au choix pour un match.
class ClubKitsPage extends ConsumerStatefulWidget {
  const ClubKitsPage({super.key});

  @override
  ConsumerState<ClubKitsPage> createState() => _ClubKitsPageState();
}

class _ClubKitsPageState extends ConsumerState<ClubKitsPage> {
  /// Couleurs proposées, avec le nom lu par un lecteur d'écran.
  static const palette = <String, String>{
    '#FFFFFF': 'blanc',
    '#000000': 'noir',
    '#1B1F2A': 'anthracite',
    '#0B2545': 'bleu nuit',
    '#1A4AC0': 'bleu roi',
    '#1F6FEB': 'bleu',
    '#5BC0EB': 'bleu ciel',
    '#0E9F9A': 'turquoise',
    '#168A52': 'vert',
    '#7CB518': 'vert clair',
    '#FBE80C': 'jaune',
    '#F5A300': 'orange clair',
    '#E8590C': 'orange',
    '#D62828': 'rouge',
    '#7A1F2B': 'bordeaux',
    '#C2185B': 'rose',
    '#7B2CBF': 'violet',
    '#8D99AE': 'gris',
  };

  late List<ClubKit> _kits = List.of(ClubKits.all);
  late final List<TextEditingController> _labels = [
    for (final kit in _kits) TextEditingController(text: kit.label),
  ];
  bool _saving = false;
  late String _savedKits;

  // L'identité du club est sur la même page.
  Club? _club;
  final _nom = TextEditingController();
  String? _fauteNom;
  bool _panne = false;
  bool _envoieLogo = false;
  bool _enregistrePhotos = false;

  void _redessine(VoidCallback change) => setState(change);

  @override
  void initState() {
    super.initState();
    _savedKits = _snapshot();
    _lisClub();
  }

  List<ClubKit> get _currentKits => [
        for (var i = 0; i < _kits.length; i++)
          _kits[i].copyWith(label: _labels[i].text.trim()),
      ];

  String _snapshot() =>
      jsonEncode([for (final kit in _currentKits) kit.toJson()]);

  @override
  void dispose() {
    for (final controller in _labels) {
      controller.dispose();
    }
    _nom.dispose();
    super.dispose();
  }

  ClubKit _newKit() {
    var serial = _kits.length;
    JerseyOption? slot;
    do {
      slot = JerseyOption.fromId(
        'kit_${DateTime.now().microsecondsSinceEpoch}_${serial++}',
      );
    } while (_kits.any((kit) => kit.slot == slot));
    final template = _kits.firstWhere(
      (kit) => !kit.archived,
      orElse: () => ClubKits.defaultsFor().first,
    );
    final kit = template.copyWith(
        label: 'Maillot ${_kits.where((k) => !k.archived).length + 1}');
    // copyWith conserve le slot : on crée une nouvelle tenue avec son ID.
    return ClubKit(
      slot: slot!,
      label: kit.label,
      body: kit.body,
      trim: kit.trim,
      goalkeeperBody: kit.goalkeeperBody,
      goalkeeperTrim: kit.goalkeeperTrim,
      pattern: kit.pattern,
      goalkeeperPattern: kit.goalkeeperPattern,
      enabled: true,
    );
  }

  Future<bool> _save([String done = 'Maillots enregistrés.']) async {
    final kits = _currentKits;
    if (kits.any((kit) => kit.label.isEmpty)) {
      _showMessage('Donne un nom à chaque maillot.');
      return false;
    }
    if (!kits.any((kit) => kit.enabled)) {
      _showMessage('Au moins un maillot doit être proposé.');
      return false;
    }
    setState(() => _saving = true);
    try {
      final saved = await ref.read(clubRepositoryProvider).updateKits(kits);
      ClubKits.setFromJson([for (final kit in saved) kit.toJson()]);
      refreshClubConfiguration(ref.invalidate);
      if (!mounted) return true;
      setState(() => _kits = List.of(saved));
      _savedKits = _snapshot();
      _showMessage(done);
      return true;
    } catch (_) {
      if (mounted) _showMessage('Les maillots n’ont pas pu être enregistrés.');
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      saving: _saving,
      hasChanges: () => _snapshot() != _savedKits || (_identiteChange),
      confirm: confirmDiscardEdits,
      child: _nuit(),
    );
  }
}
