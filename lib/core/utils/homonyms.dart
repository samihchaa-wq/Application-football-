import 'package:petit_filet/core/utils/name_validation.dart';

/// Lignes de joueurs reçues du serveur, où deux personnes affichées sous le
/// même nom sont départagées par l'initiale de leur nom de famille.
///
/// Sans elle, « Hugo » et « Hugo » sont impossibles à distinguer au moment
/// d'attribuer un but ou de voter. L'initiale n'apparaît que dans ce cas : un
/// prénom unique dans la liste reste seul, comme dans les statistiques.
List<Map<String, dynamic>> withHomonymInitials(Object? raw) {
  if (raw is! List) return const [];
  final rows = [
    for (final row in raw)
      row is Map ? Map<String, dynamic>.from(row) : <String, dynamic>{},
  ];
  final counts = <String, int>{};
  for (final row in rows) {
    final key = _key(row);
    if (key.isNotEmpty) counts[key] = (counts[key] ?? 0) + 1;
  }
  for (final row in rows) {
    if ((counts[_key(row)] ?? 0) < 2) continue;
    row['display_name'] = statisticsName(
      row['display_name'].toString(),
      lastInitial: (row['last_initial'] ?? row['last_name'])?.toString(),
      isHomonym: true,
    );
  }
  return rows;
}

/// Nom à afficher pour chaque personne d'une même liste. Celles qui y portent
/// le même nom affiché prennent [whenShared] : le nom complet côté admin (qui
/// relie un compte ou attribue un badge), l'initiale ailleurs.
Map<String, String> distinctNamesById<T>(
  Iterable<T> people, {
  required String Function(T) id,
  required String Function(T) name,
  required String Function(T) whenShared,
}) {
  final counts = <String, int>{};
  for (final person in people) {
    final key = personNameSortKey(name(person));
    counts[key] = (counts[key] ?? 0) + 1;
  }
  String label(T person) {
    if (counts[personNameSortKey(name(person))]! < 2) return name(person);
    final distinct = whenShared(person).trim();
    return distinct.isEmpty ? name(person) : distinct;
  }

  return {for (final person in people) id(person): label(person)};
}

/// Nom de famille lu sur les fiches d'effectif jointes à un compte
/// (`season_players(last_name)`) : celui du compte n'est pas lisible.
String rosterLastName(Object? rows) {
  for (final row in rows is List ? rows : const []) {
    final name = row is Map ? (row['last_name'] ?? '').toString().trim() : '';
    if (name.isNotEmpty) return name;
  }
  return '';
}

String _key(Map<String, dynamic> row) =>
    personNameSortKey((row['display_name'] ?? '').toString());

/// Fait ou événement de match dont les joueurs reprennent le nom affiché dans
/// la composition, initiale comprise. Un joueur absent de [names] garde le nom
/// transmis avec le fait.
Map<String, dynamic> withParticipantNames(
  Map<String, dynamic> fact,
  Map<String, String> names,
) {
  return {
    ...fact,
    for (final role in const ['scorer', 'assist', 'player_in', 'player_out'])
      if (names[fact['${role}_participant_id']?.toString()]
          case final String name)
        '${role}_name': name,
  };
}
