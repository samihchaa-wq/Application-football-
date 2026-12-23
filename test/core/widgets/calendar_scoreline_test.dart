import 'package:petit_filet/core/widgets/calendar_scoreline.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MatchModel finished({required String opponent, bool isHome = true}) =>
      MatchModel(
        id: 'match',
        seasonId: 'season',
        opponentId: 'opponent',
        kickoffAt: DateTime.utc(2026, 6, 15, 18, 45),
        isHome: isHome,
        plannedDurationMinutes: 90,
        status: 'termine',
        ownScore: 3,
        opponentScore: 4,
        opponentName: opponent,
        matchType: 'championnat',
      );

  /// Carte de match bâtie avec les mêmes briques que « Par mois » :
  /// bandeau date, affiche, adresse.
  Widget scorelineCard(MatchModel match, {Widget? adminActions}) {
    final opponent = match.opponentName ?? 'Adversaire';
    final homeName = match.isHome ? ClubIdentity.name : opponent;
    final awayName = match.isHome ? opponent : ClubIdentity.name;
    final address = match.address?.trim();
    return Card(
      color: CalendarCardPalette.matchSurface(match.matchType),
      clipBehavior: Clip.antiAlias,
      child: CalendarCardActionsOverlay(
        actions: adminActions,
        child: CalendarCardSections(
          header: CalendarDateLine(
            kickoffAt: match.kickoffAt,
            label: match.calendarTypeLabel,
            endInset:
                adminActions != null ? CalendarCardActionsOverlay.dateInset : 0,
          ),
          body: CalendarScoreline(
            homeName: homeName,
            awayName: awayName,
            ownIsHome: match.isHome,
            homeScore: match.isHome ? match.ownScore : match.opponentScore,
            awayScore: match.isHome ? match.opponentScore : match.ownScore,
            finished: match.isFinished,
          ),
          footer: address != null && address.isNotEmpty
              ? CalendarAddressLine(address)
              : null,
        ),
      ),
    );
  }

  Future<void> pumpCard(
    WidgetTester tester,
    MatchModel match, {
    Widget? adminActions,
  }) async {
    await tester.binding.setSurfaceSize(const Size(375, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: scorelineCard(match, adminActions: adminActions),
          ),
        ),
      ),
    );
  }

  testWidgets('le score est centré dans la largeur de la carte', (
    tester,
  ) async {
    await pumpCard(
      tester,
      finished(opponent: 'AS Clinique Pasteur'),
      adminActions: IconButton(
        onPressed: () {},
        icon: const Icon(Icons.edit_outlined),
      ),
    );

    final card = tester.getRect(find.byType(Card));
    final score = tester.getRect(find.text('3 – 4'));
    expect(score.center.dx, moreOrLessEquals(card.center.dx, epsilon: 0.5));
  });

  testWidgets('seule AS Grinta porte son écusson', (tester) async {
    await pumpCard(tester, finished(opponent: 'FC Booster', isHome: false));

    // L'écusson est décodé à sa taille d'affichage : l'image d'origine est
    // alors enveloppée dans un ResizeImage.
    ImageProvider<Object> source(ImageProvider<Object> image) =>
        image is ResizeImage ? image.imageProvider : image;
    final crests = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          source(widget.image) is AssetImage &&
          (source(widget.image) as AssetImage).assetName ==
              CalendarScoreline.crestAsset,
    );
    expect(crests, findsOneWidget);
    // Grinta joue à l'extérieur : son écusson est à droite du score.
    expect(
      tester.getCenter(crests).dx,
      greaterThan(tester.getCenter(find.text('4 – 3')).dx),
    );
  });

  testWidgets('un nom trop long passe à la ligne sans changer de taille', (
    tester,
  ) async {
    const longName = 'Racing Club Toulouse Métropole Saint-Agne';
    await pumpCard(tester, finished(opponent: longName));

    final teamName = find.byWidgetPredicate(
      (widget) => widget is Text && widget.semanticsLabel == longName,
    );
    final text = tester.widget<Text>(teamName);
    expect(text.style?.fontSize, CalendarTeamName.regularSize);
    expect(text.maxLines, greaterThan(1));
    // Le nom est découpé en plusieurs lignes entre les mots.
    expect(text.data, contains('\n'));
    expect(text.data!.replaceAll('\n', ' '), longName);
  });

  testWidgets('chaque nom est centré dans sa moitié de carte', (
    tester,
  ) async {
    await pumpCard(tester, finished(opponent: 'FCB'));
    // Carte assez large pour réserver, en miroir de l'écusson, la place qui
    // garde « AS Grinta » au centre de sa moitié.
    await tester.binding.setSurfaceSize(const Size(900, 400));
    await tester.pump();

    for (final name in ['AS Grinta', 'FCB']) {
      final text = find.byWidgetPredicate(
        (widget) => widget is Text && widget.semanticsLabel == name,
      );
      final half = find.ancestor(of: text, matching: find.byType(Expanded));
      expect(
        tester.getCenter(text).dx,
        moreOrLessEquals(tester.getCenter(half.first).dx, epsilon: 0.5),
        reason: name,
      );
    }
  });

  testWidgets('même espace entre le bord et la date / l’adresse', (
    tester,
  ) async {
    const address = 'INP - 223 Rue des Arts - 31670 - Labège';
    await tester.binding.setSurfaceSize(const Size(375, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: scorelineCard(
              MatchModel(
                id: 'match',
                seasonId: 'season',
                opponentId: 'opponent',
                kickoffAt: DateTime.utc(2026, 6, 15, 18, 45),
                isHome: true,
                plannedDurationMinutes: 90,
                status: 'termine',
                ownScore: 1,
                opponentScore: 0,
                opponentName: 'FCB',
                matchType: 'amical',
                address: address,
              ),
            ),
          ),
        ),
      ),
    );

    final sections = tester.getRect(find.byType(CalendarCardSections));
    final date = tester.getRect(find.textContaining('• Amical'));
    final place = tester.getRect(find.text(address));
    expect(
      date.top - sections.top,
      moreOrLessEquals(sections.bottom - place.bottom, epsilon: 0.5),
    );
  });

  group('balancedLines', () {
    // Largeur fictive : un caractère = 1.
    double width(String line) => line.length.toDouble();

    test('un nom qui tient reste sur une ligne', () {
      expect(CalendarTeamName.balancedLines('AS Grinta', width, 20), [
        'AS Grinta',
      ]);
    });

    test('un mot court final ne reste pas seul', () {
      expect(
        CalendarTeamName.balancedLines('TOAC Foot Loisir 2', width, 16),
        ['TOAC Foot', 'Loisir 2'],
      );
      expect(
        CalendarTeamName.balancedLines('Rouffiac Tolosan FC', width, 16),
        ['Rouffiac', 'Tolosan FC'],
      );
    });

    test('le plus petit nombre de lignes, le plus équilibré possible', () {
      expect(
        CalendarTeamName.balancedLines(
          'Amicale Olympique Cornebarrieu',
          width,
          13,
        ),
        ['Amicale', 'Olympique', 'Cornebarrieu'],
      );
    });

    test('un nom composé trop large se coupe après son trait d’union', () {
      expect(
        CalendarTeamName.balancedLines('Union de Saint-Orens-Nord', width, 10),
        ['Union', 'de Saint-', 'Orens-Nord'],
      );
      // Il reste entier dès qu'il tient sur une ligne.
      expect(
        CalendarTeamName.balancedLines('ES Lombez-Samatan', width, 14),
        ['ES', 'Lombez-Samatan'],
      );
    });

    test('un mot trop long à lui seul est laissé au retour automatique', () {
      expect(CalendarTeamName.balancedLines('Supercalifragilistic', width, 8), [
        'Supercalifragilistic',
      ]);
      // Avec d'autres mots, la coupure reste la plus équilibrée possible.
      expect(
        CalendarTeamName.balancedLines('FC Supercalifragilistic', width, 8),
        ['FC', 'Supercalifragilistic'],
      );
    });
  });
}
