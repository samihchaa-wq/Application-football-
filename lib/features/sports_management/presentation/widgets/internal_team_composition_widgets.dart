part of 'internal_team_composition_view.dart';

/// Le joueur d'une équipe interne, tel que le terrain l'attend.
MatchCompositionEntry _joueurClassique(InternalCompositionEntry entry) {
  return MatchCompositionEntry(
    participantId: entry.participantId,
    seasonPlayerId: entry.seasonPlayerId ?? '',
    guestPlayerId: entry.guestPlayerId,
    displayName: entry.displayName,
    lastInitial: entry.lastInitial,
    isGuest: entry.isGuest,
    isGoalkeeper: entry.wearsGoalkeeperKit,
    zone: MatchCompositionZone.fromWire(entry.zone),
    x: entry.x,
    y: entry.y,
    slotLabel: entry.slotLabel,
    photoUrl: entry.photoUrl,
    sortOrder: entry.sortOrder,
    availabilityStatus: 'available',
    convocationStatus: 'convoked',
    selectionStatus: switch (entry.zone) {
      'field' => 'starter',
      'bench' => 'substitute',
      _ => 'undecided',
    },
  );
}
