import 'dart:async';

import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/feature_flags/domain/feature_flags.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/data/scheduled_match_creation_repository.dart';
import 'package:petit_filet/features/matches/domain/championship_round.dart';
import 'package:petit_filet/features/matches/domain/convocation_launch.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/calendar_entry_form_page.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_fields.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Formulaire « Ajouter au calendrier » (point 13 de l'audit du 26/11) :
/// les valeurs proposées par défaut ne doivent pas piéger l'administrateur.
void main() {
  testWidgets(
      'un match proposé pour demain dit que les disponibilités s’ouvrent '
      'tout de suite', (tester) async {
    await _openForm(tester);

    // Demain 21 h : le J-6 à 12 h est derrière nous.
    expect(find.textContaining('est déjà passé'), findsOneWidget);
    expect(find.textContaining('touche «\u00A0Choisir\u00A0»'), findsOneWidget);
  });

  testWidgets(
      'Ajouter reprend les retouches de Modifier : champs simples, '
      'Autre stade, case sur une ligne', (tester) async {
    await _openForm(tester);

    // Champ « Adversaire » (4/5) + « + » seul, comme dans Modifier.
    expect(find.text('Adversaire'), findsOneWidget);
    expect(find.byTooltip('Ajouter un adversaire'), findsOneWidget);
    // Journée : simple champ encadré, plus de ligne à menu.
    expect(find.text('Journée de championnat :'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MatchChampionshipRoundField),
        matching: find.byType(TextFormField),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.unfold_more_outlined), findsNWidgets(2));
    // Adresse : bouton « Autre stade » et case sur une ligne.
    expect(find.byKey(const Key('match-form-other-venue')), findsOneWidget);
    // À domicile, la case change le terrain du club, pas celui de l'adversaire.
    expect(find.text('Garder pour nos matchs à domicile'), findsOneWidget);
    await tester.tap(find.text('Extérieur'));
    await tester.pump();
    expect(find.text('Garder cette adresse pour cette équipe'), findsOneWidget);
    // Plus de champ « Stade de l’adversaire » avec phrase d’aide.
    expect(find.text('Stade de l’adversaire'), findsNothing);
  });

  testWidgets('le « + » reprend le nom d’adversaire déjà tapé', (tester) async {
    await _openForm(tester);

    final field = find.widgetWithText(TextFormField, 'Adversaire');
    await tester.ensureVisible(field);
    await tester.enterText(field, 'FC Test');
    await tester.pump();
    await tester.tap(find.byTooltip('Ajouter un adversaire'));
    await tester.pumpAndSettle();

    expect(find.text('Nouvel adversaire'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('FC Test'),
      ),
      findsOneWidget,
    );

    // Le clavier se ferme pendant que la fenêtre disparaît : elle se redessine
    // avec un champ encore vivant.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pump();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('un match entre nous n’a ni adversaire ni case d’adresse',
      (tester) async {
    await _openForm(tester);

    final internal = find.text('Match entre nous');
    await tester.ensureVisible(internal);
    await tester.tap(internal);
    await tester.pumpAndSettle();

    expect(find.text('Adversaire'), findsNothing);
    expect(find.textContaining('Garder '), findsNothing);
    expect(find.byKey(const Key('match-form-other-venue')), findsOneWidget);
  });

  testWidgets(
      'un envoi refusé ramène l’erreur à l’écran, et elle disparaît dès la '
      'saisie', (tester) async {
    await _openForm(tester);
    final event = find.text('Événement');
    await tester.ensureVisible(event);
    await tester.tap(event);
    await tester.pumpAndSettle();

    await tester.binding.setSurfaceSize(const Size(900, 420));
    await tester.pumpAndSettle();
    final submit = find.descendant(
      of: find.byType(ListView),
      matching: find.text('Ajouter'),
    );
    await tester.scrollUntilVisible(
      submit,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();

    final error = find.text('Écris le nom de l’événement');
    expect(error.hitTestable(), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nom de l’événement'),
      'Repas',
    );
    await tester.pumpAndSettle();
    expect(error, findsNothing);
  });

  testWidgets(
      'la journée proposée suit la dernière journée prévue, pas la plus haute',
      (tester) async {
    final now = DateTime.now();
    await _openForm(
      tester,
      matches: [
        // Ancienne rencontre de la saison saisie avec un numéro élevé.
        _match('m-old',
            round: 22, kickoff: now.subtract(const Duration(days: 60))),
        _match('m-7', round: 7, kickoff: now.subtract(const Duration(days: 7))),
        _match('m-8', round: 8, kickoff: now.add(const Duration(days: 7))),
        // Autre saison : ignorée.
        _match(
          'm-other',
          round: 30,
          kickoff: now.add(const Duration(days: 20)),
          seasonId: 's0',
        ),
      ],
    );

    final field = tester.widget<TextFormField>(
      find.descendant(
        of: find.byType(MatchChampionshipRoundField),
        matching: find.byType(TextFormField),
      ),
    );
    expect(field.controller!.text, '9');
  });

  testWidgets('un club tout neuf crée son premier match en tapant l’adversaire',
      (tester) async {
    final created = _RecordingCreation();
    final controller = await _openForm(tester, opponents: [], created: created);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Adversaire'),
      'US Revel',
    );
    await tester.tap(_submitButton);
    await tester.pumpAndSettle();

    expect(controller.addedOpponents, ['US Revel']);
    expect(created.opponentIds, ['new-0']);
  });

  // Coupure entre les deux envois : le match existait, mais le formulaire
  // restait ouvert sur une erreur, et le renvoyer était refusé.
  testWidgets('match créé, journée non enregistrée : le formulaire se ferme',
      (tester) async {
    final created = _RecordingCreation();
    await _openForm(tester, created: created, roundFails: true);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Adversaire'),
      'FC Test',
    );
    await tester.tap(_submitButton);
    await tester.pumpAndSettle();

    expect(created.opponentIds, ['o1']);
    expect(find.byType(CalendarEntryFormPage), findsNothing);
    expect(find.text(championshipRoundNotSaved), findsOneWidget);
  });

  testWidgets(
      'sans saison, la saison créée en route ne fait pas perdre la saisie',
      (tester) async {
    final created = _RecordingCreation();
    final controller = await _openForm(tester, created: created, season: false);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Adversaire'),
      'FC Test',
    );
    await tester.tap(_submitButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('ta saisie est gardée'), findsOneWidget);

    // Refus : rien ne bouge.
    await tester.tap(find.text('Plus tard'));
    await tester.pumpAndSettle();
    expect(controller.loads, 0);

    await tester.tap(_submitButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('season-required-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('saison retour=1'));
    await tester.pumpAndSettle();

    // De retour sur le formulaire rempli : un seul appui suffit.
    expect(controller.loads, 1);
    expect(find.text('FC Test'), findsWidgets);
    await tester.tap(_submitButton);
    await tester.pumpAndSettle();
    expect(created.opponentIds, ['o1']);
    expect(created.seasonIds, ['s1']);
  });

  testWidgets(
      'un nom tapé reprend l’équipe connue, mais n’en crée pas une qui lui '
      'ressemble', (tester) async {
    final created = _RecordingCreation();
    final controller = await _openForm(tester, created: created);
    final field = find.widgetWithText(TextFormField, 'Adversaire');

    // Nom incomplet : « FC Test » existe, l'admin doit trancher.
    await tester.enterText(field, 'FC Te');
    await tester.tap(_submitButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('Choisis l’équipe dans la liste'), findsOne);
    expect(created.opponentIds, isEmpty);

    // Même nom, casse différente : c'est la même équipe.
    await tester.enterText(field, 'fc test');
    await tester.tap(_submitButton);
    await tester.pumpAndSettle();
    expect(controller.addedOpponents, isEmpty);
    expect(created.opponentIds, ['o1']);
  });

  testWidgets(
      'sur un petit écran, le nom tapé reste et l’oubli de l’adversaire est '
      'signalé', (tester) async {
    final created = _RecordingCreation();
    await _openForm(tester, opponents: [], created: created);
    await tester.binding.setSurfaceSize(const Size(390, 420));
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    final field = find.widgetWithText(TextFormField, 'Adversaire');

    // Rien de tapé : l'envoi depuis le bas ramène l'erreur à l'écran.
    await tester.scrollUntilVisible(_submitButton, 200, scrollable: scrollable);
    await tester.tap(_submitButton);
    await tester.pumpAndSettle();
    expect(
      find.text('Écris le nom de l’adversaire').hitTestable(),
      findsOneWidget,
    );
    expect(created.opponentIds, isEmpty);

    await tester.enterText(field, 'US Revel');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.scrollUntilVisible(_submitButton, 200, scrollable: scrollable);
    await tester.scrollUntilVisible(field, -200, scrollable: scrollable);
    expect(
      tester.widget<TextFormField>(field).controller!.text,
      'US Revel',
    );
  });
}

