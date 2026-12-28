import 'dart:math' as math;

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/prono_nuit.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/predictions/data/predictions_repository.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';

final inlineMatchPredictionProvider = FutureProvider.autoDispose
    .family<MatchPredictionItem?, String>((ref, matchId) {
  return ref.watch(predictionsRepositoryProvider).fetchMatchPrediction(matchId);
});

class InlineMatchPredictionCard extends ConsumerStatefulWidget {
  const InlineMatchPredictionCard({super.key, required this.matchId});

  final String matchId;

  @override
  ConsumerState<InlineMatchPredictionCard> createState() =>
      _InlineMatchPredictionCardState();
}

class _InlineMatchPredictionCardState
    extends ConsumerState<InlineMatchPredictionCard> {
  int _scoreOwn = 0;
  int _scoreOpponent = 0;
  bool _saving = false;

  /// Score choisi ici, pas encore enregistré.
  bool _edited = false;

  /// Un bouton a été touché : le résultat choisi s'allume.
  bool _touched = false;

  @override
  Widget build(BuildContext context) {
    // Pronostics désactivés par l'administrateur du club : rien n'est affiché.
    if (!ref.watch(clubModuleEnabledProvider(ClubModule.predictions))) {
      return const SizedBox.shrink();
    }
    final prediction = ref.watch(inlineMatchPredictionProvider(widget.matchId));
    final details = ref.watch(matchDetailsProvider(widget.matchId));

    return _nuit(prediction, details);
  }

  /// La même saisie : le prono d'abord, les
  /// dernières rencontres dessous.
  Widget _nuit(
    AsyncValue<MatchPredictionItem?> prediction,
    AsyncValue<MatchDetailsData> details,
  ) =>
      prediction.when(
        loading: () => const NuitSeule.attend(),
        error: (error, _) => NuitSeule(
          icone: NuitIcones.sansReseau,
          titre: 'Chargement impossible',
          texte: humanizeError(error),
          bouton: NuitBouton.noir(
            'Réessayer',
            onTap: () =>
                ref.invalidate(inlineMatchPredictionProvider(widget.matchId)),
          ),
        ),
        data: (item) {
          if (item == null) {
            return const NuitSeule(
              icone: NuitIcones.prono,
              titre: 'Match introuvable',
              texte: 'Il a peut-être été supprimé.',
            );
          }
          if (!_edited) {
            _scoreOwn = item.scoreOwn;
            _scoreOpponent = item.scoreOpponent;
          }
          final now = ServerClock.now();
          final notOpenYet = now.isBefore(item.opensAt);
          final closed = !notOpenYet && !item.canEditAt(now);
          final ouvre = item.opensAt.toClub();
          return UnsavedChangesGuard(
            hasChanges: () => _edited && item.canEditAt(ServerClock.now()),
            saving: _saving,
            confirm: (context) => nuitQuestion(
              context,
              titre: 'Quitter sans enregistrer\u00A0?',
              texte: 'Ton prono '
                  '${PronoNuit.score(item, _scoreOwn, _scoreOpponent)} '
                  'n’est pas enregistré.',
              non: 'Continuer la saisie',
              oui: 'Quitter',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PronoNuit(
                  item: item,
                  nous: _scoreOwn,
                  eux: _scoreOpponent,
                  etat: _stateLabel(
                    item: item,
                    edited: _edited,
                    notOpenYet: notOpenYet,
                    closed: closed,
                  ),
                  touche: _touched,
                  change: _edited,
                  modifiable: !notOpenYet && !closed && !_saving,
                  enregistre: _saving,
                  raison: notOpenYet
                      ? 'Le prono ouvre ${nuitJourSemaine(ouvre)} à '
                          '${nuitHeure(ouvre)}.'
                      : closed
                          ? _closedMessage(item.status)
                          : null,
                  surScore: ({nous, eux}) =>
                      _choose(item, own: nous, opponent: eux),
                  surEnregistre: () => _save(item),
                ),
                details.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const RencontresNuit(null),
                  data: (d) => RencontresNuit(d.headToHead),
                ),
              ],
            ),
          );
        },
      );

  void _choose(MatchPredictionItem item, {int? own, int? opponent}) {
    setState(() {
      _touched = true;
      _scoreOwn = math.max(0, own ?? _scoreOwn);
      _scoreOpponent = math.max(0, opponent ?? _scoreOpponent);
      _edited =
          _scoreOwn != item.scoreOwn || _scoreOpponent != item.scoreOpponent;
    });
  }

  Future<void> _save(MatchPredictionItem item) async {
    setState(() => _saving = true);
    try {
      await ref.read(predictionsRepositoryProvider).savePrediction(
            matchId: item.matchId,
            scoreOwn: _scoreOwn,
            scoreOpponent: _scoreOpponent,
          );
      ref
        ..invalidate(inlineMatchPredictionProvider(widget.matchId))
        ..invalidate(matchDetailsProvider(widget.matchId))
        // Le rappel de pronostic devient lu.
        ..invalidate(unreadNotificationCountProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Pronostic enregistré.')));
      }
      // La carte garde le score choisi jusqu'à la relecture : l'ancien
      // réapparaissait un instant.
      await ref
          .read(inlineMatchPredictionProvider(widget.matchId).future)
          .then<void>((_) {}, onError: (_) {});
      _edited = false;
    } on PredictionWriteOutcomeUnknown {
      // L'écriture a peut-être abouti : annoncer un échec pousserait à
      // ressaisir un pronostic déjà enregistré.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Connexion interrompue : ton pronostic a peut-être été '
              'enregistré. Actualise la page avant de réessayer.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(humanizeError(error))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

/// Raison affichée quand le pronostic est fermé parce que le match n'aura
/// plus lieu ou est fini : « le Live est ouvert » serait faux.
String? _closedReason(String status) => switch (status) {
      'termine' || 'archive' => 'Le match est terminé.',
      'annule' => 'Le match est annulé.',
      _ => null,
    };

String _closedMessage(String status) =>
    _closedReason(status) ??
    (ClubRules.liveEnabled
        ? 'Le Live est désormais ouvert.'
        : 'Les pronostics ne sont plus modifiables.');

/// Où en est ce prono, en deux ou trois mots.
String _stateLabel({
  required MatchPredictionItem item,
  required bool edited,
  required bool notOpenYet,
  required bool closed,
}) =>
    notOpenYet
        ? 'Pas encore ouvert'
        : closed
            ? 'Fermé'
            : item.isFilled && !edited
                ? 'Enregistré'
                : edited
                    ? 'À enregistrer'
                    : 'À saisir';
