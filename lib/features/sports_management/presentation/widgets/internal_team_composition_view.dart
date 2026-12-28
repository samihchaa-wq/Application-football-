import 'dart:math' as math;

import 'package:petit_filet/core/widgets/joueur_glisse.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/formation_assignment.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/compo_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/widgets/pf_tap_target.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/match_kit_snapshot.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/widgets/kit_jersey.dart';
import 'package:petit_filet/features/sports_management/data/internal_match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/player_identity_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/domain/composition_publication_rules.dart';
import 'package:petit_filet/features/sports_management/domain/internal_match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/internal_player_grouping.dart';
import 'package:petit_filet/features/sports_management/domain/player_position_identity.dart';
import 'package:petit_filet/features/sports_management/domain/player_position_profiles.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/internal_team_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart'
    show CompositionPlayerTile, PlayerAvatar, SubstituteHistoryBadge;
import 'package:petit_filet/features/sports_management/presentation/widgets/formation_pitch_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'internal_team_composition_nuit.dart';
part 'internal_team_composition_widgets.dart';

/// Composition visuelle d'un « match entre nous ».
///
/// Les équipes restent libres et peuvent être inégales. Jusqu'à 11 joueurs
/// sont placés sur le terrain ; si une équipe dépasse 11 joueurs, le surplus
/// reste explicitement sur le banc.
class InternalTeamCompositionView extends ConsumerStatefulWidget {
  const InternalTeamCompositionView({
    super.key,
    required this.matchId,
    required this.editable,
  });

  final String matchId;
  final bool editable;

  @override
  ConsumerState<InternalTeamCompositionView> createState() =>
      _InternalTeamCompositionViewState();
}

