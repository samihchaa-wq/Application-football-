import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_board_repository.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability_board.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/effectif_avatar_grid.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/effectif_groupe_nuit.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MatchAvailabilityBoardCard extends ConsumerWidget {
  const MatchAvailabilityBoardCard({
    super.key,
    required this.matchId,
    this.bottomSpacing = 0,
    this.compact = false,
    this.showAfterComposition = false,
  });

  final String matchId;
  final double bottomSpacing;
  final bool compact;

  /// Garde la liste une fois la composition publiée, pendant le match et
  /// après : l'onglet « Effectif » d'un joueur était vide dès le coup d'envoi.
  final bool showAfterComposition;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(sportsManagementEnabledProvider)) {
      return const SizedBox.shrink();
    }

    final boardAsync = ref.watch(matchAvailabilityBoardProvider(matchId));
    final isInternal =
        ref.watch(matchInfoProvider(matchId)).valueOrNull?.isInternal ?? false;
    return boardAsync.when(
      loading: () => const SizedBox(height: 96, child: PfLoader.inline()),
      error: (_, __) => Padding(
        padding: EdgeInsets.only(bottom: bottomSpacing),
        child: PfInlineErrorRetry(
          message: 'Effectif momentanément indisponible.',
          onRetry: () =>
              ref.invalidate(matchAvailabilityBoardProvider(matchId)),
        ),
      ),
      data: (board) {
        final now = ServerClock.now();
        final visible =
            board != null && (showAfterComposition || board.isVisibleAt(now));
        if (!visible) return const SizedBox.shrink();
        return Padding(
          padding: EdgeInsets.only(bottom: bottomSpacing),
          child: MatchCompositionKitScope(
            matchId: isInternal ? null : matchId,
            child: MatchAvailabilityBoardContent(
              board: board,
              isInternal: isInternal,
              headerMargin: compact ? EdgeInsets.zero : null,
            ),
          ),
        );
      },
    );
  }
}

class MatchAvailabilityBoardContent extends StatelessWidget {
  const MatchAvailabilityBoardContent({
    super.key,
    required this.board,
    this.isInternal = false,
    this.headerMargin,
  });

  final MatchAvailabilityBoard board;

  /// Marge de l'encadré d'en-tête (celle d'une carte par défaut).
  final EdgeInsetsGeometry? headerMargin;

  /// Match entre nous : pas de liste d'attente ni de limite, comme sur la
  /// page des admins.
  final bool isInternal;

  @override
  Widget build(BuildContext context) {
    final convoked = board.convoked;
    final absent = board.playersWith(MatchAvailabilityBoardStatus.absent);
    final noResponse = board.playersWith(
      MatchAvailabilityBoardStatus.noResponse,
    );
    // Le coach est dans l'effectif mais ne prend la place d'aucun joueur :
    // il ne doit pas déclencher l'alerte de dépassement.
    final coaches = convoked.where((player) => player.isCoach).length;
    final overLimit =
        !isInternal && convoked.length - coaches > board.squadSizeLimit;
    if (NouveauDesign.actif) {
      return _nuit(
        convoques: convoked,
        absents: absent,
        sansReponse: noResponse,
        coachs: coaches,
        trop: overLimit,
      );
    }
    // Même disposition que la page des admins : un encadré d'en-tête, puis
    // les colonnes en pleine largeur, pour que les prénoms aient la même
    // place.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: headerMargin,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Effectif',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w400),
                      ),
                    ),
                    if (overLimit)
                      const Tooltip(
                        message: 'La limite indicative est dépassée',
                        child: Icon(
                          Icons.warning_amber_outlined,
                          color: Colors.orange,
                        ),
                      ),
                  ],
                ),
                if (!isInternal) ...[
                  const SizedBox(height: 5),
                  Text(
                    'Limite indicative : ${board.squadSizeLimit}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        // Mêmes colonnes, mêmes titres, même ordre et même façon de compter
        // que sur la page des admins, en lecture seule.
        EffectifColumnsLayout(
          columns: [
            _BoardGroup(
              title: 'Convoqués',
              countLabel: effectifCountText(
                total: convoked.length,
                coaches: coaches,
              ),
              players: convoked,
              color: AppTheme.availabilityIn,
            ),
            // Les groupes vides n'apparaissent plus (« Liste d'attente (0) —
            // Aucun joueur. » prenait de la place sans rien dire) ; Convoqués
            // reste toujours affiché.
            if (!isInternal && board.waitlisted.isNotEmpty)
              _BoardGroup(
                title: 'Liste d’attente',
                players: board.waitlisted,
                color: AppTheme.availabilityWaiting,
              ),
            if (absent.isNotEmpty)
              _BoardGroup(
                title: 'Absents',
                players: absent,
                color: AppTheme.availabilityOut,
              ),
            if (noResponse.isNotEmpty)
              _BoardGroup(
                title: 'Sans réponse',
                players: noResponse,
                color: AppTheme.availabilityUnknown,
              ),
          ],
        ),
      ],
    );
  }
}

