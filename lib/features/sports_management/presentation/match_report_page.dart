import 'dart:async';

import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/core/network/confirmed_write.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_nuit.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_remove_player_sheet.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/features/sports_management/data/match_sport_report_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_match_finalization_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:petit_filet/features/sports_management/domain/match_report_score_sync.dart';
import 'package:petit_filet/features/sports_management/domain/match_sport_report.dart';
import 'package:petit_filet/features/sports_management/domain/match_squad_editing.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/formation_pitch_editor.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_goal_actions_editor.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/rendu_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_squad_editor.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:petit_filet/core/widgets/pf_status_banner.dart';
import 'package:petit_filet/features/matches/presentation/match_details_page.dart'
    show CancelledMatchBanner;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/theme/pf_button_styles.dart';

/// Écran « Compte rendu » : deux onglets, une seule validation.
///
/// Il sert aux trois cas : saisir un match terminé sans suivi en direct,
/// corriger le récapitulatif après un Live, et corriger un match déjà validé
/// pendant la fenêtre de correction. On passe librement d'un onglet à l'autre
/// sans rien perdre : tout reste local jusqu'au bouton du bas.
class MatchReportPage extends ConsumerWidget {
  const MatchReportPage({super.key, required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Match annulé : ni compte rendu ni validation (APP-27).
    final cancelled =
        ref.watch(matchDetailsProvider(matchId)).valueOrNull?.isCancelled ??
            false;
    if (NouveauDesign.actif) {
      return FicheNuit(
        titre: 'Compte rendu',
        enfants: [
          cancelled
              ? const CancelledMatchBanner()
              : MatchReportView(matchId: matchId),
        ],
      );
    }
    return Scaffold(
      appBar: PfAppBar(
        title: const Text('Compte rendu'),
      ),
      body: cancelled
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: const [CancelledMatchBanner()],
            )
          : MatchReportView(matchId: matchId),
    );
  }
}

/// Le compte rendu sans échafaudage de page : le Tableau Blanc l'insère
/// directement dans son onglet une fois le match terminé.
class MatchReportView extends ConsumerStatefulWidget {
  const MatchReportView({
    super.key,
    required this.matchId,
    this.onPublished,
    this.embedded = false,
  });

  final String matchId;
  final VoidCallback? onPublished;

  /// `true` quand le compte rendu est posé dans une page qui défile déjà
  /// (l'onglet Live). Il s'affiche alors en pleine hauteur, sans zone de
  /// défilement propre : tout descend avec la page, bouton de validation
  /// compris.
  final bool embedded;

  @override
  ConsumerState<MatchReportView> createState() => _MatchReportViewState();
}

