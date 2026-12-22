import 'package:petit_filet/core/utils/name_validation.dart';

final RegExp _guestMention = RegExp(r'\s*\(invité\)\s*$', caseSensitive: false);

/// « Max Dupont (Invité) » → « Max Dupont ». Sous une photo du terrain, la
/// mention réduisait tout le nom jusqu'à le rendre illisible.
String withoutGuestMention(String name) =>
    name.replaceFirst(_guestMention, '').trim();

/// Noms courts d'une même liste. Chacun garde son nom affiché, sauf ceux qui
/// partagent le même : ils reçoivent l'initiale de leur nom de famille,
/// allongée tant qu'elle ne suffit pas (« Karim B. », sinon « Karim Ba. » et
/// « Karim Be. »).
///
/// Sans elle, deux « Hugo » sont impossibles à distinguer au moment
/// d'attribuer un but ou de voter. Deux personnes aux mêmes prénom et nom
/// restent identiques : seul un surnom les départage.
List<String> shortNames(List<({String name, String? lastName})> people) {
  final names = [for (final person in people) person.name];
  final sameName = <String, List<int>>{};
  for (final (index, person) in people.indexed) {
    final lastName = person.lastName?.trim() ?? '';
    // Compte supprimé : « Ancien » seul ne voudrait rien dire.
    if (person.name.trim() == 'Ancien' && _formerPlayer.hasMatch(lastName)) {
      names[index] = 'Ancien $lastName';
      continue;
    }
    final key = personNameSortKey(person.name);
    if (key.isNotEmpty) sameName.putIfAbsent(key, () => []).add(index);
  }
  for (final group in sameName.values) {
    if (group.length < 2) continue;
    for (final index in group) {
      final mark = _lastNameMark(people[index].lastName, [
        for (final other in group)
          if (other != index) people[other].lastName,
      ]);
      if (mark.isNotEmpty) names[index] = '${names[index].trim()} $mark';
    }
  }
  return names;
}

/// Nom de famille d'un compte supprimé : « joueur », « joueur 2 »…
final _formerPlayer = RegExp(r'^joueur( \d+)?$');

/// Le plus court début de [lastName] qu'aucun des [others] ne partage.
String _lastNameMark(String? lastName, Iterable<String?> others) {
  final mine = lastName?.trim() ?? '';
  if (mine.isEmpty) return '';
  var length = 1;
  for (final other in others) {
    final theirs = other?.trim() ?? '';
    final shared = _sharedStart(mine, theirs);
    // Même nom de famille : en montrer plus ne départagerait rien.
    if (shared == mine.length && shared == theirs.length) continue;
    if (shared >= length) length = shared + 1;
  }
  // « El. » pour El Amrani : aller jusqu'à la lettre qui suit l'espace.
  while (length < mine.length && ' -\'’'.contains(mine[length - 1])) {
    length++;
  }
  final typed = mine == mine.toUpperCase() ? mine.toLowerCase() : mine;
  if (length >= mine.length && mine.length > 1) {
    return capitalizePersonName(typed);
  }
  return '${capitalizePersonName(typed.substring(0, length))}.'
      .replaceFirst('..', '.');
}

/// Nombre de lettres communes au début de deux noms, sans casse ni accents.
int _sharedStart(String a, String b) {
  var count = 0;
  while (count < a.length &&
      count < b.length &&
      personNameSortKey(a[count]) == personNameSortKey(b[count])) {
    count++;
  }
  return count;
}

/// Lignes de joueurs reçues du serveur, où `display_name` devient le nom court
/// de chacun (voir [shortNames]).
List<Map<String, dynamic>> withHomonymInitials(Object? raw) {
  if (raw is! List) return const [];
  final rows = [
    for (final row in raw)
      row is Map ? Map<String, dynamic>.from(row) : <String, dynamic>{},
  ];
  String text(Object? value) => (value ?? '').toString();
  final names = shortNames([
    for (final row in rows)
      (
        name: text(row['display_name']),
        // Une composition publiée avant l'ajout du nom n'a que l'initiale.
        lastName: text(row['last_name']).trim().isEmpty
            ? text(row['last_initial'])
            : text(row['last_name']),
      ),
  ]);
  for (final (index, row) in rows.indexed) {
    if (names[index] != text(row['display_name'])) {
      row['display_name'] = names[index];
    }
  }
  return rows;
}

/// Joueurs proposés à l'ajout pendant un match. Ceux que la feuille connaît y
/// gardent le nom qu'elle leur donne ([sheetNames], par participant) : proposer
/// « Hugo » quand « Hugo Ma. » et « Hugo Me. » jouent déjà ne dit pas lequel.
List<Map<String, dynamic>> withSheetNames(
  Object? raw,
  Map<String, String> sheetNames,
) {
  final rows = withHomonymInitials(raw);
  for (final row in rows) {
    if (sheetNames[row['participant_id']?.toString()] case final String name) {
      row['display_name'] = name;
    }
  }
  return rows;
}

/// Nom à afficher pour chaque personne d'une même liste. Celles qui y portent
/// le même nom affiché prennent [whenShared] : le nom complet, côté admin (qui
/// relie un compte ou attribue un badge).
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
