import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/domain/feature_flags.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/club_events_repository.dart';
import 'package:petit_filet/features/matches/data/match_edit_schedule_repository.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/data/scheduled_match_creation_repository.dart';
import 'package:petit_filet/features/matches/domain/club_event.dart';
import 'package:petit_filet/features/matches/domain/club_venue.dart';
import 'package:petit_filet/features/matches/domain/convocation_launch.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/calendar_entry_form_page.dart';
import 'package:petit_filet/features/matches/presentation/match_form_page.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';

import 'accueil_outils.dart' show onEst;
import 'photo_outils.dart';

class _Depot implements MatchesRepository {
  @override
  Future<String?> fetchClubHomeAddress() async =>
      'Stade des Tilleuls, 4 rue du Lavoir';

  @override
  Future<List<ClubVenue>> fetchClubVenues() async => const [
        ClubVenue(
          id: 's0',
          name: 'Stade des Tilleuls',
          address: '4 rue du Lavoir',
        ),
        ClubVenue(id: 's1', name: 'Stade annexe', address: '6 rue du Lavoir'),
        ClubVenue(
          id: 's2',
          name: 'Gymnase du Parc',
          address: '2 allée du Parc',
        ),
      ];

  @override
  Future<int> fetchSportSquadLimit(String matchId) async => 16;

  @override
  Future<void> setMatchChampionshipRound({
    required String matchId,
    required int? round,
  }) async =>
      journees.add(round);

  final journees = <int?>[];

  @override
  Future<({double win, double draw, double loss})?> previewMatchOdds({
    required String opponentId,
    required bool isHome,
    required DateTime referenceDate,
  }) async =>
      (win: 2.0, draw: 3.0, loss: 4.0);

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Matchs extends MatchesController {
  _Matchs(Ref ref) : super(_Depot(), ref) {
    state = MatchesState(
      isLoading: false,
      matches: [_match('m1', 14)],
      seasons: const [
        {'id': 's1', 'name': '2026-2027', 'status': 'open'},
        {'id': 's2', 'name': '2025-2026', 'status': 'closed'},
      ],
      opponents: const [
        {
          'id': 'o1',
          'name': 'AS Montcornu',
          'address': '3 avenue des Platanes'
        },
        {'id': 'o2', 'name': 'FC Pont-Merlan', 'address': '12 route du Moulin'},
        {
          'id': 'o3',
          'name': 'Olympique de Saint-Aubin-les-Tilleuls',
          'address': '12 chemin des Peupliers'
        },
        {'id': 'o4', 'name': 'Racing Corvenoire', 'address': '8 rue du Port'},
        {'id': 'o5', 'name': 'US Brèvecombe', 'address': ''},
      ],
      selectedSeasonId: 's1',
    );
  }

  final ajoutes = <String>[];

  @override
  Future<({String? id, String? error})> createOpponent(String name) async {
    ajoutes.add(name);
    state = state.copyWith(
      opponents: [
        ...state.opponents,
        {'id': 'neuf', 'name': name, 'address': ''},
      ],
    );
    return (id: 'neuf', error: null);
  }

  @override
  Future<void> load({
    String? seasonId,
    bool allSeasons = false,
    bool forceRefresh = false,
  }) async {}
}

class _Creation implements ScheduledMatchCreationRepository {
  Map<String, Object?>? envoi;

