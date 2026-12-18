import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_add_player_sheet.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_remove_player_sheet.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_squad_editing.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_squad_editor.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_notice_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Avant le coup d'envoi suivi : reprend la composition publiée, permet de
/// la corriger en glisser-déposer, entre le temps de jeu, puis démarre.
class MatchLivePreKickoffPage extends ConsumerStatefulWidget {
  const MatchLivePreKickoffPage({
    super.key,
    required this.matchId,
    required this.bundle,
    required this.canEdit,
  });

  final String matchId;
  final MatchLiveStateBundle bundle;
  final bool canEdit;

  @override
  ConsumerState<MatchLivePreKickoffPage> createState() =>
      _MatchLivePreKickoffPageState();
}

class _MatchLivePreKickoffPageState
    extends ConsumerState<MatchLivePreKickoffPage> {
  late final TextEditingController _durationController = TextEditingController(
    text: '${widget.bundle.session.planPlannedDurationMinutes}',
  );
  bool _busy = false;
  bool _savingFormation = false;
  late bool _opening = widget.canEdit && !widget.bundle.session.sessionExists;
  String? _openError;

  @override
  void initState() {
    super.initState();
    if (_opening) {
      // setState ne peut pas être appelé pendant la phase de build : on
      // reporte l'ouverture au premier post-frame, une fois le premier
      // rendu (avec le loader) déjà affiché.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openWorkspaceIfNeeded();
      });
    }
  }

  @override
  void dispose() {
    _durationController.dispose();
    super.dispose();
  }

  MatchLiveStateController get _controller =>
      ref.read(matchLiveStateProvider(widget.matchId).notifier);

  // La session live doit exister avant que le banc/terrain ne soit
  // modifiable : c'est cet appel qui copie la composition publiée dans
  // l'espace de travail éditable. Sans lui, la page resterait bloquée sur
  // "Composition indisponible" et le bouton "Démarrer le match" ne
  // s'afficherait jamais.
  Future<void> _openWorkspaceIfNeeded() async {
    setState(() {
      _opening = true;
      _openError = null;
    });
    try {
      await _controller.openWorkspace();
    } catch (error) {
      if (mounted) setState(() => _openError = humanizeError(error));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lineup = widget.bundle.lineup;
    if (lineup == null) {
      if (_openError != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_openError!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _openWorkspaceIfNeeded,
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        );
      }
      if (_opening) {
        return const Center(
          child: PfLoader.page(
            message: 'Préparation du Tableau Blanc…',
            semanticLabel: 'Ouverture de l’espace de suivi en direct',
          ),
        );
      }
      return const Center(child: Text('Composition indisponible.'));
    }
    try {
      return _buildLoaded(context, lineup);
    } catch (error, stackTrace) {
      // Le détail technique va dans les journaux, avec une référence que le
      // support peut retrouver ; l'entraîneur ne voit qu'un message simple.
      final reference = AppLogger.error(
        'match_live.pre_kickoff.render',
        error,
        stackTrace,
      );
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Le Tableau Blanc n’a pas pu être préparé. '
            '${humanizeError(error)}\nRéférence : $reference',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
  }

  Widget _buildLoaded(BuildContext context, MatchComposition lineup) {
    // Cette liste est déjà imbriquée dans le scroll de la page qui l'affiche.
    // Sans shrinkWrap + NeverScrollableScrollPhysics, les deux listes se
    // disputent les gestes tactiles : scroll bloqué avant le bouton
    // « Démarrer le match » et glisser-déposer capturé par le mauvais niveau.
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        // Le bandeau du match (adversaire, date, heure) est déjà affiché en
        // haut de la fiche qui contient l'onglet Live : le répéter ici
        // poussait le terrain vers le bas.
        // Exactement le même bloc terrain/banc que le compte rendu
        // d'après-match : un seul éditeur d'effectif dans toute l'application.
        MatchSquadEditor(
          lineup: lineup,
          editable: widget.canEdit &&
              (ClubRules.enabled(ClubFeature.liveSubstitutions) ||
                  ClubRules.enabled(ClubFeature.liveFormationChanges)),
          header: widget.canEdit ? _buildSetupControls(lineup) : null,
          onDroppedOnSlot: (moving, slot) => _dropOnSlot(lineup, moving, slot),
          onMoveToBench: (entry) => _moveToBench(lineup, entry),
          // Le dispositif est rendu dans la ligne compacte ci-dessus : on
          // désactive donc le contrôle intégré de MatchSquadEditor ici.
          onFormationChanged: null,
          formationBusy: _busy || _savingFormation,
          namesOnly: true,
        ),
        if (widget.canEdit) ...[
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : () => _confirmAndStart(lineup),
            child: const Text('Démarrer le match'),
          ),
        ],
      ],
    );
  }

  Widget _buildSetupControls(MatchComposition lineup) {
    final formation = formationForCode(lineup.formationCode);
    final controlsDisabled = _busy || _savingFormation;

    InputDecoration decoration(String label) => InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
        );

    Widget iconAction({
      required IconData icon,
      required String tooltip,
      required VoidCallback? onPressed,
    }) =>
        IconButton.outlined(
          tooltip: tooltip,
          onPressed: onPressed,
          constraints: const BoxConstraints.tightFor(width: 48, height: 52),
          icon: Icon(icon),
        );

    // Une seule ligne : temps de jeu, dispositif, ajouter et retirer.
    return Row(
      key: const ValueKey('live-pre-kickoff-controls'),
      children: [
        Expanded(
          child: TextField(
            controller: _durationController,
            keyboardType: TextInputType.number,
            enabled: !_busy,
            decoration: decoration('Durée (min)'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<String>(
            key: ValueKey('squad-formation-${lineup.formationCode}'),
            initialValue: formation.code,
            isExpanded: true,
            decoration: decoration('Système'),
            items: [
              for (final item in footballFormations)
                DropdownMenuItem(value: item.code, child: Text(item.code)),
            ],
            onChanged: controlsDisabled ||
                    !ClubRules.enabled(ClubFeature.liveFormationChanges)
                ? null
                : (value) {
                    if (value != null) _changeFormation(lineup, value);
                  },
          ),
        ),
        const SizedBox(width: 8),
        iconAction(
          icon: Icons.person_add_alt_1_outlined,
          tooltip: 'Ajouter un joueur',
          onPressed:
              controlsDisabled || !ClubRules.enabled(ClubFeature.liveAddPlayers)
                  ? null
                  : () => showMatchLiveAddPlayerSheet(
                        context,
                        ref,
                        matchId: widget.matchId,
                      ),
        ),
        const SizedBox(width: 6),
        iconAction(
          icon: Icons.person_remove_outlined,
          tooltip: 'Retirer un joueur',
          onPressed: controlsDisabled ||
                  !ClubRules.enabled(ClubFeature.liveRemovePlayers)
              ? null
              : () => _removePlayer(lineup),
        ),
      ],
    );
  }

  Future<void> _removePlayer(MatchComposition lineup) async {
    if (!ClubRules.enabled(ClubFeature.liveRemovePlayers)) return;
    final removed = await showMatchLiveRemovePlayerPicker(
      context,
      candidates: [
        ...lineup.entriesFor(MatchCompositionZone.field),
        ...lineup.entriesFor(MatchCompositionZone.bench),
      ],
    );
    if (removed == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _controller.saveLiveLineup(
        entries: lineupWithoutPlayer(lineup, removed),
        expectedLineupRevision: widget.bundle.session.lineupRevision,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${removed.displayName} retiré du match.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        liveNoticeSnackBar(
          'Impossible de retirer ce joueur. L’état Live a été '
          'resynchronisé.',
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeFormation(
    MatchComposition lineup,
    String formationCode,
  ) async {
    if (_busy ||
        _savingFormation ||
        !ClubRules.enabled(ClubFeature.liveFormationChanges)) {
      return;
    }
    final nextCode = formationForCode(formationCode).code;
    if (formationForCode(lineup.formationCode).code == nextCode) return;

    setState(() => _savingFormation = true);
    try {
      final changed = repositionForFormation(lineup, nextCode);
      await _controller.changeFormation(
        formationCode: nextCode,
        entries: [for (final entry in changed.entries) entry.toRpcJson()],
        expectedLineupRevision: widget.bundle.session.lineupRevision,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        liveNoticeSnackBar(
          'Impossible de changer le dispositif. L’état Live a été '
          'resynchronisé.',
        ),
      );
    } finally {
      if (mounted) setState(() => _savingFormation = false);
    }
  }

  Future<void> _dropOnSlot(
    MatchComposition lineup,
    MatchCompositionEntry moving,
    FootballFormationSlot slot,
  ) async {
    if (moving.zone == MatchCompositionZone.field &&
        !ClubRules.enabled(ClubFeature.liveFormationChanges)) {
      return;
    }
    if (moving.zone != MatchCompositionZone.field &&
        !ClubRules.enabled(ClubFeature.liveSubstitutions)) {
      return;
    }
    final next = placeEntryOnSlot(lineup, moving, slot);
    await _controller.saveLiveLineup(
      entries: [for (final entry in next.entries) entry.toRpcJson()],
      expectedLineupRevision: widget.bundle.session.lineupRevision,
    );
  }

  Future<void> _moveToBench(
    MatchComposition lineup,
    MatchCompositionEntry moving,
  ) async {
    if (!ClubRules.enabled(ClubFeature.liveSubstitutions)) {
      return;
    }
    final next = moveEntryToBench(lineup, moving);
    await _controller.saveLiveLineup(
      entries: [for (final entry in next.entries) entry.toRpcJson()],
      expectedLineupRevision: widget.bundle.session.lineupRevision,
    );
  }

  Future<void> _confirmAndStart(MatchComposition lineup) async {
    final minutes = int.tryParse(_durationController.text.trim());
    if (minutes == null || minutes < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Entre un temps de jeu valide.')),
      );
      return;
    }
    // Terrain vide : le serveur refuse le compte rendu sans titulaire. On
    // empêche donc le départ au lieu de laisser le refus tomber après le match.
    final noStarter = lineup.entriesFor(MatchCompositionZone.field).isEmpty;
    if (noStarter) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Aucun titulaire sur le terrain'),
          content: const Text(
            'Place au moins un joueur sur le terrain avant de démarrer : '
            'sans titulaire, le compte rendu serait refusé.',
            key: ValueKey('live-start-no-starter-warning'),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Corriger'),
            ),
          ],
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Démarrer le match\u00A0?'),
        content: lineup.entriesFor(MatchCompositionZone.field).length == 1
            ? const Text(
                'Il n’y a qu’un seul titulaire sur le terrain. '
                'Démarrer quand même ?',
                key: ValueKey('live-start-one-starter-warning'),
              )
            : null,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Corriger'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Démarrer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      // Le téléphone a déjà obtenu la place de pilote auprès du serveur avant
      // d'afficher cet écran. On ne la force jamais localement ici.
      await _controller.openWorkspace(plannedDurationMinutes: minutes);
      await _controller.confirmStart();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

/// Avant le coup d'envoi, pour ceux qui ne pilotent pas : la composition
/// prévue, en lecture seule.
class MatchLivePreKickoffSpectatorView extends ConsumerWidget {
  const MatchLivePreKickoffSpectatorView({super.key, required this.bundle});

  final MatchLiveStateBundle bundle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // La session Live n'a pas encore d'effectif avant l'ouverture de son
    // espace de travail. Afficher la composition publiée dans ce cas.
    final published = bundle.lineup == null
        ? ref.watch(publishedMatchCompositionProvider(bundle.session.matchId))
        : null;
    final lineup = bundle.lineup ?? published?.valueOrNull;
    if (lineup == null) {
      if (published?.isLoading == true) {
        return const Center(
          child: PfLoader.page(message: 'Chargement de la composition…'),
        );
      }
      // Une phrase seule au milieu d'un écran vide ne disait ni quoi
      // attendre ni quoi faire : état vide complet, comme ailleurs.
      final failed = published?.hasError == true;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: PfEmptyState(
            icon: failed ? Icons.wifi_off_outlined : Icons.groups_outlined,
            tone: failed ? PfEmptyTone.alert : PfEmptyTone.neutral,
            title: failed
                ? 'Impossible de charger la composition.'
                : 'Composition non publiée.',
            message: failed
                ? 'Vérifie ta connexion, puis tire l’écran vers le bas pour '
                    'réessayer.'
                : 'Elle s’affichera ici dès que le coach l’aura publiée.',
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1,
          child: MatchCompositionKitScope(
            matchId: bundle.session.matchId,
            child: CompositionPitchWithBench(
              field: lineup.entriesFor(MatchCompositionZone.field),
              bench: lineup.entriesFor(MatchCompositionZone.bench),
            ),
          ),
        ),
      ],
    );
  }
}
