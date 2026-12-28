part of 'admin_squad_plan_page.dart';

/// Variante compacte de la gestion d'effectif : trois colonnes fixes, avec la
/// photo du joueur immédiatement à gauche de son prénom. Les interactions
/// restent identiques à l'ancien affichage (tap puis catégorie, glisser-déposer,
/// retrait d'un invité et relance individuelle).
class _EffectifAvatarColumn extends StatelessWidget {
  const _EffectifAvatarColumn({
    required this.title,
    required this.color,
    required this.players,
    required this.locked,
    this.acceptsDrops = false,
    this.acceptsPlayer,
    this.draggable = false,
    this.onAccept,
    this.onRemoveGuest,
    this.onRelance,
    this.countCoachApart = true,
  });

  final String title;
  final Color color;
  final List<ConvocationPlayer> players;
  final bool locked;
  final bool acceptsDrops;
  final bool Function(ConvocationPlayer)? acceptsPlayer;
  final bool draggable;
  final ValueChanged<ConvocationPlayer>? onAccept;
  final ValueChanged<ConvocationPlayer>? onRemoveGuest;

  final ValueChanged<ConvocationPlayer>? onRelance;

  /// « 12 + coach » n'a de sens que là où les places comptent (convoqués).
  /// Ailleurs, l'entraîneur est compté comme un membre ordinaire, comme dans
  /// la vue joueur : « Sans réponse (18) » et non « 17 + coach ».
  final bool countCoachApart;

  bool _canAccept(ConvocationPlayer player) =>
      acceptsDrops &&
      !locked &&
      !player.isGuest &&
      (acceptsPlayer?.call(player) ?? true);

  @override
  Widget build(BuildContext context) {
    final owner = context.findAncestorStateOfType<_AdminSquadPlanPageState>();
    final matchId = owner?._selectedMatchId;

    return ValueListenableBuilder<ConvocationPlayer?>(
      valueListenable: _EffectifTapSelection.selectedPlayer,
      builder: (context, _, __) {
        final selectedPlayer = owner == null
            ? null
            : _EffectifTapSelection.selectedFor(owner: owner, matchId: matchId);
        final canTapTarget =
            selectedPlayer != null && _canAccept(selectedPlayer);

        return DragTarget<ConvocationPlayer>(
          onWillAcceptWithDetails: (details) => _canAccept(details.data),
          onAcceptWithDetails: (details) {
            onAccept?.call(details.data);
            _EffectifTapSelection.clear();
          },
          builder: (context, candidates, rejected) {
            // Le groupe où le joueur est déjà n'est pas une destination.
            final ailleurs = !players.any(
              (p) => p.participantId == selectedPlayer?.participantId,
            );
            return _touchable(
              actif: canTapTarget && ailleurs,
              owner: owner,
              matchId: matchId,
              child: _groupeNuit(
                context,
                ici: candidates.isNotEmpty || (canTapTarget && ailleurs),
              ),
            );
          },
        );
      },
    );
  }

  /// Un joueur est sélectionné : toute la section le reçoit d'un toucher.
  Widget _touchable({
    required bool actif,
    required _AdminSquadPlanPageState? owner,
    required String? matchId,
    required Widget child,
  }) {
    if (!actif) return child;
    return PfTapTarget(
      isZone: true,
      semanticLabel: 'Placer le joueur sélectionné : $title',
      onTap: () {
        if (owner == null) return;
        final selected = _EffectifTapSelection.selectedFor(
          owner: owner,
          matchId: matchId,
        );
        if (selected == null || !_canAccept(selected)) return;
        onAccept?.call(selected);
        _EffectifTapSelection.clear();
      },
      child: child,
    );
  }
}

Widget _deplacable(
  BuildContext context,
  ConvocationPlayer player, {
  required Widget tile,
  required Widget child,
}) {
  final autoScroll = DragAutoScroller(context);
  return LongPressDraggable<ConvocationPlayer>(
    data: player,
    feedback: Material(
      type: MaterialType.transparency,
      child: SizedBox(width: 122, child: tile),
    ),
    childWhenDragging: Opacity(opacity: .30, child: tile),
    onDragUpdate: (details) => autoScroll.update(details.globalPosition),
    onDragEnd: (_) => autoScroll.stop(),
    onDraggableCanceled: (_, __) => autoScroll.stop(),
    child: child,
  );
}
