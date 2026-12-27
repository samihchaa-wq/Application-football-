import 'package:image_picker/image_picker.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'dart:convert';

import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/widgets/kit_jersey.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/pf_info_button.dart';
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

  // Nouveau design : l'identité du club est sur la même page.
  Club? _club;
  final _nom = TextEditingController();
  final _court = TextEditingController();
  String? _fauteNom;
  String? _fauteCourt;
  bool _panne = false;
  bool _envoieLogo = false;

  void _redessine(VoidCallback change) => setState(change);

  @override
  void initState() {
    super.initState();
    _savedKits = _snapshot();
    if (NouveauDesign.actif) _lisClub();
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
    _court.dispose();
    super.dispose();
  }

  void _update(int index, ClubKit kit) => setState(() => _kits[index] = kit);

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

  void _addKit() {
    final created = _newKit();
    setState(() {
      _kits.add(created);
      _labels.add(TextEditingController(text: created.label));
    });
  }

  void _archive(int index) {
    final kit = _kits[index];
    if (_kits.where((entry) => entry.enabled && !entry.archived).length <= 1 &&
        kit.enabled &&
        !kit.archived) {
      _showMessage('Conserve au moins un maillot actif.');
      return;
    }
    setState(() {
      _kits[index] = kit.copyWith(archived: true, enabled: false);
    });
  }

  void _restore(int index) => setState(() {
        _kits[index] = _kits[index].copyWith(archived: false, enabled: true);
      });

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
      hasChanges: () =>
          _snapshot() != _savedKits || (NouveauDesign.actif && _identiteChange),
      confirm: confirmDiscardEdits,
      child: NouveauDesign.actif ? _nuit() : _page(context),
    );
  }

  Widget _page(BuildContext context) {
    return Scaffold(
      appBar: PfAppBar(
        title: const Text('Maillots du club'),
        actions: [
          PfInfoButton(
            key: const ValueKey('kits-info'),
            title: 'Maillots du club',
            message: 'Les maillots que tu proposes pour chaque match. Les '
                'joueurs voient celui retenu sur la fiche du match, les '
                'compositions et la vidéo.\n\n'
                'Le maillot du club s’ajoute automatiquement aux photos des '
                'joueurs. Les photos originales restent intactes.'
                '${ClubKits.usesDefaults ? '\n\nProposition tirée des couleurs du club : modifie-la puis enregistre.' : ''}',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          const SizedBox(height: 16),
          for (var i = 0; i < _kits.length; i++)
            if (!_kits[i].archived) ...[
              _KitEditor(
                key: ValueKey('kit-editor-${_kits[i].slot.id}'),
                kit: _kits[i],
                labelController: _labels[i],
                palette: palette,
                enabled: !_saving,
                onChanged: (kit) => _update(i, kit),
                onLabelChanged: () => setState(() {}),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: ValueKey('kit-archive-${_kits[i].slot.id}'),
                  onPressed: _saving ? null : () => _archive(i),
                  child: const Text('Supprimer ce maillot'),
                ),
              ),
              const SizedBox(height: 16),
            ],
          OutlinedButton(
            key: const ValueKey('club-kits-add'),
            onPressed: _saving ? null : _addKit,
            child: const Text('Ajouter un maillot'),
          ),
          if (_kits.any((kit) => kit.archived))
            ExpansionTile(
              title: const Text('Maillots archivés'),
              children: [
                for (var i = 0; i < _kits.length; i++)
                  if (_kits[i].archived)
                    ListTile(
                      title: Text(_kits[i].label),
                      trailing: TextButton(
                        key: ValueKey('kit-restore-${_kits[i].slot.id}'),
                        onPressed: _saving ? null : () => _restore(i),
                        child: const Text('Restaurer'),
                      ),
                    ),
              ],
            ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('club-kits-save'),
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Enregistrement…' : 'Enregistrer'),
          ),
        ],
      ),
    );
  }
}

class _KitEditor extends StatelessWidget {
  const _KitEditor({
    required this.kit,
    required this.labelController,
    required this.palette,
    required this.enabled,
    required this.onChanged,
    required this.onLabelChanged,
    super.key,
  });

  final ClubKit kit;
  final TextEditingController labelController;
  final Map<String, String> palette;
  final bool enabled;
  final ValueChanged<ClubKit> onChanged;
  final VoidCallback onLabelChanged;

