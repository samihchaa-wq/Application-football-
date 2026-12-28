import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/domain/club_event.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_feed_event_card.dart';
import 'package:petit_filet/features/matches/presentation/widgets/historical_match_card.dart';

/// Le calendrier range les anciens matchs d'après cette hauteur, sans les
/// construire : fausse d'un point, toute la liste se décale.
void main() {
  setUp(
    () => ClubIdentity.set(
      name: 'Étoile Sportive de Valbrume-Tilleuls',
      shortName: 'ESV',
    ),
  );
  tearDown(ClubIdentity.reset);

  HistoricalMatchResult match({
    String adversaire = 'FC Pont-Merlan',
    String? adresse,
    bool chez = true,
    bool heure = true,
    int nous = 3,
  }) =>
      HistoricalMatchResult(
        id: 'h',
        date: DateTime.utc(2026, 5, 17, 8),
        opponentName: adversaire,
        ownScore: nous,
        opponentScore: 1,
        isHome: chez,
        hasTime: heure,
        matchType: 'championnat',
        championshipRound: 22,
        address: adresse,
      );

  const longue = 'Stade municipal des Grands Peupliers, 12 bis chemin de la '
      'Vieille Rivière, bâtiment B';

  for (final largeur in [300.0, 340.0, 370.0, 740.0]) {
    for (final echelle in [1.0, 1.3, 1.6, 2.0]) {
      testWidgets('la hauteur annoncée est celle affichée ($largeur, $echelle)',
          (tester) async {
        tester.view
          ..physicalSize = const Size(900, 6000)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final textScaler = TextScaler.linear(echelle);
        final m = CalendarMesuresNuit(largeur: largeur, echelle: textScaler);
        late List<CalendarCarteNuit> cartes;
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: textScaler),
              child: Scaffold(
                body: Builder(
                  builder: (context) {
                    cartes = [
                      for (final h in [
                        match(),
                        match(adresse: 'Stade des Tilleuls'),
                        match(
                          adversaire: 'Olympique de Saint-Aubin-les-Tilleuls',
                          adresse: longue,
                          chez: false,
                          nous: 0,
                        ),
                        match(heure: false),
                      ])
                        HistoricalMatchCard(match: h).carte(context),
                      CalendarFeedEventCard(
                        isAdmin: true,
                        event: ClubEvent(
                          id: 'e',
                          seasonId: 's',
                          title: 'Repas du club et remise des trophées',
                          startsAt: DateTime.utc(2027, 1, 23, 18, 30),
                          location: longue,
                          createdBy: 'x',
                        ),
                      ).carte(),
                    ];
                    return SingleChildScrollView(
                      child: Column(
                        children: [
                          for (final c in cartes)
                            SizedBox(width: largeur, child: c),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        for (final (i, c) in cartes.indexed) {
          expect(
            tester.getSize(find.byWidget(c)).height,
            moreOrLessEquals(c.hauteur(m), epsilon: .01),
            reason: 'carte $i',
          );
        }
      });
    }
  }
}
