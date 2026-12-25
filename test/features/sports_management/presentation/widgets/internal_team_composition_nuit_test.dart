import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/sports_management/data/internal_match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/player_identity_repository.dart';
import 'package:petit_filet/features/sports_management/domain/internal_match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/internal_team_composition_view.dart';

class _Depot implements InternalMatchCompositionRepository {
  _Depot(this.composition);

  final InternalMatchComposition composition;
  final papier = <List<InternalCompositionEntry>>[];
  var noms = ('', '');

  @override
  Future<InternalMatchComposition?> fetch(String matchId) async => composition;

  @override
  dynamic noSuchMethod(Invocation i) {
    if (i.memberName != #savePaperState) return super.noSuchMethod(i);
    final a = i.namedArguments;
    papier.add(List.of(a[#entries] as List<InternalCompositionEntry>));
    noms = (a[#team1Name] as String, a[#team2Name] as String);
    return Future.value(composition);
  }
}

InternalCompositionEntry _j(String nom, [int? equipe]) =>
    InternalCompositionEntry(
      participantId: nom,
      seasonPlayerId: nom,
      displayName: nom,
      isGuest: false,
      isGoalkeeper: false,
      teamNo: equipe,
    );

Future<_Depot> _ouvre(
  WidgetTester tester,
  List<InternalCompositionEntry> joueurs, {
  bool coach = true,
  bool enLigne = false,
}) async {
  tester.view.physicalSize = const Size(393, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final depot = _Depot(
    InternalMatchComposition(
      matchId: 'm',
      team1Name: 'Équipe 1',
      team2Name: 'Les anciens',
      online: enLigne,
      entries: joueurs,
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        internalMatchCompositionRepositoryProvider.overrideWithValue(depot),
        playerPositionArchiveProvider.overrideWith((ref) async => const {}),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: InternalTeamCompositionView(matchId: 'm', editable: coach),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return depot;
}

void main() {
  setUp(() => NouveauDesign.regle(actif: true));
  tearDown(() => NouveauDesign.regle(actif: false));

  Future<void> touche(WidgetTester tester, Finder quoi) async {
    await tester.tap(quoi);
    await tester.pumpAndSettle();
  }

  testWidgets('un joueur touché rejoint l’équipe choisie en bas',
      (tester) async {
    final depot = await _ouvre(tester, [_j('Adam'), _j('Hugo', 1)]);
    await touche(tester, find.text('Adam'));
    expect(find.text('Équipe de Adam'), findsOneWidget);
    await touche(tester, find.text('Les anciens').last);
    expect(find.text('Tous les joueurs sont répartis.'), findsOneWidget);
    await touche(tester, find.text('Enregistrer la composition'));
    expect(
      {for (final e in depot.papier.single) e.participantId: e.teamNo},
      {'Adam': 2, 'Hugo': 1},
    );
  });

  testWidgets('un joueur revient dans les non affectés', (tester) async {
    await _ouvre(tester, [_j('Adam', 2), _j('Hugo', 1)]);
    await touche(tester, find.text('Adam'));
    await touche(tester, find.text('Non affecté'));
    expect(find.text('Non affectés  1'), findsOneWidget);
  });

  testWidgets('une équipe sans nom prend la couleur de son maillot',
      (tester) async {
    final depot = await _ouvre(tester, [_j('Adam', 2), _j('Hugo', 1)]);
    await touche(tester, find.text('Enregistrer la composition'));
    expect(depot.noms.$1, startsWith('Les '));
    expect(depot.noms.$2, 'Les anciens');
  });

  testWidgets('sur le terrain, enregistrer dit ce qui manque', (tester) async {
    final semantique = tester.ensureSemantics();
    final depot = await _ouvre(tester, [_j('Adam', 2), _j('Hugo', 1)]);
    await touche(tester, find.text('Sur terrain'));
    await touche(tester, find.text('Enregistrer la composition'));
    expect(
      find.text('Place tous les titulaires sur le terrain.'),
      findsOneWidget,
    );
    expect(depot.papier, isEmpty);
    semantique.dispose();
  });

  testWidgets('un joueur voit que rien n’est en ligne', (tester) async {
    await _ouvre(tester, [_j('Adam', 2), _j('Hugo', 1)], coach: false);
    expect(
      find.text('Les compositions ne sont pas encore en ligne.'),
      findsOneWidget,
    );
    expect(find.text('Enregistrer la composition'), findsNothing);
  });

  test('le nom suit la couleur la plus proche', () {
    expect(nomParCouleur(const Color(0xFFE01020)), 'Les Rouges');
    expect(nomParCouleur(const Color(0xFFF4F4F4)), 'Les Blancs');
    expect(nomParCouleur(const Color(0xFF1040B0)), 'Les Bleus');
  });
}