  @override
  Widget build(BuildContext context) {
    final preview = kit.copyWith(
      label: labelController.text.trim().isEmpty
          ? kit.label
          : labelController.text.trim(),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Opacity(
                      opacity: kit.enabled ? 1 : .4,
                      child: SizedBox(
                        width: 54,
                        height: 62,
                        child: KitJersey(kit: preview),
                      ),
                    ),
                    const Text('Joueurs'),
                    Opacity(
                      opacity: kit.enabled ? 1 : .4,
                      child: SizedBox(
                        width: 54,
                        height: 62,
                        child: KitJersey(kit: preview, isGoalkeeper: true),
                      ),
                    ),
                    const Text('Gardien'),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      TextField(
                        key: ValueKey('kit-label-${kit.slot.id}'),
                        controller: labelController,
                        enabled: enabled,
                        maxLength: ClubKits.maxLabelLength,
                        decoration: const InputDecoration(
                          labelText: 'Nom du maillot',
                          counterText: '',
                        ),
                        onChanged: (_) => onLabelChanged(),
                      ),
                      SwitchListTile.adaptive(
                        key: ValueKey('kit-enabled-${kit.slot.id}'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Proposé pour les matchs'),
                        value: kit.enabled,
                        onChanged: enabled
                            ? (value) => onChanged(kit.copyWith(enabled: value))
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Joueurs', style: Theme.of(context).textTheme.titleSmall),
            _PatternChoice(
              key: ValueKey('kit-pattern-${kit.slot.id}'),
              value: kit.pattern,
              enabled: enabled,
              onChanged: (value) => onChanged(kit.copyWith(pattern: value)),
            ),
            const SizedBox(height: 8),
            _ColorChoice(
              label: 'Couleur du maillot',
              keyPrefix: 'kit-body-${kit.slot.id}',
              current: kit.body,
              palette: palette,
              enabled: enabled,
              onPick: (color) => onChanged(kit.copyWith(body: color)),
            ),
            const SizedBox(height: 12),
            _ColorChoice(
              label: 'Manches et col',
              keyPrefix: 'kit-trim-${kit.slot.id}',
              current: kit.trim,
              palette: palette,
              enabled: enabled,
              onPick: (color) => onChanged(kit.copyWith(trim: color)),
            ),
            const Divider(height: 28),
            Text('Gardien', style: Theme.of(context).textTheme.titleSmall),
            _PatternChoice(
              key: ValueKey('kit-goalkeeper-pattern-${kit.slot.id}'),
              value: kit.goalkeeperPattern,
              enabled: enabled,
              onChanged: (value) =>
                  onChanged(kit.copyWith(goalkeeperPattern: value)),
            ),
            const SizedBox(height: 8),
            _ColorChoice(
              label: 'Couleur du maillot de gardien',
              keyPrefix: 'kit-goalkeeper-body-${kit.slot.id}',
              current: kit.goalkeeperBody,
              palette: palette,
              enabled: enabled,
              onPick: (color) => onChanged(kit.copyWith(goalkeeperBody: color)),
            ),
            const SizedBox(height: 12),
            _ColorChoice(
              label: 'Manches et col du gardien',
              keyPrefix: 'kit-goalkeeper-trim-${kit.slot.id}',
              current: kit.goalkeeperTrim,
              palette: palette,
              enabled: enabled,
              onPick: (color) => onChanged(kit.copyWith(goalkeeperTrim: color)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({
    required this.label,
    required this.keyPrefix,
    required this.current,
    required this.palette,
    required this.enabled,
    required this.onPick,
  });

  final String label;
  final String keyPrefix;
  final Color current;
  final Map<String, String> palette;
  final bool enabled;
  final ValueChanged<Color> onPick;

  @override
  Widget build(BuildContext context) {
    final currentHex = colorToHex(current);
    // Une couleur déjà choisie hors palette (maillots par défaut tirés des
    // couleurs du club) reste affichée et sélectionnée.
    final options = {
      if (!palette.containsKey(currentHex)) currentHex: 'couleur actuelle',
      ...palette,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: hex, value: name) in options.entries)
              Semantics(
                button: true,
                selected: hex == currentHex,
                label: '$label : $name',
                child: InkWell(
                  key: ValueKey('$keyPrefix-$hex'),
                  customBorder: const CircleBorder(),
                  onTap: enabled ? () => onPick(AppTheme.parseHex(hex)!) : null,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppTheme.parseHex(hex),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: hex == currentHex
                            ? AppTheme.textPrimary
                            : AppTheme.outline,
                        width: hex == currentHex ? 3 : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PatternChoice extends StatelessWidget {
  const _PatternChoice({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final KitPattern value;
  final bool enabled;
  final ValueChanged<KitPattern> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: DropdownButtonFormField<KitPattern>(
          initialValue: value,
          decoration: const InputDecoration(labelText: 'Modèle du maillot'),
          isExpanded: true,
          items: [
            for (final pattern in KitPattern.values)
              DropdownMenuItem(value: pattern, child: Text(pattern.label)),
          ],
          onChanged: enabled
              ? (value) {
                  if (value != null) onChanged(value);
                }
              : null,
        ),
      );
}
