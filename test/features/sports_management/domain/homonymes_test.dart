import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/matches/domain/history_match_draft.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/homonyms.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/features/match_live/domain/match_live_add_player_options.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability_board.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';

/// Deux Hugo dans la même équipe : sans rien de plus, on attribue le but, la
/// passe ou le vote au mauvais joueur. L'initiale du nom les départage, et
/// n'apparaît que dans ce cas.
void main() {
  Map<String, dynamic> entry(String id, String name, String? initial) => {
        'participant_id': id,
        'display_name': name,
        'last_initial': initial,
        'zone': 'field',
      };

  final lineup = {
    'match_id': 'm',
    'entries': [
      entry('p1', 'Hugo', 'M'),
      entry('p2', 'hugo ', 'D'),
      entry('p3', 'Lucas', 'B'),
    ],
  };

  group('shortNames', () {
    List<String> names(List<String> fullNames) =>
        shortNames([for (final name in fullNames) splitFullName(name)]);

    test('un prénom unique reste seul, sans nom rien n’est inventé', () {
      expect(names(['Olivier Martin', 'Aki']), ['Olivier', 'Aki']);
      expect(names(['Aki', 'Aki']), ['Aki', 'Aki']);
    });

    test('même initiale : le nom s’allonge jusqu’à les départager', () {
      expect(
        names(['Karim Benali', 'Karim Bakri', 'Karim Durand', 'Léo Benali']),
        ['Karim Be.', 'Karim Ba.', 'Karim D.', 'Léo'],
      );
      expect(names(['Karim BENALI', 'karim benoît']),
          ['Karim Bena.', 'karim Beno.']);
    });

    test('un nom qui contient l’autre s’affiche en entier', () {
      expect(names(['Tom Ben', 'Tom Benali']), ['Tom Ben', 'Tom Bena.']);
    });

    test('particules : la lettre qui suit l’espace compte', () {
      expect(
        names(['Ali El Amrani', 'Ali El Idrissi', 'Ali Elbaz']),
        ['Ali El A.', 'Ali El I.', 'Ali Elb.'],
      );
      expect(names(['Tom Le Goff', 'Tom Lebrun']), ['Tom Le G.', 'Tom Leb.']);
    });

    test('mêmes prénom et nom : rien ne les départage, l’initiale reste', () {
      expect(names(['Hugo Petit', 'Hugo petit']), ['Hugo P.', 'Hugo P.']);
    });

    test('un compte supprimé s’appelle « Ancien joueur », jamais « Ancien »',
        () {
      expect(
        names(['Ancien joueur', 'Ancien joueur 2', 'Léo Petit']),
        ['Ancien joueur', 'Ancien joueur 2', 'Léo'],
      );
    });
  });

  group('withHomonymInitials', () {
    List<String> names(List<Map<String, dynamic>> rows) => [
          for (final row in withHomonymInitials(rows))
            row['display_name'].toString(),
        ];

    test("n'ajoute l'initiale qu'aux homonymes", () {
      expect(
        names([
          {'display_name': 'Hugo', 'last_initial': 'M'},
          {'display_name': 'Hugo', 'last_name': 'durand'},
          {'display_name': 'Lucas', 'last_initial': 'B'},
        ]),
        ['Hugo M.', 'Hugo D.', 'Lucas'],
      );
    });

    test('préfère le nom à l’initiale quand le serveur envoie les deux', () {
      expect(
        names([
          {'display_name': 'Hugo', 'last_initial': 'M', 'last_name': 'Martin'},
          {'display_name': 'Hugo', 'last_initial': 'M', 'last_name': 'Mercier'},
          {'display_name': 'Hugo', 'last_initial': 'D', 'last_name': null},
        ]),
        ['Hugo Ma.', 'Hugo Me.', 'Hugo D.'],
      );
    });

    test('ignore la casse et les accents', () {
      expect(
        names([
          {'display_name': 'Léo', 'last_initial': 'P'},
          {'display_name': 'leo', 'last_initial': 'R'},
        ]),
        ['Léo P.', 'leo R.'],
      );
    });

    test('garde le nom tel quel quand le nom de famille est inconnu', () {
      expect(
        names([
          {'display_name': 'Hugo'},
          {'display_name': 'Hugo', 'last_initial': 'M'},
        ]),
        ['Hugo', 'Hugo M.'],
      );
    });

    test('ne touche ni aux lignes sans nom ni à la source', () {
      final source = [
        {'display_name': 'Hugo', 'last_initial': 'M'},
        {'display_name': 'Hugo', 'last_initial': 'D'},
        <String, dynamic>{'last_name': 'Durand'},
      ];
      withHomonymInitials(source);
      expect(source.first['display_name'], 'Hugo');
      expect(withHomonymInitials(source).last, {'last_name': 'Durand'});
      expect(withHomonymInitials(null), isEmpty);
    });
  });

  test('la composition distingue les deux Hugo', () {
    expect(
      MatchComposition.tryFromRpc(lineup)!.entries.map((e) => e.displayName),
      ['Hugo M.', 'Hugo D.', 'Lucas'],
    );
  });

  test('le Live les distingue aussi dans son journal', () {
    final bundle = MatchLiveStateBundle.fromRpc({
      'lineup': lineup,
      'events': [
        {
          'id': 'e1',
          'event_type': 'goal_us',
          'scorer_participant_id': 'p2',
          'scorer_name': 'Hugo',
          'assist_participant_id': 'p1',
          'assist_name': 'Hugo',
        },
        {
          'id': 'e2',
          'event_type': 'substitution',
          'player_in_participant_id': 'p1',
          'player_in_name': 'Hugo',
          'player_out_participant_id': 'parti',
          'player_out_name': 'Karim',
        },
      ],
    });
    expect(bundle.events.first.scorerName, 'Hugo D.');
    expect(bundle.events.first.assistName, 'Hugo M.');
    expect(bundle.events.last.playerInName, 'Hugo M.');
    expect(bundle.events.last.playerOutName, 'Karim');
  });

  test("les disponibilités et l'effectif les distinguent", () {
    final players = [
      {
        'participant_id': 'p1',
        'season_player_id': 's1',
        'first_name': 'Hugo',
        'last_name': 'Martin',
        'display_name': 'Hugo',
        'status': 'available',
      },
      {
        'participant_id': 'p2',
        'season_player_id': 's2',
        'first_name': 'Hugo',
        'last_name': 'Durand',
        'display_name': 'Hugo',
        'status': 'available',
      },
    ];
    final board = MatchAvailabilityBoard.fromRpc({
      'match_id': 'm',
      'kickoff_at': '2026-12-22T19:00:00Z',
      'availability_opens_at': '2026-12-15T19:00:00Z',
      'players': players,
    });
    expect(board.players.map((p) => p.displayName), ['Hugo M.', 'Hugo D.']);

    final convocations = MatchConvocations.fromRpc({
      'match_id': 'm',
      'season_id': 's',
      'kickoff_at': '2026-12-22T19:00:00Z',
      'players': players,
    });
    expect(
      convocations.players.map((p) => p.shortName),
      ['Hugo M.', 'Hugo D.'],
    );

    final waitlist = SportWaitlist.fromRpc({
      'season_id': 's',
      'entries': players,
    });
    expect(waitlist.entries.map((e) => e.displayName), ['Hugo M.', 'Hugo D.']);
  });

  test("l'ajout d'un joueur pendant le Live les distingue", () {
    final options = MatchLiveAddPlayerOptions.fromRpc({
      'match_id': 'm',
      'roster': [
        {'season_player_id': 's1', 'display_name': 'Hugo', 'last_initial': 'M'},
        {'season_player_id': 's2', 'display_name': 'Hugo', 'last_initial': 'D'},
      ],
      'guests': const <Object>[],
    });
    expect(options.roster.map((o) => o.displayName), ['Hugo M.', 'Hugo D.']);
  });

  test('le joueur proposé à l’ajout porte le nom que lui donne la feuille', () {
    final options = MatchLiveAddPlayerOptions.fromRpc({
      'match_id': 'm',
      'roster': [
        {
          'participant_id': 'p3',
          'season_player_id': 's3',
          'display_name': 'Hugo',
          'last_name': 'Meyer',
        },
        {
          'participant_id': 'p4',
          'season_player_id': 's4',
          'display_name': 'Léo',
          'last_name': 'Petit',
        },
      ],
      'guests': [
        for (final (id, last) in const [('g1', 'Dupont'), ('g2', 'Durand')])
          {
            'guest_player_id': id,
            'display_name': 'Max $last (Invité)',
            'last_name': last,
            'is_guest': true,
          },
      ],
    }, sheetNames: const {
      'p1': 'Hugo Ma.',
      'p2': 'Hugo Mer.',
      'p3': 'Hugo Mey.',
    });
    expect(options.roster.map((o) => o.displayName), ['Hugo Mey.', 'Léo']);
    expect(options.guests.map((o) => o.displayName), ['Max Dup.', 'Max Dur.']);
  });

  test('ancien match : deux « Hugo » sont proposés avec leur nom complet', () {
    final context = HistoryEntryContext.fromJson({
      'players': [
        {'player_id': 'a', 'name': 'Hugo Martin', 'display_name': 'Hugo'},
        {'player_id': 'b', 'name': 'Hugo Mercier', 'display_name': 'Hugo'},
        {'player_id': 'c', 'name': 'Léo Petit', 'display_name': 'Léo'},
      ],
    });
    expect(
      context.players.map((player) => player.displayName),
      ['Hugo Martin', 'Hugo Mercier', 'Léo'],
    );
    // Le nom envoyé au serveur ne change pas.
    expect(context.players.first.name, 'Hugo Martin');
  });

  test('comptes à relier : le nom de la fiche départage les homonymes', () {
    LinkableProfile account(String id, String first, String last) =>
        LinkableProfile(
          id: id,
          firstName: first,
          lastName: last,
          surnom: '',
          username: '',
        );
    expect(
      linkableNames([
        account('a', 'Hugo', 'Martin'),
        account('b', 'Hugo', ''),
        account('c', 'Léo', 'Petit'),
      ]),
      {'a': 'Hugo Martin', 'b': 'Hugo', 'c': 'Léo'},
    );
  });

  test('titulaires d’un badge : l’initiale départage les homonymes', () {
    Map<String, dynamic> row(String id, String first, String last) => {
          'profile_id': id,
          'badges': {'code': 'fidele'},
          'profiles': {
            'first_name': first,
            'surnom': null,
            'season_players': [
              {'last_name': last},
            ],
          },
        };
    final holders = groupBadgeHolders([
      row('a', 'Hugo', 'Martin'),
      row('b', 'Hugo', 'Petit'),
      row('c', 'Léo', 'Petit'),
    ])['fidele']!;
    expect(holders.map((holder) => holder.name), ['Hugo M.', 'Hugo P.', 'Léo']);
  });

  test('invités : un match entre nous n’a pas d’adversaire', () {
    AdminSportMatch match(String type) => AdminSportMatch.fromJson({
          'id': 'm',
          'kickoff_at': '2026-12-23T20:00:00Z',
          'match_type': type,
          'opponent_name': null,
        });
    expect(match('entre_nous').title, 'Match entre nous');
    expect(match('championnat').title, 'Adversaire');
  });
}
