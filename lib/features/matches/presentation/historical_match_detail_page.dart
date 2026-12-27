import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/match_detail_header_card.dart';
import 'package:petit_filet/core/widgets/match_sheet_top_row.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/history_entry_repository.dart';
import 'package:petit_filet/features/matches/data/historical_match_detail_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/completed_match_composition_card.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/theme/pf_button_styles.dart';

/// Fiche en lecture seule d'un match de l'historique importé : même gabarit
/// modulaire qu'un match courant terminé. Une section n'apparaît que lorsque
/// la source historique contient réellement les données nécessaires.
class HistoricalMatchDetailPage extends ConsumerWidget {
  const HistoricalMatchDetailPage({
    required this.matchId,
    this.initialMatch,
    super.key,
  });

  final String matchId;
  final HistoricalMatchResult? initialMatch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(historicalMatchDetailProvider(matchId));
    final loadedDetail = detailAsync.valueOrNull;
    if (NouveauDesign.actif) return _nuit(ref, detailAsync);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(historicalMatchDetailProvider(matchId));
            await ref.read(historicalMatchDetailProvider(matchId).future);
          },
          child: MatchSheetListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              MatchSheetTopRow(
                bottomSpacing: 0,
                header: _HistoricalMatchHeaderSection(
                  matchId: matchId,
                  initialMatch: initialMatch,
                  detail: loadedDetail,
                ),
              ),
              detailAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Center(child: PfProgressIndicator()),
                ),
                error: (error, _) => Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(humanizeError(error)),
                    ),
                  ),
                ),
                data: (detail) {
                  if (detail == null || detail.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return _HistoricalMatchDetailBody(
                    matchId: matchId,
                    detail: detail,
                  );
                },
              ),
              // Pas de « Supprimer » sur une archive introuvable : il n'y a
              // rien à supprimer, et le bouton contredisait le message.
              if (ref.watch(isAdminViewProvider) &&
                  _archiveExists(ref, matchId, initialMatch))
                _DeleteHistoricalMatchButton(matchId: matchId),
            ],
          ),
        ),
      ),
    );
  }

  /// La même fiche dans le cadre du nouveau design. La fenêtre du match et le
  /// terrain sont ceux de toutes les fiches : ils suivent d'eux-mêmes.
  Widget _nuit(
    WidgetRef ref,
    AsyncValue<HistoricalMatchDetail?> detail,
  ) {
    const cote = EdgeInsets.symmetric(horizontal: NuitMesures.espace);
    return NuitPage(
      titre: 'Match',
      surTire: () async {
        ref.invalidate(historicalMatchDetailProvider(matchId));
        await ref.read(historicalMatchDetailProvider(matchId).future);
      },
      enfants: [
        Padding(
          padding: cote,
          child: _HistoricalMatchHeaderSection(
            matchId: matchId,
            initialMatch: initialMatch,
            detail: detail.valueOrNull,
          ),
        ),
        detail.when(
          loading: () => const NuitSeule.attend(),
          error: (error, _) => NuitSeule(
            icone: NuitIcones.sansReseau,
            titre: 'Chargement impossible',
            texte: humanizeError(error),
            bouton: NuitBouton.noir(
              'Réessayer',
              onTap: () =>
                  ref.invalidate(historicalMatchDetailProvider(matchId)),
            ),
          ),
          data: (d) => d == null || d.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: cote,
                  child: _HistoricalMatchDetailBody(
                    matchId: matchId,
                    detail: d,
                  ),
                ),
        ),
        if (ref.watch(isAdminViewProvider) &&
            _archiveExists(ref, matchId, initialMatch))
          _DeleteHistoricalMatchButton(matchId: matchId),
      ],
    );
  }
}

/// Le match figure dans les archives. Ouvert depuis une liste, il est connu
/// d'avance ; sinon (lien direct) on attend la liste des archives.
bool _archiveExists(
  WidgetRef ref,
  String matchId,
  HistoricalMatchResult? initialMatch,
) {
  if (initialMatch != null) return true;
  final all = ref.watch(allHistoricalMatchesProvider).valueOrNull;
  return all?.any((m) => m.id == matchId) ?? false;
}

class _HistoricalMatchHeaderSection extends ConsumerWidget {
  const _HistoricalMatchHeaderSection({
    required this.matchId,
    required this.initialMatch,
    required this.detail,
  });

  final String matchId;
  final HistoricalMatchResult? initialMatch;
  final HistoricalMatchDetail? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final match = initialMatch;
    if (match != null) return _historicalHeader(match);