class _InternalTeamCompositionViewState
    extends ConsumerState<InternalTeamCompositionView>
    with AutomaticKeepAliveClientMixin {
  final _team1Controller = TextEditingController();
  final _team2Controller = TextEditingController();

  List<InternalCompositionEntry>? _entries;

  /// Dernière version reçue du serveur, pour voir ce que les autres changent.
  InternalMatchComposition? _loaded;
  JerseyOption _team1Jersey = _defaultJersey(1);
  JerseyOption _team2Jersey = _defaultJersey(2);

  /// Maillots par défaut des deux équipes : les deux premiers que le club
  /// propose.
  static JerseyOption _defaultJersey(int teamNo) {
    final options = ClubKits.forInternalMatch;
    return options[teamNo == 1 ? 0 : 1].slot;
  }

  String? _team1FormationCode;
  String? _team2FormationCode;
  String? _selectedParticipantId;
  bool _dirty = false;
  bool _saving = false;

  /// Une saisie en cours reste en place, même loin dans le défilement.
  @override
  bool get wantKeepAlive => _dirty;
  bool _syncingNames = false;
  bool _notificationSent = false;
  int _viewMode = 0;
  int _terrainTeam = 1;

  /// Nouveau design : ce qui est touché sur le terrain, et les joueurs qui
  /// changent d'équipe.
  final _choix = ChoixNuit();

  void _metAJour(VoidCallback change) => setState(change);

  @override
  void initState() {
    super.initState();
    if (!widget.editable) _viewMode = 1;
    _team1Controller.addListener(_handleTeamNameChanged);
    _team2Controller.addListener(_handleTeamNameChanged);
  }

  @override
  void dispose() {
    _choix.dispose();
    _team1Controller
      ..removeListener(_handleTeamNameChanged)
      ..dispose();
    _team2Controller
      ..removeListener(_handleTeamNameChanged)
      ..dispose();
    super.dispose();
  }

  void _handleTeamNameChanged() {
    if (!mounted || _syncingNames) return;
    setState(() => _dirty = true);
  }

  void _initFrom(InternalMatchComposition composition) {
    _syncingNames = true;
    _team1Controller.text = composition.team1Name;
    _team2Controller.text = composition.team2Name;
    _syncingNames = false;
    final team1Count =
        composition.entries.where((entry) => entry.teamNo == 1).length;
    final team2Count =
        composition.entries.where((entry) => entry.teamNo == 2).length;
    final automaticTeam1 =
        internalDefaultFormationForPlayerCount(team1Count)?.code;
    final automaticTeam2 =
        internalDefaultFormationForPlayerCount(team2Count)?.code;
    // Côté joueur, la feuille reste telle qu'elle a été mise en ligne : un
    // désisté laisse sa place vide.
    final resetTeam1 = widget.editable &&
        composition.team1FormationCode != null &&
        composition.team1FormationCode != automaticTeam1;
    final resetTeam2 = widget.editable &&
        composition.team2FormationCode != null &&
        composition.team2FormationCode != automaticTeam2;
    _loaded = composition;
    _entries = [
      for (final entry in composition.entries)
        if ((entry.teamNo == 1 && resetTeam1) ||
            (entry.teamNo == 2 && resetTeam2))
          entry.copyWith(clearPlacement: true)
        else
          entry,
    ];
    _team1FormationCode = automaticTeam1;
    _team2FormationCode = automaticTeam2;
    _notificationSent = composition.notificationSent;

    final team1 =
        JerseyOption.fromId(composition.team1JerseyId) ?? _defaultJersey(1);
    final requestedTeam2 =
        JerseyOption.fromId(composition.team2JerseyId) ?? _defaultJersey(2);
    _team1Jersey = team1;
    _team2Jersey = requestedTeam2 == team1
        ? [
            for (final kit in ClubKits.forInternalMatch) kit.slot,
            ...JerseyOption.values,
          ].firstWhere((option) => option != team1)
        : requestedTeam2;
    _nommeNuit();
  }

  /// La liste des présents a bougé pendant une saisie : elle suit, et les
  /// joueurs déjà répartis gardent leur équipe. Sans cela l'enregistrement
  /// était refusé, et il fallait ressortir en perdant son travail.
  void _followOthers(InternalMatchComposition fresh) {
    final entries = _entries!;
    final before = {
      for (final entry in _loaded!.entries) entry.participantId: entry,
    };
    final overwritten = fresh.entries.any((entry) {
      final known = before[entry.participantId];
      return known != null &&
          (known.teamNo != entry.teamNo || known.slotLabel != entry.slotLabel);
    });
    _loaded = fresh;

    final mine = {for (final entry in entries) entry.participantId};
    final present = {for (final entry in fresh.entries) entry.participantId};
    final gone = [
      for (final entry in entries)
        if (!present.contains(entry.participantId)) entry,
    ];
    final added = [
      for (final entry in fresh.entries)
        if (!mine.contains(entry.participantId))
          entry.copyWith(clearTeam: true),
    ];
    if (gone.isNotEmpty || added.isNotEmpty) {
      setState(() {
        entries
          ..removeWhere((entry) => !present.contains(entry.participantId))
          ..addAll(added);
        gone
            .map((entry) => entry.teamNo)
            .whereType<int>()
            .toSet()
            .forEach(_invalidateTeamLayout);
      });
    }

    String names(List<InternalCompositionEntry> players) =>
        players.map((entry) => entry.displayName).join(', ');
    final news = [
      if (gone.isNotEmpty) 'Plus dans l’effectif\u00A0: ${names(gone)}.',
      if (added.isNotEmpty) 'À placer\u00A0: ${names(added)}.',
      if (overwritten)
        'Un autre admin vient d’enregistrer des équipes\u00A0: '
            'les tiennes les remplaceront si tu enregistres.',
    ];
    if (news.isNotEmpty) _showMessage(news.join(' '));
  }

  void _selectPlayer(InternalCompositionEntry entry) {
    if (!widget.editable) return;
    setState(() {
      _selectedParticipantId = _selectedParticipantId == entry.participantId
          ? null
          : entry.participantId;
    });
  }

  InternalCompositionEntry? get _selectedEntry {
    final entries = _entries;
    final selectedId = _selectedParticipantId;
    if (entries == null || selectedId == null) return null;
    for (final entry in entries) {
      if (entry.participantId == selectedId) return entry;
    }
    return null;
  }

  void _assignSelectedToTeam(int teamNo) {
    final entries = _entries;
    final selected = _selectedEntry;
    if (!widget.editable || entries == null || selected == null) return;

    final index = entries.indexWhere(
      (entry) => entry.participantId == selected.participantId,
    );
    if (index == -1) return;

    setState(() {
      final oldTeam = selected.teamNo;
      final nextTeam = oldTeam == teamNo ? null : teamNo;
      entries[index] = selected.copyWith(
        teamNo: nextTeam,
        clearTeam: nextTeam == null,
        clearPlacement: true,
      );
      if (oldTeam != null) _invalidateTeamLayout(oldTeam);
      if (nextTeam != null) _invalidateTeamLayout(nextTeam);
      _selectedParticipantId = null;
      _dirty = true;
    });
  }

  void _moveSelectedToUnassigned() {
    final entries = _entries;
    final selected = _selectedEntry;
    if (!widget.editable || entries == null || selected?.teamNo == null) return;
    final index = entries.indexWhere(
      (entry) => entry.participantId == selected!.participantId,
    );
    if (index == -1) return;

    setState(() {
      final oldTeam = selected!.teamNo!;
      entries[index] = selected.copyWith(clearTeam: true, clearPlacement: true);
      _invalidateTeamLayout(oldTeam);
      _selectedParticipantId = null;
      _dirty = true;
    });
  }

  void _invalidateTeamLayout(int teamNo) {
    final entries = _entries;
    if (entries == null) return;
    final placed = [
      for (final entry in entries)
        if (entry.teamNo == teamNo && entry.isPlaced)
          _InternalTeamCard._classic(entry),
    ];
    for (var index = 0; index < entries.length; index += 1) {
      if (entries[index].teamNo == teamNo &&
          entries[index].zone != 'available') {
        entries[index] = entries[index].copyWith(clearPlacement: true);
      }
    }
    final teamCount = entries.where((entry) => entry.teamNo == teamNo).length;
    final automaticCode =
        internalDefaultFormationForPlayerCount(teamCount)?.code;
    if (teamNo == 1) {
      _team1FormationCode = automaticCode;
    } else {
      _team2FormationCode = automaticCode;
    }
    if (NouveauDesign.actif) _gardePlacesNuit(teamNo, placed);
  }

  void _dropOnClassicSlot(
    int teamNo,
    MatchCompositionEntry moving,
    FootballFormationSlot slot,
  ) {
    final entries = _entries;
    if (!widget.editable || entries == null) return;
    final movingIndex = entries.indexWhere(
      (entry) =>
          entry.participantId == moving.participantId && entry.teamNo == teamNo,
    );
    if (movingIndex == -1) return;
    final current = entries[movingIndex];
    final occupantIndex = entries.indexWhere(
      (entry) =>
          entry.teamNo == teamNo &&
          entry.zone == 'field' &&
          entry.slotLabel == slot.label &&
          entry.participantId != moving.participantId,
    );
    final previousX = current.zone == 'field' ? current.x : null;
    final previousY = current.zone == 'field' ? current.y : null;
    final previousSlot = current.zone == 'field' ? current.slotLabel : null;
    final benchCount = entries
        .where((entry) => entry.teamNo == teamNo && entry.zone == 'bench')
        .length;

    setState(() {
      entries[movingIndex] = current.copyWith(
        zone: 'field',
        x: slot.position.dx,
        y: slot.position.dy,
        slotLabel: slot.label,
      );
      if (occupantIndex >= 0) {
        final occupant = entries[occupantIndex];
        entries[occupantIndex] = previousSlot == null
            ? occupant.copyWith(
                zone: 'bench',
                sortOrder: benchCount,
                clearSlot: true,
              )
            : occupant.copyWith(
                zone: 'field',
                x: previousX,
                y: previousY,
                slotLabel: previousSlot,
              );
      }
      _dirty = true;
    });
  }

  void _moveClassicToBench(int teamNo, MatchCompositionEntry moving) {
    final entries = _entries;
    if (!widget.editable || entries == null) return;
    final index = entries.indexWhere(
      (entry) =>
          entry.participantId == moving.participantId && entry.teamNo == teamNo,
    );
    if (index == -1) return;
    final teamSize = entries.where((entry) => entry.teamNo == teamNo).length;
    if (teamSize <= 11) {
      _showMessage('Le banc apparaît seulement au-delà de 11 joueurs.');
      return;
    }
    final benchCount = entries
        .where((entry) => entry.teamNo == teamNo && entry.zone == 'bench')
        .length;
    setState(() {
      entries[index] = entries[index].copyWith(
        zone: 'bench',
        sortOrder: benchCount,
        clearSlot: true,
      );
      _dirty = true;
    });
  }

  void _changeJersey(int teamNo, JerseyOption jersey) {
    if (!widget.editable) return;
    setState(() {
      if (teamNo == 1) {
        if (jersey == _team1Jersey) return;
        if (jersey == _team2Jersey) _team2Jersey = _team1Jersey;
        _team1Jersey = jersey;
      } else {
        if (jersey == _team2Jersey) return;
        if (jersey == _team1Jersey) _team1Jersey = _team2Jersey;
        _team2Jersey = jersey;
      }
      _dirty = true;
    });
  }

  Future<void> _savePaper() async {
    final entries = _entries;
    if (entries == null || _saving) return;

    setState(() => _saving = true);
    try {
      final saved = await ref
          .read(internalMatchCompositionRepositoryProvider)
          .savePaperState(
            matchId: widget.matchId,
            team1Name: _team1Controller.text,
            team2Name: _team2Controller.text,
            team1JerseyId: _team1Jersey.id,
            team2JerseyId: _team2Jersey.id,
            team1FormationCode: _team1FormationCode,
            team2FormationCode: _team2FormationCode,
            entries: entries,
          );
      if (!mounted) return;
      setState(() {
        _initFrom(saved);
        _selectedParticipantId = null;
        _dirty = false;
      });
      ref.invalidate(internalMatchCompositionProvider(widget.matchId));
      _showMessage(
        saved.online
            ? 'Composition enregistrée.'
            // Une équipe a changé de taille ou un joueur attend sa place : la
            // feuille disparaît chez les joueurs, il faut le dire.
            : 'Composition enregistrée. Les joueurs la verront quand les deux '
                'terrains seront complets.',
      );
    } catch (error, stackTrace) {
      AppLogger.error(
        'sports.internal_composition.save_paper',
        error,
        stackTrace,
      );
      _onSaveFailed(error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() async {
    final entries = _entries;
    if (entries == null || _saving) return;
    final validation = _validation(entries);
    if (!validation.canSave) {
      _showMessage(validation.message);
      return;
    }

    if (compositionPublicationWillNotify(
      alreadyPublished: _notificationSent,
      sheetNamesPlayers: entries.isNotEmpty,
      postMatch: false,
    )) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => PfDialogue(
          scrollable: true,
          title: const Text('Mettre les compositions en ligne\u00A0?'),
          content: const Text(
            'Enregistrer les deux terrains enverra «\u00A0Les compositions sont '
            'en ligne\u00A0» aux joueurs convoqués.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Mettre en ligne'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _saving = true);
    try {
      final saved =
          await ref.read(internalMatchCompositionRepositoryProvider).saveVisual(
                matchId: widget.matchId,
                team1Name: _team1Controller.text,
                team2Name: _team2Controller.text,
                team1JerseyId: _team1Jersey.id,
                team2JerseyId: _team2Jersey.id,
                team1FormationCode: _team1FormationCode!,
                team2FormationCode: _team2FormationCode!,
                entries: entries,
              );
      if (!mounted) return;
      setState(() {
        _initFrom(saved);
        _selectedParticipantId = null;
        _dirty = false;
      });
      ref.invalidate(internalMatchCompositionProvider(widget.matchId));
      _showMessage('Composition enregistrée.');
    } catch (error, stackTrace) {
      AppLogger.error('sports.internal_composition.save', error, stackTrace);
      _onSaveFailed(error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _onSaveFailed(Object error) {
    if (!mounted) return;
    _showMessage(humanizeError(error));
    // Souvent un joueur qui vient de répondre : la liste est relue tout de
    // suite pour que l'enregistrement suivant passe.
    ref.invalidate(internalMatchCompositionProvider(widget.matchId));
  }

  Future<void> _resetComposition() async {
    final entries = _entries;
    if (entries == null || _saving) return;
    final hasWork = entries.any(
          (entry) => entry.teamNo != null || entry.slotLabel != null,
        ) ||
        _team1FormationCode != null ||
        _team2FormationCode != null;
    if (!hasWork) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => PfDialogue(
        scrollable: true,
        title: const Text('Réinitialiser les compositions\u00A0?'),
        content: const Text(
          'Tous les joueurs des deux équipes seront remis dans '
          '«\u00A0Non affectés\u00A0». Les noms d’équipe et les maillots seront conservés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Réinitialiser'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    try {
      final saved = await ref
          .read(internalMatchCompositionRepositoryProvider)
          .resetVisual(widget.matchId);
      if (!mounted) return;
      setState(() {
        _initFrom(saved);
        _selectedParticipantId = null;
        _dirty = false;
      });
      ref.invalidate(internalMatchCompositionProvider(widget.matchId));
      _showMessage('Compositions remises à zéro.');
    } catch (error, stackTrace) {
      AppLogger.error('sports.internal_composition.reset', error, stackTrace);
      if (mounted) _showMessage(humanizeError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  _InternalValidation _validation(List<InternalCompositionEntry> entries) {
    final unassigned = entries.where((entry) => entry.teamNo == null).length;
    final team1 = entries.where((entry) => entry.teamNo == 1).toList();
    final team2 = entries.where((entry) => entry.teamNo == 2).toList();
    if (entries.isEmpty) {
      return const _InternalValidation(false, 'Aucun joueur convoqué.', 0);
    }
    if (unassigned > 0) {
      return _InternalValidation(
        false,
        'Il reste $unassigned joueur${unassigned > 1 ? 's' : ''} non affecté${unassigned > 1 ? 's' : ''}.',
        unassigned,
      );
    }
    if (team1.isEmpty || team2.isEmpty) {
      return const _InternalValidation(
        false,
        'Les deux équipes doivent contenir au moins un joueur.',
        0,
      );
    }
    final formation1 = internalFormationByCode(
      playerCount: team1.length,
      code: _team1FormationCode,
    );
    final formation2 = internalFormationByCode(
      playerCount: team2.length,
      code: _team2FormationCode,
    );
    if (formation1 == null || formation2 == null) {
      return const _InternalValidation(
        false,
        'Choisis la formation de chaque équipe.',
        0,
      );
    }
    final requiredStarters1 = team1.length > 11 ? 11 : team1.length;
    final requiredStarters2 = team2.length > 11 ? 11 : team2.length;
    final starters1 =
        team1.where((entry) => entry.zone == 'field').toList(growable: false);
    final starters2 =
        team2.where((entry) => entry.zone == 'field').toList(growable: false);
    final bench1 = team1.where((entry) => entry.zone == 'bench').length;
    final bench2 = team2.where((entry) => entry.zone == 'bench').length;
    if (starters1.length != requiredStarters1 ||
        starters2.length != requiredStarters2 ||
        bench1 != (team1.length - requiredStarters1) ||
        bench2 != (team2.length - requiredStarters2)) {
      return const _InternalValidation(
        false,
        'Place tous les titulaires sur le terrain.',
        0,
      );
    }
    final invalid1 = starters1.any(
      (entry) => !formation1.containsSlot(entry.slotLabel),
    );
    final invalid2 = starters2.any(
      (entry) => !formation2.containsSlot(entry.slotLabel),
    );
    if (invalid1 || invalid2) {
      return const _InternalValidation(
        false,
        'Un joueur occupe un poste qui n’appartient pas à la formation choisie.',
        0,
      );
    }
    if (_hasDuplicateSlots(starters1) || _hasDuplicateSlots(starters2)) {
      return const _InternalValidation(
        false,
        'Deux joueurs ne peuvent pas occuper le même poste.',
        0,
      );
    }
    return const _InternalValidation(true, '', 0);
  }

  bool _hasDuplicateSlots(List<InternalCompositionEntry> entries) {
    final slots =
        entries.map((entry) => entry.slotLabel).whereType<String>().toList();
    return slots.toSet().length != slots.length;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    updateKeepAlive();
    if (!widget.editable) return _buildContent(context);
    return UnsavedChangesGuard(
      hasChanges: () => _dirty,
      saving: _saving,
      child: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    // Équipes changées ailleurs (autre admin, joueur qui répond) : on suit,
    // sans effacer une saisie en cours ici.
    ref.listen(internalMatchCompositionProvider(widget.matchId),
        (previous, next) {
      final fresh = next.valueOrNull;
      if (next.isLoading || fresh == null || _entries == null) return;
      if (_saving || identical(fresh, previous?.valueOrNull)) return;
      if (_dirty) {
        _followOthers(fresh);
      } else {
        setState(() => _initFrom(fresh));
      }
    });
    final async = ref.watch(internalMatchCompositionProvider(widget.matchId));
    // Compteurs réservés à l'administrateur qui compose : le serveur les refuse
    // aux joueurs.
    final benchCounts = widget.editable
        ? ref.watch(_internalBenchCountsProvider(widget.matchId)).valueOrNull ??
            const <String, int>{}
        : const <String, int>{};
    final positionArchive = widget.editable
        ? ref.watch(playerPositionArchiveProvider).valueOrNull
        : const <String, PlayerPositionProfile>{};

    void retry() =>
        ref.invalidate(internalMatchCompositionProvider(widget.matchId));
    return async.when(
      loading: () => NouveauDesign.actif
          ? const PfDelayedReveal(child: NuitSeule.attend())
          : const Center(child: PfProgressIndicator()),
      error: (_, __) => NouveauDesign.actif
          ? NuitPanne(texte: 'Composition indisponible.', surReessaie: retry)
          : PfInlineErrorRetry(
              message: 'Composition indisponible.',
              onRetry: retry,
            ),
      data: (composition) {
        if (composition == null) {
          if (NouveauDesign.actif) {
            return const PhraseNuit('Match entre nous introuvable.');
          }
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text('Match entre nous introuvable.'),
            ),
          );
        }
        _entries ??= List.of(composition.entries);
        if (!_dirty && _team1Controller.text.isEmpty) _initFrom(composition);

        final entries = _entries!;
        final unassigned =
            entries.where((entry) => entry.teamNo == null).toList();
        final profilesByName = <String, PlayerPositionProfile>{
          for (final profile
              in (positionArchive ?? const <String, PlayerPositionProfile>{})
                  .values)
            normalizePlayerName(profile.displayName): profile,
        };
        List<InternalCompositionEntry> unassignedGroup(
          InternalPlayerGroup group,
        ) =>
            unassigned
                .where(
                  (entry) =>
                      internalPlayerGroupFor(
                        isGuest: entry.isGuest,
                        isGoalkeeper: entry.wearsGoalkeeperKit,
                        profile: profilesByName[
                            normalizePlayerName(entry.displayName)],
                      ) ==
                      group,
                )
                .toList(growable: false);
        final unassignedDefenders = unassignedGroup(
          InternalPlayerGroup.defenders,
        );
        final unassignedMidfielders = unassignedGroup(
          InternalPlayerGroup.midfielders,
        );
        final unassignedAttackers = unassignedGroup(
          InternalPlayerGroup.attackers,
        );
        final unassignedOther = unassignedGroup(InternalPlayerGroup.other);
        final team1 = entries.where((entry) => entry.teamNo == 1).toList();
        final team2 = entries.where((entry) => entry.teamNo == 2).toList();
        // En lecture historique, les deux équipes doivent garder les
        // couleurs fixées le jour du match, gardiens compris.
        final kitHistory =
            ref.watch(matchKitSnapshotProvider(widget.matchId)).valueOrNull;
        final frozenTeam1Kit = widget.editable ? null : kitHistory?.team1Kit;
        final frozenTeam2Kit = widget.editable ? null : kitHistory?.team2Kit;
        final validation = _validation(entries);
        final notOnlineYet = !widget.editable && !composition.online;

        if (NouveauDesign.actif) {
          return _contenuNuit(
            context,
            composition: composition,
            groupes: [
              ('Défenseurs', unassignedDefenders),
              ('Milieux', unassignedMidfielders),
              ('Attaquants', unassignedAttackers),
              ('Autres', unassignedOther),
            ],
            libres: unassigned,
            equipes: [team1, team2],
            figes: [frozenTeam1Kit, frozenTeam2Kit],
            fois: benchCounts,
            pasEnLigne: notOnlineYet,
          );
        }

        final terrainEntries = _terrainTeam == 1 ? team1 : team2;
        final terrainCard = CompositionKitScope(
          kit: (_terrainTeam == 1 ? frozenTeam1Kit : frozenTeam2Kit) ??
              (_terrainTeam == 1 ? _team1Jersey : _team2Jersey).kit,
          child: _InternalTeamCard(
            name: _terrainTeam == 1
                ? (_team1Controller.text.isEmpty
                    ? composition.team1Name
                    : _team1Controller.text)
                : (_team2Controller.text.isEmpty
                    ? composition.team2Name
                    : _team2Controller.text),
            controller: widget.editable
                ? (_terrainTeam == 1 ? _team1Controller : _team2Controller)
                : null,
            teamNo: _terrainTeam,
            jersey: _terrainTeam == 1 ? _team1Jersey : _team2Jersey,
            unavailableJersey: _terrainTeam == 1 ? _team2Jersey : _team1Jersey,
            entries: terrainEntries,
            savedFormationCode: widget.editable
                ? null
                : (_terrainTeam == 1
                    ? composition.team1FormationCode
                    : composition.team2FormationCode),
            editable: widget.editable,
            canReceiveSelected: _selectedEntry != null &&
                _selectedEntry!.teamNo != _terrainTeam,
            onAssignSelected: () => _assignSelectedToTeam(_terrainTeam),
            onJerseySelected: (jersey) => _changeJersey(_terrainTeam, jersey),
            onDroppedOnSlot: (moving, slot) =>
                _dropOnClassicSlot(_terrainTeam, moving, slot),
            onRemoveFromField: (moving) =>
                _moveClassicToBench(_terrainTeam, moving),
            finishedBenchCounts: benchCounts,
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.editable) ...[
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment<int>(
                    value: 0,
                    label: Text('Sur papier'),
                    icon: Icon(Icons.list_alt_outlined),
                  ),
                  ButtonSegment<int>(
                    value: 1,
                    label: Text('Sur terrain'),
                    icon: Icon(Icons.sports_soccer_outlined),
                  ),
                ],
                selected: {_viewMode},
                showSelectedIcon: false,
                onSelectionChanged: (selection) {
                  setState(() {
                    _viewMode = selection.first;
                    _selectedParticipantId = null;
                  });
                },
              ),
              const SizedBox(height: 16),
            ],
            if (_viewMode == 0) ...[
              if (unassigned.isNotEmpty || widget.editable) ...[
                Text(
                  'Non affectés (${unassigned.length})',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                _GroupedUnassignedPools(
                  defenders: unassignedDefenders,
                  midfielders: unassignedMidfielders,
                  attackers: unassignedAttackers,
                  other: unassignedOther,
                  editable: widget.editable,
                  selectedParticipantId: _selectedParticipantId,
                  canReceiveSelected: _selectedEntry?.teamNo != null,
                  onPoolTap: _moveSelectedToUnassigned,
                  onPlayerTap: _selectPlayer,
                ),
                const SizedBox(height: 16),
              ],
              _PaperTeams(
                team1Name: composition.team1Name,
                team2Name: composition.team2Name,
                team1Controller: widget.editable ? _team1Controller : null,
                team2Controller: widget.editable ? _team2Controller : null,
                team1Jersey: _team1Jersey,
                team2Jersey: _team2Jersey,
                frozenTeam1Kit: frozenTeam1Kit,
                frozenTeam2Kit: frozenTeam2Kit,
                team1: team1,
                team2: team2,
                editable: widget.editable,
                selectedParticipantId: _selectedParticipantId,
                onAssignTeam1: () => _assignSelectedToTeam(1),
                onAssignTeam2: () => _assignSelectedToTeam(2),
                onJersey1: (jersey) => _changeJersey(1, jersey),
                onJersey2: (jersey) => _changeJersey(2, jersey),
                onPlayerTap: _selectPlayer,
              ),
            ] else ...[
              SegmentedButton<int>(
                segments: [
                  ButtonSegment<int>(
                    value: 1,
                    label: Text(
                      _team1Controller.text.trim().isEmpty
                          ? composition.team1Name
                          : _team1Controller.text.trim(),
                    ),
                  ),
                  ButtonSegment<int>(
                    value: 2,
                    label: Text(
                      _team2Controller.text.trim().isEmpty
                          ? composition.team2Name
                          : _team2Controller.text.trim(),
                    ),
                  ),
                ],
                selected: {_terrainTeam},
                showSelectedIcon: false,
                onSelectionChanged: (selection) {
                  setState(() {
                    _terrainTeam = selection.first;
                    _selectedParticipantId = null;
                  });
                },
              ),
              const SizedBox(height: 14),
              if (notOnlineYet)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Text(
                      'Les compositions ne sont pas encore en ligne.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                terrainCard,
              // Arrivés après la mise en ligne : ils voient qu'il leur manque
              // une équipe, au lieu de se chercher en vain.
              if (!widget.editable &&
                  !notOnlineYet &&
                  unassigned.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  '${unassigned.length > 1 ? 'Pas encore placés' : 'Pas encore placé'}\u00A0: '
                  '${unassigned.map((entry) => entry.displayName).join(', ')}.',
                  textAlign: TextAlign.center,
                ),
              ],
            ],
            if (widget.editable) ...[
              const SizedBox(height: 16),
              if (_viewMode == 1 && !validation.canSave)
                Text(
                  validation.message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _saving ? null : _resetComposition,
                child: const Text('Réinitialiser'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _saving
                    ? null
                    : _viewMode == 0
                        ? _savePaper
                        : validation.canSave
                            ? _save
                            : null,
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: PfProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: const Text('Enregistrer la composition'),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _InternalValidation {
  const _InternalValidation(this.canSave, this.message, this.unassignedCount);

  final bool canSave;
  final String message;
  final int unassignedCount;
}

/// Profils indexés par participant du match. On réutilise exactement la même
/// identité canonique et le même historique que la simulation du onze.
final _internalBenchCountsProvider = FutureProvider.autoDispose
    .family<Map<String, int>, String>((ref, matchId) async {
  try {
    final history = await ref
        .watch(matchCompositionRepositoryProvider)
        .fetchFinishedBenchHistory(matchId);
    return history.counts;
  } catch (_) {
    return const {};
  }
});
