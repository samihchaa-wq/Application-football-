import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_nuit.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_add_player_sheet.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_remove_player_sheet.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_termine_nuit.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_squad_editing.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/formation_pitch_editor.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_squad_editor.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';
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

  /// Nouveau design : ce qui est touché sur le terrain ou le banc.
  final _choix = ChoixNuit();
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
    _choix.dispose();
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
        return MessageLiveNuit(
          _openError!,
          bouton: NuitBouton.rouge(
            'Réessayer',
            large: false,
            onTap: _openWorkspaceIfNeeded,
          ),
        );
      }
      if (_opening) {
        return const Center(
          child: PfLoader.page(
            message: 'Préparation du Live…',
            semanticLabel: 'Ouverture de l’espace de suivi en direct',
          ),
        );
      }
      return const MessageLiveNuit('Composition indisponible.');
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
            'Le Live n’a pas pu être préparé. '
            '${humanizeError(error)}\nRéférence : $reference',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
  }

  /// Le coach peut placer les joueurs.
  bool get _editable =>
      widget.canEdit &&
      (ClubRules.enabled(ClubFeature.liveSubstitutions) ||
          ClubRules.enabled(ClubFeature.liveFormationChanges));

  /// Nouveau design : la durée et le système, le banc et le terrain ; en bas de
  /// l'écran, le nombre de titulaires et « Démarrer le match ».
  Widget _nuit(BuildContext context, MatchComposition lineup) {
    final slots = formationForCode(lineup.formationCode).slots;
    final titulaires = lineup.entriesFor(MatchCompositionZone.field);
    final n = titulaires.length;
    final compte = Text(
      '$n titulaire${n > 1 ? 's' : ''} sur 11',
      style: NuitTexte.texte,
    );
    final demarre = NuitBouton.rouge(
      'Démarrer le match',
      marge: 20,
      large: boutonsDessous(context),
      occupe: _busy,
      onTap: () => _confirmAndStart(lineup),
    );
    return BasNuit(
      bas: !widget.canEdit
          ? null
          : boutonsDessous(context)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [compte, demarre],
                )
              : Row(
                  children: [
                    const SizedBox(width: 4),
                    Expanded(child: compte),
                    const SizedBox(width: 12),
                    demarre,
                  ],
                ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.canEdit) _buildSetupControls(lineup),
          MatchCompositionKitScope(
            matchId: widget.matchId,
            child: JeuNuit(
              choix: _choix,
              equipe: EquipeNuit(
                places: slots,
                onze: formationEntriesBySlot(slots, titulaires),
                banc: lineup.entriesFor(MatchCompositionZone.bench),
                live: const ReperesLive(seuls: true),
                surPlace: _editable
                    ? (entry, slot) => _dropOnSlot(lineup, entry, slot)
                    : null,
                surBanc:
                    _editable ? (entry) => _moveToBench(lineup, entry) : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoaded(BuildContext context, MatchComposition lineup) {
    return _nuit(context, lineup);
  }

  Widget _buildSetupControls(MatchComposition lineup) {
    final formation = formationForCode(lineup.formationCode);
    final controlsDisabled = _busy || _savingFormation;
    return ReglagesLiveNuit(
      key: const ValueKey('live-pre-kickoff-controls'),
      duree: _durationController,
      actif: !_busy,
      code: formation.code,
      surSysteme: controlsDisabled ||
              !ClubRules.enabled(ClubFeature.liveFormationChanges)
          ? null
          : () async {
              final code = await choisisSystemeNuit(
                context,
                titre: 'Système',
                code: formation.code,
              );
              if (code == null || !mounted) return;
              await _choix.bougeAuRetour(
                () => _changeFormation(lineup, code),
              );
            },
      surAjout:
          controlsDisabled || !ClubRules.enabled(ClubFeature.liveAddPlayers)
              ? null
              : () => showMatchLiveAddPlayerSheet(
                    context,
                    ref,
                    matchId: widget.matchId,
                  ),
      surRetrait:
          controlsDisabled || !ClubRules.enabled(ClubFeature.liveRemovePlayers)
              ? null
              : () => _removePlayer(lineup),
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
      // Le message « Action non confirmée » du Live suffit.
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
      // Le message « Action non confirmée » du Live suffit.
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
        builder: (context) => PfDialogue(
          scrollable: true,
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
      builder: (context) => PfDialogue(
        scrollable: true,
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
  const MatchLivePreKickoffSpectatorView({
    super.key,
    required this.bundle,
    this.namesOnly = false,
  });

  final MatchLiveStateBundle bundle;

  /// Nouveau design : les prénoms sans les photos, comme chez le coach.
  final bool namesOnly;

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
      return MessageLiveNuit(
        failed
            ? 'Impossible de charger la composition.'
            : 'Composition non publiée.',
        suite: failed
            ? 'Vérifie ta connexion, puis tire l’écran vers le bas pour '
                'réessayer.'
            : 'Elle s’affichera ici dès que le coach l’aura publiée.',
      );
    }
    final onze = lineup.entriesFor(MatchCompositionZone.field);
    final banc = lineup.entriesFor(MatchCompositionZone.bench);
    return MatchCompositionKitScope(
      matchId: bundle.session.matchId,
      child: namesOnly
          ? JeuNuit(
              equipe: EquipeNuit.lecture(
                onze,
                banc: banc,
                live: const ReperesLive(seuls: true),
              ),
            )
          : Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: NuitMesures.espace),
              child: CompoTermineeNuit(onze: onze, banc: banc),
            ),
    );
  }
}