    final allAsync = ref.watch(allHistoricalMatchesProvider);
    return allAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.only(top: 40),
        child: Center(child: PfProgressIndicator()),
      ),
      error: (error, _) => NouveauDesign.actif
          ? NuitAvis(texte: humanizeError(error))
          : Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(humanizeError(error)),
              ),
            ),
      data: (all) {
        final found = all.where((m) => m.id == matchId).firstOrNull;
        if (found == null && NouveauDesign.actif) {
          return const NuitSeule(
            icone: NuitIcones.calendarMonth,
            titre: 'Match introuvable',
            texte: 'Il n’est plus dans les archives.',
          );
        }
        if (found == null) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Match introuvable dans les archives.'),
            ),
          );
        }
        return _historicalHeader(found);
      },
    );
  }

  Widget _historicalHeader(HistoricalMatchResult match) {
    return Column(
      children: [
        MatchDetailHeaderCard(
          homeName: match.isHome ? ClubIdentity.name : match.opponentName,
          awayName: match.isHome ? match.opponentName : ClubIdentity.name,
          ownIsHome: match.isHome,
          homeScore: match.isHome ? match.ownScore : match.opponentScore,
          awayScore: match.isHome ? match.opponentScore : match.ownScore,
          finished: true,
          kickoffAt: match.date,
          showTime: match.hasTime,
          matchType: match.matchType,
          unknownTypeAsFinished: true,
          typeLabel: match.calendarTypeLabel,
          address: match.address,
          compact: true,
        ),
        if (!match.hasKnownVenue)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: NouveauDesign.actif
                ? Text(
                    'Domicile ou extérieur\u00A0: non renseigné',
                    style: NuitTexte.petit.enGris,
                  )
                : const Text('Domicile / extérieur non renseigné'),
          ),
      ],
    );
  }
}

class _HistoricalMatchDetailBody extends StatelessWidget {
  const _HistoricalMatchDetailBody({
    required this.matchId,
    required this.detail,
  });

  final String matchId;
  final HistoricalMatchDetail detail;

  @override
  Widget build(BuildContext context) {
    final composition = _compositionFromHistorical(matchId, detail);
    final fallbackPlayers = historicalFallbackPlayers(detail);

    // Certaines feuilles d'archives ne contiennent aucune composition mais
    // connaissent quand même l'effectif présent. Dans ce cas, on affiche la
    // liste simple « Joueurs (n) » au lieu de masquer toute la section.
    if (composition == null && fallbackPlayers.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: NouveauDesign.actif ? NuitMesures.espace : 16),
        CompletedCompositionCard(
          composition: composition,
          fallbackPlayers: fallbackPlayers,
        ),
      ],
    );
  }
}

/// Reconstruit une [MatchComposition] à partir de l'archive historique, afin
/// que le terrain partagé ([CompletedCompositionCard]) affiche une fiche
/// archivée exactement comme une fiche de match courant. `null` quand
/// l'archive ne connaît pas les positions des titulaires.
MatchComposition? _compositionFromHistorical(
  String matchId,
  HistoricalMatchDetail detail,
) {
  if (!detail.hasComposition) return null;

  int goalsFor(String name) => name.isEmpty
      ? 0
      : detail.scorers
          .where((scorer) => scorer.name == name)
          .fold<int>(0, (total, scorer) => total + scorer.goals);

  final entries = <MatchCompositionEntry>[
    for (var i = 0; i < detail.fieldPlayers.length; i += 1)
      _entryFromHistorical(
        detail.fieldPlayers[i],
        zone: MatchCompositionZone.field,
        sortOrder: i,
        goals: goalsFor(detail.fieldPlayers[i].name),
        isMotm: !detail.fieldPlayers[i].isVacant &&
            detail.motmNames.contains(detail.fieldPlayers[i].name),
      ),
    for (var i = 0; i < detail.benchPlayers.length; i += 1)
      _entryFromHistorical(
        detail.benchPlayers[i],
        zone: MatchCompositionZone.bench,
        sortOrder: i,
        goals: goalsFor(detail.benchPlayers[i].name),
        isMotm: detail.motmNames.contains(detail.benchPlayers[i].name),
      ),
  ];

  return MatchComposition(
    matchId: matchId,
    formationCode: detail.formation,
    status: 'published',
    version: 1,
    hasUnpublishedChanges: false,
    squadSizeExceptionApproved: false,
    entries: entries,
  );
}

