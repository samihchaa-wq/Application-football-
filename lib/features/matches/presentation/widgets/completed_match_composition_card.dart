import 'package:petit_filet/features/matches/presentation/widgets/match_termine_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/formation_display.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:flutter/material.dart';

/// Un joueur et son nombre de buts, pour l'affichage « Joueurs (n) » de
/// repli quand aucune composition avec positions n'existe.
class CompletedPlayerSummary {
  const CompletedPlayerSummary({
    required this.name,
    required this.goals,
    this.photoUrl,
    this.lastInitial,
    this.isMotm = false,
  });

  final String name;
  final int goals;

  /// Homme du match : une couronne 👑 suit son prénom dans la liste.
  final bool isMotm;

  /// Photo du joueur, quand l'archive la connaît. Sans elle, la pastille
  /// retombe sur les initiales, comme sur le terrain d'une composition.
  final String? photoUrl;

  /// Initiale du nom de famille, pour distinguer deux joueurs au même prénom
  /// sur la pastille sans photo.
  final String? lastInitial;
}

const List<({Offset source, Offset target})> _legacyFlat442DisplayMap = [
  (source: Offset(.50, .95), target: Offset(.50, .86)),
  (source: Offset(.15, .75), target: Offset(.14, .68)),
  (source: Offset(.38, .80), target: Offset(.38, .70)),
  (source: Offset(.62, .80), target: Offset(.62, .70)),
  (source: Offset(.85, .75), target: Offset(.86, .68)),
  (source: Offset(.15, .50), target: Offset(.14, .42)),
  (source: Offset(.38, .55), target: Offset(.38, .42)),
  (source: Offset(.62, .55), target: Offset(.62, .42)),
  (source: Offset(.85, .50), target: Offset(.86, .42)),
  (source: Offset(.35, .25), target: Offset(.36, .17)),
  (source: Offset(.65, .25), target: Offset(.64, .17)),
];

bool _usesLegacyFlat442Layout(List<MatchCompositionEntry> entries) {
  if (entries.length != _legacyFlat442DisplayMap.length) return false;
  final positions = entries
      .where((entry) => entry.x != null && entry.y != null)
      .map((entry) => Offset(entry.x!, entry.y!))
      .toList();
  if (positions.length != _legacyFlat442DisplayMap.length) return false;
  return _legacyFlat442DisplayMap.every(
    (mapping) => positions.any(
      (position) => (position - mapping.source).distance <= .025,
    ),
  );
}

Offset _legacyFlat442Position(MatchCompositionEntry entry) {
  final raw = Offset(entry.x!, entry.y!);
  for (final mapping in _legacyFlat442DisplayMap) {
    if ((raw - mapping.source).distance <= .025) return mapping.target;
  }
  return raw;
}

/// Les titulaires tels qu'on les dessine : sur les emplacements actuels du
/// dispositif quand c'est possible, sinon à leurs coordonnées enregistrées.
List<MatchCompositionEntry> _displayFieldEntries(
  String? formationCode,
  List<MatchCompositionEntry> entries,
) {
  final aligned = alignFieldToFormation(formationCode, entries);
  if (!identical(aligned, entries)) return aligned;
  if (!_usesLegacyFlat442Layout(entries)) return entries;
  return [
    for (final entry in entries)
      entry.moveTo(
        MatchCompositionZone.field,
        x: _legacyFlat442Position(entry).dx,
        y: _legacyFlat442Position(entry).dy,
        sortOrder: entry.sortOrder,
      ),
  ];
}

/// Rendu unifié de la composition d'un match terminé, que la donnée vienne
/// du système Live ou de l'archive historique importée : même terrain
/// (photos, buts ⚽, passes 👟, couronne 👑) quand une
/// composition avec positions existe, même liste simple « Joueurs (n) » en
/// repli sinon — pour qu'une fiche de match archivé et une fiche de match
/// courant se ressemblent trait pour trait.
class CompletedCompositionCard extends StatelessWidget {
  const CompletedCompositionCard({
    super.key,
    required this.composition,
    required this.fallbackPlayers,
    this.onPlayerTap,
  });

  final MatchComposition? composition;
  final List<CompletedPlayerSummary> fallbackPlayers;

  /// Appelé au toucher d'un joueur du terrain ou du banc (lecture seule :
  /// ouvre sa fiche). Sans lui, les joueurs ne réagissent pas au toucher.
  final ValueChanged<MatchCompositionEntry>? onPlayerTap;

  @override
  Widget build(BuildContext context) {
    final fieldEntries =
        composition?.entriesFor(MatchCompositionZone.field) ?? const [];
    if (fieldEntries.isNotEmpty) {
      return _MpgCompletedCard(
        composition: composition!,
        onPlayerTap: onPlayerTap,
      );
    }
    return PresentsNuit([
      for (final p in fallbackPlayers)
        (
          nom: p.name,
          photo: p.photoUrl,
          initiale: p.lastInitial,
          buts: p.goals,
          couronne: p.isMotm,
        ),
    ]);
  }
}

/// Rendu MPG d'une composition publiée (photos, couronne 👑, ballons et
/// crampons 👟) pour un match terminé — identique à l'affichage d'avant-match.
class _MpgCompletedCard extends StatelessWidget {
  const _MpgCompletedCard({required this.composition, this.onPlayerTap});

  final MatchComposition composition;
  final ValueChanged<MatchCompositionEntry>? onPlayerTap;

  @override
  Widget build(BuildContext context) {
    final bench = composition.entriesFor(MatchCompositionZone.bench);
    final field = _displayFieldEntries(
      composition.formationCode,
      composition.entriesFor(MatchCompositionZone.field),
    );
    return CompoTermineeNuit(
      onze: field,
      banc: bench,
      surJoueur: onPlayerTap,
    );
  }
}
