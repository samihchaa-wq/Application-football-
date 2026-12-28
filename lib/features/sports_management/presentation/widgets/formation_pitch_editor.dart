import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:flutter/material.dart';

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

Offset _displayPosition(
  MatchCompositionEntry entry, {
  required bool legacyFlat442,
}) {
  final raw = Offset(entry.x ?? .5, entry.y ?? .5);
  if (!legacyFlat442) return raw;
  for (final mapping in _legacyFlat442DisplayMap) {
    if ((raw - mapping.source).distance <= .025) return mapping.target;
  }
  return raw;
}

/// Le joueur affiché sur chaque poste, indexé par position dans
/// [slots].
///
/// L'association est exclusive : un joueur n'apparaît que sur un seul
/// poste. Les paires les plus proches sont servies en premier, si bien
/// qu'un poste vide ne « récupère » jamais le joueur du poste voisin.
Map<int, MatchCompositionEntry> formationEntriesBySlot(
  List<FootballFormationSlot> slots,
  List<MatchCompositionEntry> entries,
) {
  final legacyFlat442 = _usesLegacyFlat442Layout(entries);
  final pairs = <({int slot, int entry, double distance})>[];
  for (var slot = 0; slot < slots.length; slot += 1) {
    for (var entry = 0; entry < entries.length; entry += 1) {
      final current = _displayPosition(
        entries[entry],
        legacyFlat442: legacyFlat442,
      );
      final distance = (current - slots[slot].position).distance;
      if (distance < .12) {
        pairs.add((slot: slot, entry: entry, distance: distance));
      }
    }
  }
  pairs.sort((a, b) => a.distance.compareTo(b.distance));

  final result = <int, MatchCompositionEntry>{};
  final placed = <int>{};
  for (final pair in pairs) {
    if (result.containsKey(pair.slot) || placed.contains(pair.entry)) {
      continue;
    }
    result[pair.slot] = entries[pair.entry];
    placed.add(pair.entry);
  }

  // Compatibilité : les nouveaux gabarits peuvent déplacer un poste alors
  // qu'une composition enregistrée conserve encore ses anciennes
  // coordonnées. Dans ce cas seulement, slot_label permet de retrouver le
  // joueur au lieu de le faire disparaître du terrain.
  for (var slot = 0; slot < slots.length; slot += 1) {
    if (result.containsKey(slot)) continue;
    for (var entry = 0; entry < entries.length; entry += 1) {
      if (placed.contains(entry)) continue;
      if (entries[entry].slotLabel != slots[slot].label) {
        continue;
      }
      result[slot] = entries[entry];
      placed.add(entry);
      break;
    }
  }
  return result;
}