  @override
  Future<String> createMatch({
    required String seasonId,
    required String opponentId,
    required DateTime kickoffAt,
    required bool isHome,
    required double oddsWin,
    required double oddsDraw,
    required double oddsLoss,
    required ConvocationLaunchMode launchMode,
    DateTime? customLaunchAt,
    DateTime? meetingAt,
    int? squadSizeLimit,
    String? address,
    bool rememberAddressAsDefault = false,
    String matchType = 'championnat',
    String? jerseyNote,
  }) async {
    envoi = {
      'adversaire': opponentId,
      'domicile': isHome,
      'effectif': squadSizeLimit,
      'adresse': address,
      'garde': rememberAddressAsDefault,
      'type': matchType,
      'maillot': jerseyNote,
      'mode': launchMode,
      'heure': kickoffAt.hour,
    };
    return 'cree';
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Modif implements MatchEditScheduleRepository {
  Map<String, Object?>? envoi;

  @override
  Future<MatchAvailabilitySchedule> fetchSchedule(String matchId) async =>
      (mode: ConvocationLaunchMode.automatic, customAt: null);

  @override
  Future<void> updateMatch({
    required String id,
    required String seasonId,
    required String opponentId,
    required DateTime kickoffAt,
    required bool isHome,
    required String status,
    required double oddsWin,
    required double oddsDraw,
    required double oddsLoss,
    required DateTime? expectedUpdatedAt,
    int? squadSizeLimit,
    String? address,
    bool rememberAddressAsDefault = false,
    String matchType = 'championnat',
    String? jerseyNote,
    DateTime? meetingAt,
    ConvocationLaunchMode? launchMode,
    DateTime? customLaunchAt,
  }) async =>
      envoi = {
        'effectif': squadSizeLimit,
        'type': matchType,
        'domicile': isHome,
      };

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Evenements implements ClubEventsRepository {
  final appels = <String>[];

  @override
  Future<void> updateEvent({
    required String id,
    required String seasonId,
    required String title,
    required DateTime startsAt,
    required String location,
  }) async =>
      appels.add('modifie $id $seasonId');

  @override
  Future<void> deleteEvent(String id) async => appels.add('supprime $id');

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Drapeaux extends FeatureFlagsController {
  @override
  Future<FeatureFlagsSnapshot> build() =>
      Completer<FeatureFlagsSnapshot>().future;
}

class _Auth implements AuthRepository {
  @override
  bool get currentUserHasNoClub => false;
  @override
  bool get hasSession => true;
  @override
  dynamic noSuchMethod(Invocation i) => i.memberName == #authStateChanges
      ? const Stream<Never>.empty()
      : super.noSuchMethod(i);
}

class _Session extends AuthController {
  _Session() : super(_Auth()) {
    state = const AuthState(
      isLoading: false,
      isAuthenticated: true,
      hasSession: true,
      profile: AuthProfile(
        id: 'p',
        firstName: 'Hugo',
        lastName: 'Essai',
        role: AuthRole.admin,
        isGoalkeeper: false,
        isActive: true,
        mustChangePassword: false,
      ),
    );
  }
}

/// Le jour de la maquette.
final _auj = ClubTime.fromWallClock(DateTime(2026, 12, 24, 10));

DateTime _le(int annee, int mois, int jour, int heure, [int minute = 0]) =>
    ClubTime.fromWallClock(DateTime(annee, mois, jour, heure, minute));

MatchModel _match(String id, int journee) => MatchModel(
      id: id,
      seasonId: 's1',
      opponentId: 'o1',
      kickoffAt: _le(2027, 1, 10, 10),
      isHome: true,
      plannedDurationMinutes: 90,
      status: 'a_venir',
      ownScore: null,
      opponentScore: null,
      matchType: 'championnat',
      championshipRound: journee,
      oddsWin: 2,
      oddsDraw: 3,
      oddsLoss: 4,
      opponentName: 'AS Montcornu',
      address: 'Stade des Tilleuls, 4 rue du Lavoir',
      jerseyNote: 'orange',
      updatedAt: DateTime.utc(2026, 9, 20),
    );

void main() {
  late _Creation creation;
  late _Modif modif;
  late _Evenements evenements;
  late _Matchs matchs;

  Future<void> ouvre(
    WidgetTester t,
    Widget page, {
    double hauteur = 845,
    bool premierPropose = true,
  }) async {
    onEst(_auj);
    ClubKits.setFromJson([
      for (final (slot, nom, corps, col) in [
        (JerseyOption.france, 'Domicile', 0xFFD62828, 0xFFFFFFFF),
        (JerseyOption.orange, 'Extérieur', 0xFF101418, 0xFFD62828),
      ])
        ClubKit(
          slot: slot,
          label: nom,
          body: Color(corps),
          trim: Color(col),
          goalkeeperBody: const Color(0xFF168A52),
          goalkeeperTrim: const Color(0xFFFFFFFF),
          enabled: premierPropose || slot != JerseyOption.france,
        ).toJson(),
    ]);
    addTearDown(ClubKits.reset);
    telephone(t, hauteur);
    creation = _Creation();
    modif = _Modif();
    evenements = _Evenements();
    await t.pumpWidget(
      appli(
        page,
        onglet: 1,
        reglages: [
          authControllerProvider.overrideWith((ref) => _Session()),
          isAdminViewProvider.overrideWithValue(true),
          matchesRepositoryProvider.overrideWithValue(_Depot()),
          matchesControllerProvider.overrideWith((r) => matchs = _Matchs(r)),
          scheduledMatchCreationRepositoryProvider.overrideWithValue(creation),
          matchEditScheduleRepositoryProvider.overrideWithValue(modif),
          clubEventsRepositoryProvider.overrideWithValue(evenements),
          featureFlagsControllerProvider.overrideWith(_Drapeaux.new),
          sportsManagementEnabledProvider.overrideWithValue(true),
          clubModuleEnabledProvider.overrideWith((ref, _) => true),
        ],
      ),
    );
    await attends(t);
  }

  /// Le jour et l'heure, choisis comme avec le doigt.
  Future<void> quand(WidgetTester t, int mois, int jour, int crans) async {
    await t.ensureVisible(find.text('Date'));
    await attends(t);
    await t.tap(find.text('Date'));
    await attends(t);
    for (var i = 0; i < mois; i++) {
      await t.tap(find.bySemanticsLabel('Mois d’après'));
      await attends(t);
    }
    await t.tap(find.text('$jour').last);
    await attends(t);
    // Sans l'année : l'an prochain se comprend tout seul.
    await t.tap(find.textContaining(RegExp('^Choisir le $jour \\D+\$')));
    await attends(t);
    if (crans == 0) return;
    await t.tap(find.text('Heure'));
    await attends(t);
    await t.drag(
      find.byType(ListWheelScrollView).first,
      Offset(0, 46.0 * crans),
    );
    await attends(t);
    await t.tap(find.textContaining('Choisir '));
    await attends(t);
  }

  Future<void> touche(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(f);
    await attends(t);
  }

  for (final (nom, premierPropose, touches, attendu) in [
    ('le premier maillot du club est choisi d’avance', true, 0, 'france'),
    ('un autre maillot se choisit d’un geste', true, 1, 'orange'),
    ('un maillot retouché s’enlève', true, 2, null),
    ('sans le premier, le suivant est choisi d’avance', false, 0, 'orange'),
  ]) {
    photographie(nom, (t) async {
      await ouvre(
        t,
        const CalendarEntryFormPage(),
        premierPropose: premierPropose,
      );
      if (!nouveau) return;
      await touche(t, find.text('Adversaire'));
      await t.tap(find.text('AS Montcornu'));
      await attends(t);
      for (var i = 0; i < touches; i++) {
        await touche(t, find.text('Extérieur').last);
      }
      await t.tap(find.text('Ajouter le match'));
      await attends(t);
      expect(creation.envoi?['maillot'], attendu);
      expect(creation.envoi?['domicile'], isTrue);
    });
  }

  photographie('créer un match', (t) async {
    await ouvre(t, const CalendarEntryFormPage());
    await photo(t, 'nouveau');
    if (!nouveau) {
      // Design actuel : le coach choisit, comme avant.
      expect(find.byKey(const ValueKey('jersey-selected-frame')), findsNothing);
      return;
    }

    // Sans adversaire, l'oubli est dit et ramené à l'écran.
    await t.tap(find.text('Ajouter le match'));
    await attends(t);
    expect(find.text('Choisis l’adversaire.').hitTestable(), findsOneWidget);
    expect(creation.envoi, isNull);
    await photo(t, 'nouveau-oubli');

    // Une équipe qui n'existe pas s'ajoute d'un geste.
    await touche(t, find.text('Adversaire'));
    await photo(t, 'adversaire');
    await t.enterText(
      find.byKey(const Key('nuit-liste-recherche')),
      'as montcornu',
    );
    await attends(t);
    expect(find.byKey(const Key('nuit-liste-ajouter')), findsNothing);
    await t.enterText(
      find.byKey(const Key('nuit-liste-recherche')),
      'US Neuve',
    );
    await attends(t);
    await photo(t, 'adversaire-neuf');
    await t.tap(find.byKey(const Key('nuit-liste-ajouter')));
    await attends(t);
    expect(matchs.ajoutes, ['US Neuve']);
    expect(find.text('US Neuve'), findsOneWidget);
    expect(find.text('Choisis l’adversaire.'), findsNothing);

    await touche(t, find.text('Extérieur').first);
    await touche(t, find.bySemanticsLabel('Plus, Journée de championnat'));
    await touche(t, find.bySemanticsLabel('Moins, Joueurs convoqués'));
    await touche(t, find.byKey(const Key('match-form-other-venue')));
    await photo(t, 'autre-stade');
    await t.tap(find.text('Stade annexe'));
    await attends(t);
    await t.tap(find.text('Ajouter le match'));
    await attends(t);
    expect(creation.envoi, {
      'adversaire': 'neuf',
      'domicile': false,
      'effectif': 13,
      'adresse': '6 rue du Lavoir',
      'garde': false,
      'type': 'championnat',
      // Le premier maillot du club, même à l'extérieur.
      'maillot': 'france',
      'mode': ConvocationLaunchMode.automatic,
      'heure': 21,
    });
    expect(find.byType(CalendarEntryFormPage), findsNothing);
  });

  photographie('la date, l’heure, le rendez-vous', (t) async {
    await ouvre(t, const CalendarEntryFormPage());
    if (!nouveau) return;
    await touche(t, find.text('Heure'));
    await photo(t, 'heure');
    await t.drag(
      find.byType(ListWheelScrollView).first,
      const Offset(0, 92),
    );
    await attends(t);
    await t.tap(find.text('Choisir 19h00'));
    await attends(t);
    expect(find.text('19h00'), findsOneWidget);
    expect(find.text('Rendez-vous à 18h30.'), findsOneWidget);

    await touche(t, find.text('Choisir').first);
    await photo(t, 'rendez-vous');
    await t.drag(
      find.byType(ListWheelScrollView).first,
      const Offset(0, -92),
    );
    await attends(t);
    await t.tap(find.text('Choisir 20h30'));
    await attends(t);
    expect(
      find.text('Le rendez-vous doit être avant le match.'),
      findsOneWidget,
    );

    await touche(t, find.text('Date'));
    expect(find.text('Quel jour\u00A0?'), findsOneWidget);
    await photo(t, 'jour');
    await t.tap(find.text('Annuler'));
    await attends(t);
    await touche(t, find.text('Choisir').last);
    await photo(t, 'convoc-jour');
  });

  photographie('un match entre nous, un événement', (t) async {
    await ouvre(t, const CalendarEntryFormPage(), hauteur: 1500);
    if (!nouveau) return;
    await photo(t, 'nouveau-long');
    await touche(t, find.text('Adversaire'));
    await t.tap(find.text('AS Montcornu').last);
    await attends(t);
    await quand(t, 2, 21, 11);
    expect(find.text('Dimanche 21\u00A0février'), findsOneWidget);
    expect(find.text('Rendez-vous à 09h30.'), findsOneWidget);
    await photo(t, 'nouveau-rempli');
    await t.pumpWidget(const SizedBox());

    await ouvre(t, const CalendarEntryFormPage(), hauteur: 1500);
    await touche(t, find.text('Match entre nous'));
    expect(find.text('Adversaire'), findsNothing);
    expect(find.text('Joueurs convoqués'), findsNothing);
    await quand(t, 1, 20, 1);
    await photo(t, 'entre-nous');
    await t.pumpWidget(const SizedBox());

    await ouvre(t, const CalendarEntryFormPage(), hauteur: 1500);
    await touche(t, find.text('Événement').first);
    await quand(t, 1, 30, 2);
    await photo(t, 'evenement');
    await t.tap(find.text('Ajouter l’événement'));
    await attends(t);
    expect(find.text('Écris le nom de l’événement.'), findsOneWidget);
    await photo(t, 'evenement-oubli');
  });

  photographie('modifier un match', (t) async {
    await ouvre(t, MatchFormPage(match: _match('m2', 12)));
    await photo(t, 'modifier');
    if (!nouveau) return;
    await touche(t, find.text('Amical'));
    await touche(t, find.bySemanticsLabel('Moins, Joueurs convoqués'));
    await t.tap(find.text('Enregistrer'));
    await attends(t);
    expect(modif.envoi, {'effectif': 15, 'type': 'amical', 'domicile': true});
  });

  photographie('quitter sans enregistrer', (t) async {
    await ouvre(t, MatchFormPage(match: _match('m2', 12)));
    if (!nouveau) return;
    await touche(t, find.text('Amical'));
    await t.tap(find.bySemanticsLabel('Retour'));
    await attends(t);
    await photo(t, 'quitter');
    await t.tap(find.text('Rester'));
    await attends(t);
    expect(find.byType(MatchFormPage), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Retour'));
    await attends(t);
    await t.tap(find.text('Quitter'));
    await attends(t);
    expect(find.byType(MatchFormPage), findsNothing);
  });

  photographie('changer la saison d’un événement', (t) async {
    if (!nouveau) return;
    await ouvre(
      t,
      CalendarEntryFormPage(
        event: ClubEvent(
          id: 'e1',
          seasonId: 's1',
          title: 'Repas du club',
          startsAt: _le(2027, 1, 23, 19, 30),
          location: 'Salle des fêtes, place du Marché',
          createdBy: 'p',
        ),
      ),
    );
    await touche(t, find.text('2026-2027'));
    await touche(t, find.text('2025-2026'));
    await t.tap(find.text('Enregistrer'));
    await attends(t);
    expect(evenements.appels, ['modifie e1 s2']);
  });

  photographie('modifier un événement', (t) async {
    await ouvre(
      t,
      CalendarEntryFormPage(
        event: ClubEvent(
          id: 'e1',
          seasonId: 's1',
          title: 'Repas du club',
          startsAt: _le(2027, 1, 23, 19, 30),
          location: 'Salle des fêtes, place du Marché',
          createdBy: 'p',
        ),
      ),
    );
    await photo(t, 'modifier-evenement');
    if (!nouveau) return;
    await touche(t, find.text('Supprimer l’événement'));
    expect(evenements.appels, isEmpty);
    await photo(t, 'evenement-supprime');
    await t.tap(find.text('Supprimer l’événement').last);
    await attends(t);
    expect(evenements.appels, ['supprime e1']);
  });
}
