import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/ceremony_page.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_page.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_share_sheet.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_slides.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Le récap de l'année et la cérémonie du Ballon d'or, nouveau design.
class _Votes implements CeremonyRepository {
  final recus = <String, String>{};
  bool panne = false;

  @override
  Future<void> vote(String categorie, String joueur) async {
    if (panne) throw StateError('hors ligne');
    recus[categorie] = joueur;
  }

  @override
  Future<bool> claimBadge(String categorie) async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _alban = {'id': 'a', 'name': 'Alban'};
const _bruno = {'id': 'b', 'name': 'Bruno'};
const _moi = {'id': 'm', 'name': 'Karim', 'me': true};

CeremonyState _vote() => CeremonyState.fromJson({
      'enabled': true,
      'year': 2027,
      'phase': 'voting',
      'can_vote': true,
      'voters': 3,
      'electorate': 19,
      'categories': [
        for (final (k, l) in [('espoir', 'Révélation'), ('or', 'Ballon d’or')])
          {
            'key': k,
            'label': l,
            'hint': '',
            'candidates': [_alban, _bruno, _moi],
          },
      ],
    });

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'wrapped_music_muted': true});
    NouveauDesign.regle(actif: true);
  });
  tearDown(() => NouveauDesign.regle(actif: false));

  Future<void> ouvre(
    WidgetTester t,
    Widget page,
    List<Override> reglages, {
    Size taille = const Size(390, 844),
    double texte = 1,
  }) async {
    t.view
      ..physicalSize = taille
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          myArmoireProvider.overrideWith(
            (ref) async =>
                const Armoire(validated: [], inProgress: [], locked: []),
          ),
          ...reglages,
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(texte)),
            child: child!,
          ),
          home: page,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  List<Override> bilan(SeasonWrapped? b) => [
        mySeasonWrappedProvider.overrideWith((ref) async => b),
        wrappedPlayerNameProvider.overrideWithValue('Karim'),
        wrappedPlayerPhotoProvider.overrideWithValue(null),
      ];

  for (final (taille, texte) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(844, 390), 1.3),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets('le récap entier, sans débordement ($taille, texte × $texte)',
        (t) async {
      final b = demoSeasonWrapped('2027');
      await ouvre(
        t,
        const SeasonWrappedPage(),
        bilan(b),
        taille: taille,
        texte: texte,
      );
      final plan = wrappedSlidePlan(b, ClubRules.wrappedStatsMask);
      // Sous le titre, qui prend plusieurs lignes en très gros texte.
      final droite = Offset(taille.width / 2 + 20, taille.height * .8);
      for (final (i, k) in plan.indexed) {
        expect(
          find.text(wrappedSlideTitle(k, b).replaceAll(' · ', ', ')),
          findsWidgets,
        );
        expect(t.takeException(), isNull, reason: k.name);
        if (i < plan.length - 1) {
          await t.tapAt(droite);
          await t.pumpAndSettle();
        }
      }
      expect(find.text('Partager mon année'), findsOneWidget);
      expect(find.text('12 V, 4 N, 5 D'), findsOneWidget);
    });
  }

  testWidgets('le tiers gauche revient en arrière', (t) async {
    await ouvre(
      t,
      const SeasonWrappedPage(),
      bilan(demoSeasonWrapped('2027')),
    );
    await t.tapAt(const Offset(300, 400));
    await t.pumpAndSettle();
    expect(find.text('Matchs joués'), findsOneWidget);
    expect(find.text('3e sur 19'), findsOneWidget);
    await t.tapAt(const Offset(60, 400));
    await t.pumpAndSettle();
    expect(find.text('Ton année'), findsOneWidget);
  });

  testWidgets('l’aperçu annonce ses chiffres d’exemple sur chaque écran',
      (t) async {
    await ouvre(t, const SeasonWrappedPage(preview: true), [
      ...bilan(null),
      seasonWrappedStateProvider
          .overrideWith((ref) async => const SeasonWrappedState.unavailable()),
    ]);
    expect(find.text('Aperçu, chiffres d’exemple'), findsOneWidget);
    await t.tapAt(const Offset(300, 400));
    await t.pumpAndSettle();
    expect(find.text('Aperçu, chiffres d’exemple'), findsOneWidget);
  });

  testWidgets('pas encore de bilan', (t) async {
    await ouvre(t, const SeasonWrappedPage(), bilan(null));
    expect(find.text('Pas encore de bilan'), findsOneWidget);
  });

  testWidgets('l’image partagée tient toute seule', (t) async {
    await ouvre(
      t,
      Material(
        child: SingleChildScrollView(
          child: SeasonWrappedFullShareSheet(
            wrapped: demoSeasonWrapped('2027'),
            playerName: 'Karim',
          ),
        ),
      ),
      const [],
    );
    expect(find.text('Pourcentage de victoires'), findsOneWidget);
    expect(find.text('Karim'), findsOneWidget);
  });

  testWidgets('voter, se tromper, changer un vote puis revenir à la liste',
      (t) async {
    final votes = _Votes();
    await ouvre(t, const SeasonCeremonyPage(), [
      ceremonyStateProvider.overrideWith((ref) async => _vote()),
      ceremonyRepositoryProvider.overrideWithValue(votes),
    ]);
    expect(find.text('La cérémonie 2027'), findsOneWidget);
    await t.tap(find.text('Voter'));
    await t.pumpAndSettle();
    expect(find.text('Révélation'), findsOneWidget);

    // On ne vote pas pour soi, ni sans choisir.
    await t.tap(find.textContaining('Karim'), warnIfMissed: false);
    await t.pumpAndSettle();
    await t.tap(find.text('Valider'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(votes.recus, isEmpty);

    votes.panne = true;
    await t.tap(find.text('Bruno'));
    await t.pumpAndSettle();
    await t.tap(find.text('Valider'));
    await t.pumpAndSettle();
    expect(find.textContaining('pas pu être enregistré'), findsOneWidget);

    votes.panne = false;
    await t.tap(find.text('Valider'));
    await t.pumpAndSettle();
    expect(votes.recus, {'espoir': 'b'});
    await t.tap(find.text('Passer cette catégorie'));
    await t.pumpAndSettle();
    expect(find.text('Tu as voté !'), findsOneWidget);
    expect(find.text('4 votants sur 19'), findsOneWidget);
    expect(find.text('Pas de vote'), findsOneWidget);

    // Changer la première : retour direct à la liste, sans refaire la suite.
    await t.tap(find.text('Révélation'));
    await t.pumpAndSettle();
    await t.tap(find.text('Alban'));
    await t.pumpAndSettle();
    await t.tap(find.text('Valider'));
    await t.pumpAndSettle();
    expect(find.text('Tu as voté !'), findsOneWidget);
    expect(votes.recus, {'espoir': 'a'});
  });

  for (final (taille, texte) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 568), 2.0),
  ]) {
    testWidgets('le dévoilement ($taille, texte × $texte)', (t) async {
      await ouvre(
        t,
        const SeasonCeremonyPage(),
        [
          ceremonyRepositoryProvider.overrideWithValue(_Votes()),
          ceremonyStateProvider.overrideWith(
            (ref) async => CeremonyState(
              enabled: true,
              year: 2027,
              phase: 'closed',
              categories: _vote().categories,
            ),
          ),
          ceremonyResultsProvider.overrideWith(
            (ref) async => CeremonyResults.fromJson({
              'available': true,
              'year': 2027,
              'voters': 16,
              'results': [
                {
                  'key': 'or',
                  'label': 'Ballon d’or',
                  'badge': {'name': 'Ballon d’or', 'color': '#14161C'},
                  'podium': [
                    {..._moi, 'votes': 6, 'rank': 1},
                    {..._alban, 'votes': 6, 'rank': 1},
                    {..._bruno, 'votes': 1, 'rank': 3},
                  ],
                },
                {'key': 'rien', 'label': 'Personne', 'podium': const []},
              ],
            }),
          ),
        ],
        taille: taille,
        texte: texte,
      );
      await t.tap(find.text('Commencer'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Le vainqueur est…'), findsOneWidget);
      expect(find.text('Karim'), findsNothing);
      await t.tap(find.text('Dévoiler'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('6 votes'), findsNWidgets(2));
      expect(find.text('1 vote'), findsOneWidget);
      expect(find.text('Badge obtenu !'), findsOneWidget);
      await t.tap(find.text('Catégorie suivante'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.text('Dévoiler'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Aucun vote dans cette catégorie.'), findsOneWidget);
      expect(find.text('Terminer'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