extension on MatchAvailabilityBoardContent {
  Widget _nuit({
    required List<MatchAvailabilityBoardPlayer> convoques,
    required List<MatchAvailabilityBoardPlayer> absents,
    required List<MatchAvailabilityBoardPlayer> sansReponse,
    required int coachs,
    required bool trop,
  }) {
    // Les groupes vides ne s'affichent pas, sauf les convoqués.
    final groupes = [
      ('Convoqués', NuitTeinte.vert, convoques, convoques.length - coachs),
      if (!isInternal && board.waitlisted.isNotEmpty)
        (
          'Liste d’attente',
          NuitTeinte.or,
          board.waitlisted,
          board.waitlisted.length
        ),
      if (absents.isNotEmpty)
        ('Absents', NuitTeinte.bordeaux, absents, absents.length),
      if (sansReponse.isNotEmpty)
        ('Sans réponse', NuitTeinte.ardoise, sansReponse, sansReponse.length),
    ];
    return VolsNuit(
      groupes: {
        for (final (titre, _, joueurs, _) in groupes)
          for (final j in joueurs) j.participantId: titre,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MorceauNuit(
            PieceNuit.panneau,
            child: NuitBulle(
              interieur:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 12,
                    children: [
                      Text('Effectif', style: NuitTexte.texte.enDemi),
                      if (!isInternal)
                        Text(
                          'Limite indicative : ${board.squadSizeLimit}',
                          style: NuitTexte.texte.enGris,
                        ),
                    ],
                  ),
                  if (trop)
                    const AvertiNuit(
                      'La limite indicative est dépassée',
                      marge: EdgeInsets.only(top: 8),
                    ),
                ],
              ),
            ),
          ),
          for (final (i, (titre, teinte, joueurs, nombre)) in groupes.indexed)
            MorceauNuit(
              PieceNuit.panneau,
              key: ValueKey(titre),
              rang: i + 1,
              child: GroupeNuit(
                titre: titre,
                nombre: nombre,
                teinte: teinte,
                joueurs: [
                  for (final j in joueurs)
                    JoueurNuit(
                      key: ValueKey('board-player-${j.participantId}'),
                      id: j.participantId,
                      nom: j.firstNameOnly,
                      nomDeFamille: j.lastName,
                      photoUrl: j.photoUrl,
                      gardien: j.isGoalkeeper,
                      coach: j.isCoach,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BoardGroup extends StatelessWidget {
  const _BoardGroup({
    required this.title,
    required this.players,
    required this.color,
    this.countLabel,
  });

  final String title;
  final List<MatchAvailabilityBoardPlayer> players;
  final Color color;

  /// Par défaut, le simple nombre de joueurs.
  final String? countLabel;

  /// Couleur de chaque prénom selon sa réponse, comme chez les admins.
  Color _playerColor(MatchAvailabilityBoardPlayer player) =>
      switch (player.status) {
        MatchAvailabilityBoardStatus.present => AppTheme.availabilityIn,
        MatchAvailabilityBoardStatus.absent => AppTheme.availabilityOut,
        MatchAvailabilityBoardStatus.noResponse => AppTheme.availabilityUnknown,
        MatchAvailabilityBoardStatus.ignored => color,
      };

  @override
  Widget build(BuildContext context) {
    return EffectifSectionFrame(
      title: title,
      countLabel: countLabel ?? '${players.length}',
      color: color,
      child: players.isEmpty
          ? const EffectifEmptyLabel()
          : EffectifAvatarGrid(
              children: [
                for (final player in players)
                  Semantics(
                    label: player.firstNameOnly,
                    excludeSemantics: true,
                    child: EffectifPlayerTile(
                      key: ValueKey('board-player-${player.participantId}'),
                      photoUrl: player.photoUrl,
                      name: player.firstNameOnly,
                      lastName: player.lastName,
                      isGoalkeeper: player.isGoalkeeper,
                      isCoach: player.isCoach,
                      color: _playerColor(player),
                    ),
                  ),
              ],
            ),
    );
  }
}