class _MatchReportViewState extends ConsumerState<MatchReportView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  MatchSportReport? _report;
  MatchComposition? _lineup;
  List<MatchGoalAction> _goals = const [];
  int _scoreOwn = 0;
  int _scoreAdverse = 0;
  int _localKeySeed = 0;

  bool _loading = true;
  bool _saving = false;

  /// Nouveau design : la question restée ouverte pendant l'écriture. C'est elle
  /// qui montre le travail en cours, la page dessous ne change pas.
  QuestionNuit? _question;
  bool get _occupe => _saving && _question == null;

  /// `true` dès que la saisie diffère de l'état enregistré : quitter l'écran
  /// demande alors confirmation au lieu de tout perdre en silence.
  bool _edited = false;
  String? _error;

  /// Dernier refus du serveur à la validation. Il reste affiché au-dessus du
  /// bouton (un simple message en bas d'écran passait inaperçu).
  String? _submitError;

  /// Nouveau design : ce qui est touché sur le terrain ou le banc, et le
  /// premier but sans buteur.
  final _choix = ChoixNuit();
  final _aCompleter = GlobalKey();

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _choix.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final report = await ref
          .read(matchSportReportRepositoryProvider)
          .fetch(widget.matchId);
      if (!mounted) return;
      setState(() => _adopt(report));
    } catch (error) {
      if (mounted) setState(() => _error = humanizeError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Reprend l'état serveur, en complétant les faits manquants : un match
  /// terminé sans Live arrive avec un score et aucun but, il faut donc créer
  /// les buts à compléter.
  void _adopt(MatchSportReport report) {
    _edited = false;
    _report = report;
    _lineup = report.lineup;
    _scoreOwn = report.finalization.scoreOwn;
    _scoreAdverse = report.finalization.scoreAdverse;
    _goals = sortChronologically(report.goalActions);
    final plan = planScoreChange(
      goalActions: _goals,
      scoreOwn: _scoreOwn,
      scoreAdverse: _scoreAdverse,
    );
    if (plan.ownToAdd > 0 || plan.opponentToAdd > 0) {
      _goals = addMissingGoals(
        goalActions: _goals,
        plan: plan,
        nextLocalKey: () => _localKeySeed++,
      );
    }
    // Si les faits enregistrés dépassent le score (cas historique), le score
    // suit les faits : ils sont la référence.
    if (plan.ownToRemove > 0) {
      _scoreOwn = countGoals(_goals, MatchGoalTeamSide.own);
    }
    if (plan.opponentToRemove > 0) {
      _scoreAdverse = countGoals(_goals, MatchGoalTeamSide.opponent);
    }
  }

  bool get _editable => _report?.isEditable ?? false;

  /// Match pas encore joué : le serveur refuse la validation avant le coup
  /// d'envoi tant que le Live n'est pas terminé. On le dit avant la saisie.
  bool get _notPlayedYet {
    final report = _report;
    if (report == null || report.isCorrection || report.liveFinished) {
      return false;
    }
    return ServerClock.now().isBefore(report.finalization.kickoffAt);
  }

  List<MatchCompositionEntry> get _squad =>
      _lineup == null ? const [] : squadEntries(_lineup!);

  Set<String> get _squadIds =>
      {for (final entry in _squad) entry.participantId};

  // ------------------------------------------------------------- effectif

  void _updateLineup(MatchComposition next) {
    setState(() {
      _edited = true;
      _lineup = next;
      // Un joueur qui n'est plus dans l'effectif perd ses attributions, mais
      // son but reste au score.
      final present = {
        for (final entry in squadEntries(next)) entry.participantId,
      };
      for (final goal in _goals) {
        final scorer = goal.scorerParticipantId;
        final assist = goal.assistParticipantId;
        if (scorer != null && !present.contains(scorer)) {
          _goals = detachParticipant(
            goalActions: _goals,
            participantId: scorer,
          );
        }
        if (assist != null && !present.contains(assist)) {
          _goals = detachParticipant(
            goalActions: _goals,
            participantId: assist,
          );
        }
      }
    });
  }

  void _dropOnSlot(MatchCompositionEntry moving, slot) {
    final lineup = _lineup;
    if (lineup == null || !_editable) return;
    if (wouldExceedStarterLimit(lineup, moving) &&
        !_slotIsOccupied(lineup, slot)) {
      _showMessage('Il ne peut pas y avoir plus de $kMaxStarters titulaires.');
      return;
    }
    _updateLineup(placeEntryOnSlot(lineup, moving, slot));
  }

  bool _slotIsOccupied(MatchComposition lineup, slot) {
    return lineup.entriesFor(MatchCompositionZone.field).any(
          (entry) =>
              (Offset(entry.x ?? .5, entry.y ?? .5) - slot.position).distance <
              .12,
        );
  }

  void _moveToBench(MatchCompositionEntry moving) {
    final lineup = _lineup;
    if (lineup == null || !_editable) return;
    _updateLineup(moveEntryToBench(lineup, moving));
  }

  void _removeFromSquad(MatchCompositionEntry moving) {
    final lineup = _lineup;
    if (lineup == null || !_editable) return;
    _updateLineup(removeEntryFromSquad(lineup, moving));
  }

  void _changeFormation(String formationCode) {
    final lineup = _lineup;
    if (lineup == null || !_editable) return;
    try {
      _updateLineup(repositionForFormation(lineup, formationCode));
    } on StateError catch (error) {
      _showMessage(error.message);
    }
  }

  // --------------------------------------------------------------- score

  Future<void> _changeScore({required bool own, required int next}) async {
    if (!_editable || _saving) return;
    final side = own ? MatchGoalTeamSide.own : MatchGoalTeamSide.opponent;
    final current = countGoals(_goals, side);
    if (next == current) return;

    if (next > current) {
      final plan = planScoreChange(
        goalActions: _goals,
        scoreOwn: own ? next : _scoreOwn,
        scoreAdverse: own ? _scoreAdverse : next,
      );
      setState(() {
        _edited = true;
        _goals = addMissingGoals(
          goalActions: _goals,
          plan: plan,
          nextLocalKey: () => _localKeySeed++,
        );
        if (own) {
          _scoreOwn = next;
        } else {
          _scoreAdverse = next;
        }
      });
      return;
    }

    // Le score baisse : on ne supprime jamais un but au hasard.
    final removed = await _askWhichGoalsToRemove(
      side: side,
      count: current - next,
    );
    if (removed == null || !mounted) return;
    final goalsBefore = _goals;
    final scoreOwnBefore = _scoreOwn;
    final scoreAdverseBefore = _scoreAdverse;
    setState(() {
      _edited = true;
      _goals = removeGoals(goalActions: _goals, localKeys: removed);
      if (own) {
        _scoreOwn = next;
      } else {
        _scoreAdverse = next;
      }
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          // Sinon, avec son bouton, il reste et cache « Valider ».
          persist: NouveauDesign.actif ? false : null,
          content: Text(
            removed.length == 1 ? 'But supprimé.' : 'Buts supprimés.',
          ),
          action: SnackBarAction(
            label: 'Annuler',
            onPressed: () {
              if (!mounted) return;
              setState(() {
                _goals = goalsBefore;
                _scoreOwn = scoreOwnBefore;
                _scoreAdverse = scoreAdverseBefore;
              });
            },
          ),
        ),
      );
  }

  Future<Set<String>?> _askWhichGoalsToRemove({
    required MatchGoalTeamSide side,
    required int count,
  }) {
    final candidates = _goals.where((goal) => goal.teamSide == side).toList();
    final selected = <String>{};
    if (NouveauDesign.actif) {
      return quelsButsNuit(context, candidates, count, _goalLabel);
    }
    return showDialog<Set<String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => PfDialogue(
          title: Text(
            count == 1
                ? 'Quel but veux-tu supprimer\u00A0?'
                : 'Quels $count buts veux-tu supprimer\u00A0?',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final goal in candidates)
                  CheckboxListTile(
                    dense: true,
                    value: selected.contains(goal.localKey),
                    onChanged: (checked) => setDialogState(() {
                      if (checked == true) {
                        if (selected.length < count) {
                          selected.add(goal.localKey);
                        }
                      } else {
                        selected.remove(goal.localKey);
                      }
                    }),
                    title: Text(_goalLabel(goal)),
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
              style: PfButtonStyles.danger,
              onPressed: selected.length == count
                  ? () => Navigator.pop(dialogContext, {...selected})
                  : null,
              child: const Text('Supprimer'),
            ),
          ],
        ),
      ),
    );
  }

  String _goalLabel(MatchGoalAction goal) {
    final minute = goal.minute == null ? 'Minute inconnue' : "${goal.minute}'";
    if (!goal.isOwnTeam) {
      return '$minute · ${goal.isOwnGoal ? 'CSC ${ClubIdentity.name}' : _opponentName}';
    }
    if (goal.isOwnGoal) return '$minute · CSC adverse';
    return '$minute · ${goal.scorerName ?? 'Buteur non attribué'}';
  }

  String get _opponentName => _report?.opponentName ?? 'Adversaire';

  // ------------------------------------------------------- faits du match

  void _updateGoal(MatchGoalAction updated) {
    setState(() {
      _edited = true;
      _goals = [
        for (final goal in _goals)
          if (goal.localKey == updated.localKey) updated else goal,
      ];
    });
  }

  void _reorderGoals(int oldIndex, int newIndex) {
    setState(() {
      _edited = true;
      _goals = moveGoal(
        goalActions: _goals,
        oldIndex: oldIndex,
        newIndex: newIndex,
      );
    });
  }

  // ---------------------------------------------------------- validation

  String? get _squadIssue {
    final lineup = _lineup;
    if (lineup == null) return 'Effectif indisponible.';
    final field = lineup.entriesFor(MatchCompositionZone.field).length;
    if (field > kMaxStarters) {
      return 'Il ne peut pas y avoir plus de $kMaxStarters titulaires.';
    }
    if (_squad.isEmpty) {
      return 'Place au moins un joueur sur le terrain ou le banc.';
    }
    // Un compte rendu sans titulaire fausse les statistiques (refusé aussi
    // par le serveur).
    if (field == 0) {
      return 'Place au moins un titulaire sur le terrain avant de valider.';
    }
    return null;
  }

  String? get _factsIssue => validateGoalActions(
        goalActions: _goals,
        scoreOwn: _scoreOwn,
        scoreAdverse: _scoreAdverse,
        squadParticipantIds: _squadIds,
      );

  Future<void> _submit() async {
    final report = _report;
    final lineup = _lineup;
    if (report == null || lineup == null || _saving) return;
    final issue = _squadIssue ?? _factsIssue;
    if (issue != null) {
      _showMessage(issue);
      return;
    }

    final unattributed = _goals.where((goal) => goal.hasUnknownScorer).length;
    final hasWarning = unattributed > 0;
    // Première validation depuis la fiche du match : le score de la question
    // s'envolera vers le match terminé.
    final question = NouveauDesign.actif &&
            widget.embedded &&
            widget.onPublished == null &&
            !report.isCorrection &&
            !NuitMouvement.calme(context) &&
            GoRouter.maybeOf(context) != null
        ? QuestionNuit()
        : null;
    final confirmed = NouveauDesign.actif
        ? await _confirmeNuit(report, lineup, unattributed, question)
        : await showDialog<bool>(
            context: context,
            builder: (dialogContext) => PfDialogue(
              title: Text(
                report.isCorrection
                    ? 'Corriger le compte rendu\u00A0?'
                    : 'Valider le compte rendu\u00A0?',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${report.finalization.isHome ? '${ClubIdentity.name} $_scoreOwn – $_scoreAdverse $_opponentName' : '$_opponentName $_scoreAdverse – $_scoreOwn ${ClubIdentity.name}'} · '
                      '${AppFormats.counted(lineup.entriesFor(MatchCompositionZone.field).length, 'titulaire')} · '
                      '${AppFormats.counted(lineup.entriesFor(MatchCompositionZone.bench).length, 'remplaçant')}.',
                    ),
                    if (unattributed > 0) ...[
                      const SizedBox(height: 10),
                      Text(
                        key: const ValueKey('report-unattributed-warning'),
                        style: TextStyle(
                          color: Theme.of(dialogContext).colorScheme.error,
                        ),
                        unattributed == 1
                            ? 'Un but reste sans buteur attribué.'
                            : '$unattributed buts restent sans buteur attribué.',
                      ),
                    ],
                    const SizedBox(height: 10),
                    const Text(
                      'Les buts, passes décisives, présences et clean sheets '
                      'sont recalculés à partir de ce compte rendu.',
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text(hasWarning ? 'Corriger' : 'Annuler'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text(
                    hasWarning
                        ? 'Valider quand même'
                        : report.isCorrection
                            ? 'Corriger'
                            : 'Valider',
                  ),
                ),
              ],
            ),
          );
    if (confirmed != true) return;

    setState(() {
      _saving = true;
      _submitError = null;
      _question = question;
    });
    var envole = false;
    try {
      final saved = await ref.read(matchSportReportRepositoryProvider).submit(
            matchId: widget.matchId,
            knownVersion: report.finalization.version,
            scoreOwn: _scoreOwn,
            scoreAdverse: _scoreAdverse,
            lineup: lineup,
            goalActions: _goals,
            reason: report.isCorrection
                ? 'Correction du compte rendu'
                : 'Validation du compte rendu',
          );
      if (!mounted) return;
      setState(() => _adopt(saved));
      ref.invalidate(matchDetailsProvider(widget.matchId));
      ref.invalidate(publishedSportMatchResultProvider(widget.matchId));
      final premiere = saved.finalization.version <= 1;
      final message = NouveauDesign.actif
          ? '${premiere ? 'Compte rendu validé' : 'Correction enregistrée'}. '
              'Les statistiques sont à jour.'
          : premiere
              ? 'Compte rendu validé et statistiques synchronisées.'
              : 'Correction enregistrée · version '
                  '${saved.finalization.version}.';
      if (question != null && premiere) {
        envole = true;
        _envole(question, message);
        return;
      }
      _showMessage(message);
      widget.onPublished?.call();
      // Première validation : on revient à la fiche du match, où le résultat
      // est visible (sinon on restait sur le formulaire sans savoir où aller).
      if (widget.onPublished == null && premiere) {
        GoRouter.maybeOf(context)?.go('/matches/${widget.matchId}');
      }
    } on WriteOutcomeUnknown catch (error, stackTrace) {
      // Renvoyer le compte rendu serait enregistré comme une correction, avec
      // sa trace dans le journal d'administration et un second recalcul des
      // statistiques. On demande donc une relecture plutôt qu'une nouvelle
      // validation.
      AppLogger.error('match_report.submit_outcome_unknown', error, stackTrace);
      ref.invalidate(matchDetailsProvider(widget.matchId));
      ref.invalidate(publishedSportMatchResultProvider(widget.matchId));
      if (mounted) {
        _showMessage(
          'Connexion interrompue : le compte rendu a peut-être été '
          'enregistré. Actualise la page avant de revalider.',
        );
      }
    } catch (error) {
      // PT409 : quelqu'un d'autre a validé pendant la saisie. Rien n'a été
      // écrasé, on montre sa version, qui se corrige comme les autres.
      final replaced = error is PostgrestException && error.code == 'PT409';
      if (replaced) await _load();
      if (mounted) {
        final message = replaced
            ? 'Ce compte rendu vient d’être validé par quelqu’un d’autre\u00A0: '
                'voici sa version. Tes changements n’ont pas été enregistrés.'
            : humanizeError(error);
        setState(() => _submitError = message);
        _showMessage(message);
      }
    } finally {
      if (!envole) question?.ferme?.call();
      if (mounted) {
        setState(() {
          _saving = false;
          _question = null;
        });
      }
    }
  }

  /// Le match terminé prend la place de la saisie, sous la question : son score
  /// y volera dès que la page sera prête. D'où on venait reste dessous.
  void _envole(QuestionNuit question, String message) {
    final matchId = widget.matchId;
    ref
      ..invalidate(publishedMatchCompositionProvider(matchId))
      ..invalidate(matchGoalActionsProvider(matchId))
      ..invalidate(sportMotmVoteProvider(matchId));
    final messages = ScaffoldMessenger.of(context);
    final ferme = question.ferme;
    question.ferme = () {
      ferme?.call();
      messages.showSnackBar(SnackBar(content: Text(message)));
    };
    final envol = EnvolNuit.depuis(context, question);
    final router = GoRouter.of(context);
    final fiche = '/matches/$matchId';
    if (Navigator.of(context).canPop()) {
      unawaited(router.replace<void>(fiche, extra: envol));
    } else {
      router.go(fiche, extra: envol);
    }
    if (envol == null) question.ferme!();
  }

  Future<void> _addPlayer() async {
    final report = _report;
    final lineup = _lineup;
    if (report == null || lineup == null || !_editable || _saving) return;

    final removed = removedEntries(lineup);
    final sheet = _AddPlayerSheet(
      removed: removed,
      roster: report.addableRoster,
      guests: report.addableGuests,
    );
    final choice = NouveauDesign.actif
        ? await nuitFeuille<_AddPlayerChoice>(
            context,
            titre: 'Ajouter un joueur',
            contenu: (_) => sheet,
            bas: (context) =>
                NuitBouton.noir('Fermer', onTap: () => Navigator.pop(context)),
          )
        : await showModalBottomSheet<_AddPlayerChoice>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            showDragHandle: true,
            builder: (_) => sheet,
          );
    if (choice == null || !mounted) return;

    if (choice.participantId != null) {
      _updateLineup(restoreEntryToSquad(lineup, choice.participantId!));
      return;
    }

    setState(() => _saving = true);
    try {
      final refreshed =
          await ref.read(matchSportReportRepositoryProvider).attachPlayer(
                matchId: widget.matchId,
                seasonPlayerId: choice.seasonPlayerId,
                guestPlayerId: choice.guestPlayerId,
                reason: 'Ajout d’un joueur au compte rendu',
              );
      if (!mounted) return;
      // Le serveur connaît maintenant le joueur : on garde les modifications
      // locales en cours et on ajoute seulement le nouveau venu sur le banc.
      setState(() {
        final known = {
          for (final entry in lineup.entries) entry.participantId,
        };
        final additions = refreshed.lineup.entries
            .where((entry) => !known.contains(entry.participantId))
            .map((entry) => entry.moveTo(MatchCompositionZone.bench))
            .toList();
        _report = refreshed.copyWith(
          lineup: lineup,
          goalActions: _goals,
        );
        _lineup = lineup.copyWith(entries: [...lineup.entries, ...additions]);
      });
    } catch (error) {
      if (mounted) _showMessage(humanizeError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ----------------------------------------------------------------- vue

  @override
  Widget build(BuildContext context) {
    // Validé par quelqu'un d'autre pendant que l'écran est ouvert : sa version
    // s'affiche. Une saisie commencée n'est jamais remplacée sans le dire,
    // c'est la validation qui l'annonce.
    ref.listen(matchInfoProvider(widget.matchId), (_, next) {
      final validated = next.valueOrNull?.isFinished ?? false;
      final waiting = !_loading && !_saving && !_edited;
      if (validated && waiting && _report?.isCorrection == false) _load();
    });

    if (_loading) {
      return NouveauDesign.actif
          ? const NuitSeule.attend()
          : const Center(child: PfProgressIndicator());
    }
    if (_error != null && _report == null) {
      if (NouveauDesign.actif) {
        return NuitSeule(
          titre: _error!,
          bouton: NuitBouton.rouge('Réessayer', large: false, onTap: _load),
        );
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }
    final report = _report;
    final lineup = _lineup;
    if (report == null || lineup == null) return const SizedBox.shrink();

    return UnsavedChangesGuard(
      hasChanges: () => _edited,
      saving: _saving,
      confirm: (context) => confirmDiscardChanges(
        context,
        title: 'Quitter sans valider\u00A0?',
        message: 'Le compte rendu n’est pas encore validé\u00A0: ce que tu as '
            'saisi sera perdu.',
      ),
      child: NouveauDesign.actif
          ? _nuit(context, report, lineup)
          : Column(
              mainAxisSize:
                  widget.embedded ? MainAxisSize.min : MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!report.isEditable) const _ReadOnlyNotice(),
                // Juste après « Fin du match », la page change sans prévenir et le
                // bouton de validation est tout en bas : on dit où l'on est et quoi
                // faire.
                if (widget.embedded && _editable && !report.isCorrection)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: PfStatusBanner(
                      key: ValueKey('match-report-next-step'),
                      title: 'Compte rendu du match',
                      message:
                          'Vérifie le score, l’effectif et les buteurs, puis '
                          'touche «\u00A0Valider le compte rendu\u00A0» en bas de page.',
                      tone: PfStatusTone.info,
                      compact: true,
                    ),
                  ),
                _ReportScoreHeader(
                  opponentName: report.opponentName,
                  ownIsHome: report.finalization.isHome,
                  scoreOwn: _scoreOwn,
                  scoreAdverse: _scoreAdverse,
                  enabled: _editable && !_saving,
                  onOwnChanged: (value) => _changeScore(own: true, next: value),
                  onAdverseChanged: (value) =>
                      _changeScore(own: false, next: value),
                ),
                TabBar(
                  controller: _tabs,
                  indicatorColor: AppTheme.primaryBright,
                  labelColor: AppTheme.primaryBright,
                  unselectedLabelColor: AppTheme.textSecondary,
                  dividerColor: AppTheme.outline.withValues(alpha: .45),
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                  ),
                  tabs: [
                    // Petit écran ou texte agrandi : l'intitulé rétrécit au lieu
                    // d'être coupé au bord de l'onglet.
                    for (final label in const ['Effectif', 'Faits du match'])
                      Tab(
                        height: 42,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label),
                        ),
                      ),
                  ],
                ),
                if (widget.embedded)
                  // Imbriquer une zone de défilement dans celle de la page couperait
                  // la liste en deux et rendrait le bouton du bas inatteignable :
                  // l'onglet actif s'affiche donc entier, et c'est la page qui défile.
                  AnimatedBuilder(
                    animation: _tabs,
                    builder: (context, _) => Padding(
                      padding: _tabs.index == 0 ? _squadPadding : _goalsPadding,
                      child: _tabs.index == 0
                          ? _squadTab(lineup)
                          : _goalsTab(report),
                    ),
                  )
                else
                  Expanded(
                    child: TabBarView(
                      controller: _tabs,
                      children: [
                        // Les deux onglets gardent leur état : passer de l'un à
                        // l'autre ne perd aucune modification.
                        SingleChildScrollView(
                          padding: _squadPadding,
                          child: _squadTab(lineup),
                        ),
                        SingleChildScrollView(
                          padding: _goalsPadding,
                          child: _goalsTab(report),
                        ),
                      ],
                    ),
                  ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_submitError != null) ...[
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              'Validation refusée : $_submitError',
                              key: const ValueKey('match-report-submit-error'),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (_notPlayedYet) ...[
                          Text(
                            'Le match n’a pas encore eu lieu : démarre-le puis '
                            'termine-le dans le Live pour valider le compte rendu.',
                            key: const ValueKey('match-report-not-played-yet'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                        ],
                        FilledButton.icon(
                          onPressed: _editable && !_saving && !_notPlayedYet
                              ? _submit
                              : null,
                          icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: PfProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.verified_outlined),
                          // Une fois validé, le bouton enregistre une correction (journal
                          // et nouveau calcul des statistiques) : l'ancien libellé laissait
                          // croire que la validation n'avait pas été prise en compte.
                          label: Text(
                            report.isCorrection
                                ? 'Corriger le compte rendu'
                                : 'Valider le compte rendu',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  // ------------------------------------------------------ nouveau design

  Widget _nuit(
    BuildContext context,
    MatchSportReport report,
    MatchComposition lineup,
  ) {
    final libre = _editable && !_occupe;
    return BasNuit(
      bas: ValiderNuit(
        correction: report.isCorrection,
        occupe: _occupe,
        refus: _submitError,
        pasJoue: _notPlayedYet,
        onTap: _editable && !_notPlayedYet ? _submit : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!_editable)
            const NuitAvis(
              texte: 'Trop tard pour corriger\u00A0: ce compte rendu ne peut '
                  'plus être modifié.',
              icone: NuitIcones.cadenas,
              or: false,
            ),
          TraceNuit(
            PieceNuit.bloc,
            child: EnTeteRenduNuit(
              titre: widget.embedded,
              conseil: widget.embedded && _editable && !report.isCorrection,
              adversaire: report.opponentName,
              chezNous: report.finalization.isHome,
              scoreNous: _scoreOwn,
              scoreEux: _scoreAdverse,
              change: libre
                  ? ({required nous, required score}) =>
                      _changeScore(own: nous, next: score)
                  : null,
              onglet: _tabs.index,
              surOnglet: (i) => setState(() => _tabs.index = i),
              sansButeur: _editable
                  ? _goals.where((goal) => goal.hasUnknownScorer).length
                  : 0,
            ),
          ),
          GlisseOnglet(
            onglet: _tabs.index,
            child: _tabs.index == 0
                ? _effectifNuit(context, lineup)
                : _goalsTab(report),
          ),
        ],
      ),
    );
  }

  Widget _effectifNuit(BuildContext context, MatchComposition lineup) {
    final libre = _editable && !_occupe;
    final formation = formationForCode(lineup.formationCode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TraceNuit(
          PieceNuit.bloc,
          child: ReglagesRenduNuit(
            code: formation.code,
            modifiable: _editable,
            surDispositif: libre
                ? () async {
                    final code = await choisisSystemeNuit(
                      context,
                      titre: 'Dispositif',
                      code: formation.code,
                    );
                    if (code == null || code == formation.code || !mounted) {
                      return;
                    }
                    _choix.bouge(() => _changeFormation(code));
                  }
                : null,
            surAjout: libre ? _addPlayer : null,
            surRetrait: libre && _squad.isNotEmpty
                ? () async {
                    final entry = await showMatchLiveRemovePlayerPicker(
                      context,
                      candidates: _squad,
                      message: 'Ce joueur ne fera plus partie du compte rendu. '
                          'Un but ou une passe qui lui était attribué redevient '
                          '«\u00A0non attribué\u00A0»\u00A0: le but reste '
                          'compté au score.',
                    );
                    if (entry == null || !mounted) return;
                    _choix.bouge(() => _removeFromSquad(entry));
                  }
                : null,
          ),
        ),
        MatchCompositionKitScope(
          matchId: widget.matchId,
          child: TraceNuit(
            PieceNuit.jeu,
            child: JeuNuit(
              choix: _choix,
              equipe: EquipeNuit(
                places: formation.slots,
                onze: formationEntriesBySlot(
                  formation.slots,
                  lineup.entriesFor(MatchCompositionZone.field),
                ),
                banc: lineup.entriesFor(MatchCompositionZone.bench),
                live: const ReperesLive(),
                surPlace: libre ? _dropOnSlot : null,
                surBanc: libre ? _moveToBench : null,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Rien si on ferme la question. « Compléter » va au but sans buteur. Avec
  /// [question], « Valider » répond sans la fermer.
  Future<bool?> _confirmeNuit(
    MatchSportReport report,
    MatchComposition lineup,
    int sansButeur,
    QuestionNuit? question,
  ) async {
    final reponse = Completer<bool?>();
    void repond(bool? oui) {
      if (!reponse.isCompleted) reponse.complete(oui);
    }

    unawaited(
      showDialog<bool>(
        context: context,
        builder: (context) => ConfirmeRenduNuit(
          correction: report.isCorrection,
          adversaire: _opponentName,
          chezNous: report.finalization.isHome,
          scoreNous: _scoreOwn,
          scoreEux: _scoreAdverse,
          titulaires: lineup.entriesFor(MatchCompositionZone.field).length,
          remplacants: lineup.entriesFor(MatchCompositionZone.bench).length,
          sansButeur: sansButeur,
          question: question,
          surOui: () => repond(true),
        ),
      ).then(repond),
    );
    final oui = await reponse.future;
    if (oui == false && sansButeur > 0 && mounted) {
      setState(() => _tabs.index = 1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final but = _aCompleter.currentContext;
        if (but == null) return;
        Scrollable.ensureVisible(
          but,
          alignment: .5,
          duration: NuitMouvement.dureeDe(but),
          curve: NuitMouvement.doux,
        );
      });
    }
    return oui;
  }

  static const _squadPadding = EdgeInsets.fromLTRB(16, 14, 16, 20);
  static const _goalsPadding = EdgeInsets.fromLTRB(16, 12, 16, 20);

  Widget _squadTab(MatchComposition lineup) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_editable)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton.icon(
              onPressed: _saving ? null : _addPlayer,
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Ajouter un joueur'),
            ),
          ),
        MatchSquadEditor(
          lineup: lineup,
          editable: _editable && !_saving,
          onDroppedOnSlot: _dropOnSlot,
          onMoveToBench: _moveToBench,
          onRemoveFromSquad: _removeFromSquad,
          onFormationChanged: _changeFormation,
          formationBusy: _saving,
        ),
      ],
    );
  }

  Widget _goalsTab(MatchSportReport report) {
    return MatchGoalActionsEditor(
      goalActions: _goals,
      squad: _squad,
      opponentName: report.opponentName,
      editable: _editable && !_occupe,
      onChanged: _updateGoal,
      onReorder: _reorderGoals,
      incompleteKey: _aCompleter,
    );
  }
}

class _ReadOnlyNotice extends StatelessWidget {
  const _ReadOnlyNotice();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outlined, color: colors.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'La fenêtre de correction est fermée : ce compte rendu ne peut '
              'plus être modifié.',
              style: TextStyle(color: colors.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportScoreHeader extends StatelessWidget {
  const _ReportScoreHeader({
    required this.opponentName,
    required this.ownIsHome,
    required this.scoreOwn,
    required this.scoreAdverse,
    required this.enabled,
    required this.onOwnChanged,
    required this.onAdverseChanged,
  });

  final String opponentName;

  /// Ordre du bandeau du match : l'équipe qui reçoit est écrite en premier.
  final bool ownIsHome;
  final int scoreOwn;
  final int scoreAdverse;
  final bool enabled;
  final ValueChanged<int> onOwnChanged;
  final ValueChanged<int> onAdverseChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          children: [
            for (final (index, own) in [ownIsHome, !ownIsHome].indexed) ...[
              if (index > 0) const SizedBox(height: 6),
              _ScoreLine(
                name: own ? ClubIdentity.name : opponentName,
                score: own ? scoreOwn : scoreAdverse,
                enabled: enabled,
                onChanged: own ? onOwnChanged : onAdverseChanged,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScoreLine extends StatelessWidget {
  const _ScoreLine({
    required this.name,
    required this.score,
    required this.enabled,
    required this.onChanged,
  });

  final String name;
  final int score;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w400),
          ),
        ),
        // Nommés comme dans le direct : sans infobulle, le lecteur d'écran
        // annonçait quatre boutons vides.
        IconButton.filledTonal(
          tooltip: 'Retirer un but à $name',
          onPressed: enabled && score > 0 ? () => onChanged(score - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 40,
          child: Text(
            '$score',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w400),
          ),
        ),
        IconButton.filledTonal(
          tooltip: 'Ajouter un but à $name',
          onPressed: enabled && score < 30 ? () => onChanged(score + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

class _AddPlayerChoice {
  const _AddPlayerChoice({
    this.participantId,
    this.seasonPlayerId,
    this.guestPlayerId,
  });

  /// Joueur déjà rattaché au match, simplement retiré du compte rendu.
  final String? participantId;
  final String? seasonPlayerId;
  final String? guestPlayerId;
}

class _AddPlayerSheet extends StatelessWidget {
  const _AddPlayerSheet({
    required this.removed,
    required this.roster,
    required this.guests,
  });

  final List<MatchCompositionEntry> removed;
  final List<MatchReportAddablePlayer> roster;
  final List<MatchReportAddablePlayer> guests;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      Widget joueur(String nom, _AddPlayerChoice choix) => NuitBouton.noir(
            nom,
            onTap: () => Navigator.of(context).pop(choix),
          );
      final groupes = [
        (
          'Retirés du compte rendu',
          [
            for (final e in removed)
              joueur(
                e.displayName,
                _AddPlayerChoice(participantId: e.participantId),
              ),
          ],
        ),
        (
          'Effectif de la saison',
          [
            for (final p in roster)
              joueur(
                p.displayName,
                _AddPlayerChoice(seasonPlayerId: p.seasonPlayerId),
              ),
          ],
        ),
        (
          'Invités',
          [
            for (final p in guests)
              joueur(
                p.displayName,
                _AddPlayerChoice(guestPlayerId: p.guestPlayerId),
              ),
          ],
        ),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (titre, joueurs) in groupes)
            if (joueurs.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(titre, style: NuitTexte.petit.enGris),
              ),
              NuitGrille(joueurs, dehors: const EdgeInsets.only(bottom: 14)),
            ],
          if (removed.isEmpty && roster.isEmpty && guests.isEmpty)
            Text(
              'Tout le monde fait déjà partie du compte rendu.',
              style: NuitTexte.texte.enGris,
            ),
        ],
      );
    }
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Text(
            'Ajouter un joueur',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (removed.isNotEmpty) ...[
            const _SheetSection('Retirés du compte rendu'),
            for (final entry in removed)
              ListTile(
                leading: Icon(
                  entry.isGoalkeeper
                      ? Icons.sports_handball_outlined
                      : Icons.person_outlined,
                ),
                title: Text(entry.displayName),
                onTap: () => Navigator.of(context).pop(
                  _AddPlayerChoice(participantId: entry.participantId),
                ),
              ),
          ],
          if (roster.isNotEmpty) ...[
            const _SheetSection('Effectif de la saison'),
            for (final player in roster)
              ListTile(
                leading: Icon(
                  player.isGoalkeeper
                      ? Icons.sports_handball_outlined
                      : Icons.person_outlined,
                ),
                title: Text(player.displayName),
                onTap: () => Navigator.of(context).pop(
                  _AddPlayerChoice(seasonPlayerId: player.seasonPlayerId),
                ),
              ),
          ],
          if (guests.isNotEmpty) ...[
            const _SheetSection('Invités'),
            for (final player in guests)
              ListTile(
                leading: const Icon(Icons.person_outlined),
                title: Text(player.displayName),
                onTap: () => Navigator.of(context).pop(
                  _AddPlayerChoice(guestPlayerId: player.guestPlayerId),
                ),
              ),
          ],
          if (removed.isEmpty && roster.isEmpty && guests.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Tout le monde fait déjà partie du compte rendu.',
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

class _SheetSection extends StatelessWidget {
  const _SheetSection(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 4),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w400,
              letterSpacing: .6,
            ),
      ),
    );
  }
}