final _submitButton = find.descendant(
  of: find.byType(ListView),
  matching: find.text('Ajouter'),
);

class _RecordingCreation implements ScheduledMatchCreationRepository {
  final opponentIds = <String>[];
  final seasonIds = <String>[];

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
    opponentIds.add(opponentId);
    seasonIds.add(seasonId);
    return 'match-1';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MatchModel _match(
  String id, {
  required int round,
  required DateTime kickoff,
  String seasonId = 's1',
}) {
  return MatchModel(
    id: id,
    seasonId: seasonId,
    opponentId: 'o1',
    kickoffAt: kickoff,
    isHome: true,
    plannedDurationMinutes: 90,
    status: 'a_venir',
    ownScore: null,
    opponentScore: null,
    matchType: 'championnat',
    championshipRound: round,
    oddsWin: 2,
    oddsDraw: 3,
    oddsLoss: 4,
    opponentName: 'FC Test',
  );
}

Future<_StaticMatchesController> _openForm(
  WidgetTester tester, {
  List<MatchModel> matches = const [],
  List<Map<String, dynamic>> opponents = const [
    {'id': 'o1', 'name': 'FC Test', 'address': ''},
  ],
  ScheduledMatchCreationRepository? created,
  bool season = true,
  bool roundFails = false,
}) async {
  // Seule assertion tolérée (comme dans match_form_page_test) : la case
  // « Garder cette adresse » est posée sur un fond coloré, ce que Flutter
  // signale en mode test. Toute autre erreur fait échouer le test.
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains(
          'ListTile background color or ink splashes may be invisible',
        )) {
      return;
    }
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
  await tester.binding.setSurfaceSize(const Size(900, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final navigatorKey = GlobalKey<NavigatorState>();
  late _StaticMatchesController controller;
  final router = GoRouter(
    navigatorKey: navigatorKey,
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('Calendrier')),
      ),
      GoRoute(
        path: '/admin/season',
        builder: (context, state) => Scaffold(
          body: TextButton(
            onPressed: () => context.pop(true),
            child: Text('saison ${state.uri.query}'),
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith((ref) => _SignedInController()),
        matchesRepositoryProvider.overrideWithValue(
          _FakeMatchesRepository(roundFails: roundFails),
        ),
        matchesControllerProvider.overrideWith(
          (ref) => controller = _StaticMatchesController(
            ref,
            matches,
            opponents,
            season: season,
          ),
        ),
        if (created != null)
          scheduledMatchCreationRepositoryProvider.overrideWithValue(created),
        featureFlagsControllerProvider.overrideWith(_PendingFlags.new),
        sportsManagementEnabledProvider.overrideWithValue(false),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  unawaited(
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const CalendarEntryFormPage()),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

class _StaticMatchesController extends MatchesController {
  _StaticMatchesController(
    Ref ref,
    List<MatchModel> matches,
    List<Map<String, dynamic>> opponents, {
    bool season = true,
  }) : super(_FakeMatchesRepository(), ref) {
    state = MatchesState(
      isLoading: false,
      matches: matches,
      seasons: [if (season) _open, _closed],
      opponents: opponents,
      selectedSeasonId: 's1',
    );
  }

  static const _open = {'id': 's1', 'name': '2026-2027', 'status': 'open'};
  static const _closed = {'id': 's0', 'name': '2025-2026', 'status': 'closed'};

  final addedOpponents = <String>[];

  /// Relectures forcées (une saison vient d'être créée).
  int loads = 0;

  @override
  Future<({String? id, String? error})> createOpponent(String name) async {
    addedOpponents.add(name);
    return (id: 'new-${addedOpponents.length - 1}', error: null);
  }

  @override
  Future<void> load({
    String? seasonId,
    bool allSeasons = false,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) return;
    loads++;
    state = state.copyWith(seasons: const [_open, _closed]);
  }
}

class _FakeMatchesRepository implements MatchesRepository {
  _FakeMatchesRepository({this.roundFails = false});

  final bool roundFails;

  @override
  Future<String?> fetchClubHomeAddress() async => null;

  @override
  Future<({double win, double draw, double loss})?> previewMatchOdds({
    required String opponentId,
    required bool isHome,
    required DateTime referenceDate,
  }) async =>
      (win: 2.0, draw: 3.0, loss: 4.0);

  @override
  Future<void> setMatchChampionshipRound({
    required String matchId,
    required int? round,
  }) async {
    if (roundFails) throw StateError('réseau');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingFlags extends FeatureFlagsController {
  @override
  Future<FeatureFlagsSnapshot> build() =>
      Completer<FeatureFlagsSnapshot>().future;
}

class _SignedInController extends AuthController {
  _SignedInController() : super(_FakeAuthRepository()) {
    state = const AuthState(
      isLoading: false,
      isAuthenticated: true,
      hasSession: true,
      profile: AuthProfile(
        id: 'profile-1',
        firstName: 'Samih',
        lastName: 'Test',
        role: AuthRole.admin,
        isGoalkeeper: false,
        isActive: true,
        mustChangePassword: false,
      ),
    );
  }
}

class _FakeAuthRepository implements AuthRepository {
  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  final _events = StreamController<supabase.AuthState>.broadcast();

  @override
  Stream<supabase.AuthState> get authStateChanges => _events.stream;

  @override
  bool get hasSession => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