MatchCompositionEntry _entryFromHistorical(
  HistoricalFieldPlayer player, {
  required MatchCompositionZone zone,
  required int sortOrder,
  required int goals,
  required bool isMotm,
}) {
  final isField = zone == MatchCompositionZone.field;
  return MatchCompositionEntry(
    participantId: 'historical-${zone.wireValue}-$sortOrder-${player.name}',
    seasonPlayerId: player.name,
    displayName: player.name,
    lastInitial: player.lastInitial,
    isGoalkeeper: player.isGoalkeeper && !player.isVacant,
    zone: zone,
    sortOrder: sortOrder,
    availabilityStatus: 'available',
    convocationStatus: player.isVacant ? 'not_applicable' : 'convoked',
    selectionStatus: isField ? 'starter' : 'substitute',
    x: isField ? player.xPct / 100 : null,
    y: isField ? player.yPct / 100 : null,
    photoUrl: player.photoUrl,
    goals: goals,
    isMotm: isMotm,
    isVacant: player.isVacant,
  );
}

/// Construit l'effectif de secours d'une archive sans composition exploitable.
@visibleForTesting
List<CompletedPlayerSummary> historicalFallbackPlayers(
  HistoricalMatchDetail detail,
) {
  final playersByName = <String, CompletedPlayerSummary>{};
  final motmKeys = {
    for (final name in detail.motmNames) name.trim().toLowerCase(),
  };

  void addPlayer(String rawName, int goals) {
    final name = rawName.trim();
    // Le club d'origine écartait ici son coach, reconnu à son prénom. Dans la
    // version multi-clubs, ce filtre aurait fait disparaître tout joueur de ce
    // prénom : les archives saisies par l'administrateur ne contiennent que
    // des joueurs.
    if (name.isEmpty) return;
    final key = name.toLowerCase();
    final existing = playersByName[key];
    if (existing == null || goals > existing.goals) {
      playersByName[key] = CompletedPlayerSummary(
        name: name,
        goals: goals,
        photoUrl: detail.photoUrlByLabel[name],
        lastInitial: detail.lastInitialByLabel[name],
        isMotm: motmKeys.contains(key),
      );
    }
  }

  for (final name in detail.presentNames) {
    addPlayer(name, 0);
  }
  for (final scorer in detail.scorers) {
    addPlayer(scorer.name, scorer.goals);
  }

  return playersByName.values.toList()
    ..sort((a, b) => compareNames(a.name, b.name));
}

/// Retire de l'historique un match saisi par erreur (administrateur).
class _DeleteHistoricalMatchButton extends ConsumerStatefulWidget {
  const _DeleteHistoricalMatchButton({required this.matchId});

  final String matchId;

  @override
  ConsumerState<_DeleteHistoricalMatchButton> createState() =>
      _DeleteHistoricalMatchButtonState();
}

class _DeleteHistoricalMatchButtonState
    extends ConsumerState<_DeleteHistoricalMatchButton> {
  bool _busy = false;

  Future<void> _delete() async {
    final confirmed = NouveauDesign.actif
        ? await nuitQuestion(
            context,
            titre: 'Supprimer ce match\u00A0?',
            texte: 'Il disparaît de l’historique et des statistiques. Tu '
                'pourras le saisir à nouveau.',
            oui: 'Supprimer le match',
          )
        : await showDialog<bool>(
            context: context,
            builder: (dialogContext) => PfDialogue(
              scrollable: true,
              title: const Text('Supprimer ce match\u00A0?'),
              content: const Text(
                'Il disparaît de l’historique et des statistiques. '
                'Tu pourras le saisir à nouveau.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  style: PfButtonStyles.danger,
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Supprimer'),
                ),
              ],
            ),
          );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await container
          .read(historyEntryRepositoryProvider)
          .deleteMatch(widget.matchId);
      refreshHistoricalArchives(container);
      messenger.showSnackBar(
        const SnackBar(content: Text('Match retiré de l’historique.')),
      );
      // Page déjà quittée à la main : ne pas fermer celle du dessous.
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        await navigator.maybePop();
      }
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(humanizeError(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return NuitBoutonPage(
        'Supprimer le match',
        key: const Key('historical-match-delete'),
        dehors: const EdgeInsets.fromLTRB(10, 16, 10, 10),
        onTap: _busy ? null : _delete,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Center(
        child: TextButton(
          key: const Key('historical-match-delete'),
          onPressed: _busy ? null : _delete,
          child: const Text('Supprimer ce match de l’historique'),
        ),
      ),
    );
  }
}
