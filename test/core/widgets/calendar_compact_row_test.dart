import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/widgets/calendar_compact_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app({
    double textScale = 1,
    String title = 'Olympique Fronton',
    String? address = 'Complexe sportif, 14 rue du Stade, Fronton',
    VoidCallback? onAddressTap,
    String? score,
    Widget? trailing,
    Widget? actions,
  }) =>
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: SizedBox(
              width: 375,
              child: CalendarCompactRow(
                surface: CalendarCardPalette.friendlySurface,
                border: CalendarCardPalette.friendlyBorder,
                when: DateTime.utc(2026, 12, 12, 14),
                title: title,
                address: address,
                onAddressTap: onAddressTap,
                score: score,
                trailing: trailing,
                actions: actions,
              ),
            ),
          ),
        ),
      );

  // Le calendrier donne à ses vieux matchs la hauteur annoncée, sans les
  // construire : trop petite, elle couperait la carte.
  testWidgets('la hauteur annoncée est exactement celle de la carte', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 60000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const pencil = SizedBox.square(dimension: 40);
    CalendarCompactRow row({
      bool fixture = true,
      String title = 'Match entre nous',
      String? note,
      String? address,
      String? score,
      Widget? trailing,
      List<Widget>? dayActions,
      bool showTime = true,
    }) =>
        CalendarCompactRow(
          surface: CalendarCardPalette.friendlySurface,
          border: CalendarCardPalette.friendlyBorder,
          when: DateTime.utc(2026, 12, 12, 14),
          showTime: showTime,
          title: title,
          homeName: fixture ? 'Union Sportive de Saint-Gaudens' : null,
          awayName: fixture ? 'Fronton' : null,
          center: CalendarCompactRow.fixtureCenter('3 – 1', color: Colors.red),
          note: note,
          address: address,
          score: score,
          trailing: trailing,
          dayActions: dayActions,
        );
    const longAddress = 'Complexe sportif Jean-Bouin, terrain synthétique '
        'numéro 2, 14 rue du Stade, 31620 Fronton';
    final rows = [
      for (final address in [null, '  ', 'Fronton', longAddress]) ...[
        for (final note in [null, 'Amical', 'Championnat · J12 · Annulé']) ...[
          row(note: note, address: address),
          row(note: note, address: address, showTime: false),
          row(note: note, address: address, trailing: pencil),
          row(note: note, address: address, dayActions: [pencil]),
        ],
        for (final title in ['Repas', 'Tournoi de Noël des anciens du club'])
          for (final trailing in [null, pencil]) ...[
            row(
              fixture: false,
              title: title,
              address: address,
              trailing: trailing,
            ),
            row(
              fixture: false,
              title: title,
              address: address,
              trailing: trailing,
              // Police de test aux lettres carrées : un vrai « 3 – 1 » y
              // prendrait toute la largeur à côté du crayon.
              score: trailing == null ? '3–1' : '3',
              note: 'Annulé',
            ),
            row(
              fixture: false,
              title: title,
              address: address,
              trailing: trailing,
              dayActions: [pencil],
            ),
          ],
      ],
    ];
    for (final scale in [1.0, 1.1, 1.37, 1.6]) {
      for (final width in [288.0, 328.0, 361.5, 760.0]) {
        final expected = <double>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width,
                    child: Builder(
                      builder: (context) {
                        expected
                          ..clear()
                          ..addAll(
                            rows.map(
                              CalendarRowHeights(context, width: width).of,
                            ),
                          );
                        return Column(children: rows);
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        for (var i = 0; i < rows.length; i += 1) {
          expect(
            expected[i],
            closeTo(tester.getSize(find.byWidget(rows[i])).height, .01),
            reason: 'texte ×$scale, largeur $width, ligne $i : '
                '${rows[i].homeName ?? rows[i].title}, ${rows[i].note}, '
                '${rows[i].address}, crayon ${rows[i].trailing != null}',
          );
        }
      }
    }
  });

  testWidgets(
      'montre le jour dans une bulle, l’adversaire et l’adresse dans l’autre', (
    tester,
  ) async {
    await tester.pumpWidget(app(score: '3 – 1'));

    expect(find.text('12/12/26'), findsOneWidget);
    expect(find.text('SAM.'), findsOneWidget);
    expect(find.text('15:00'), findsOneWidget);
    expect(find.text('Olympique Fronton'), findsOneWidget);
    expect(find.text('Complexe sportif, 14 rue du Stade, Fronton'),
        findsOneWidget);
    expect(find.text('3 – 1'), findsOneWidget);
    // Beaucoup plus bas qu'une ancienne carte (environ 170 px).
    expect(tester.getSize(find.byType(Card)).height, lessThan(140));
  });

  testWidgets('sans adresse, la ligne ne réserve pas de place pour elle', (
    tester,
  ) async {
    await tester.pumpWidget(app(address: null));

    expect(find.textContaining('Fronton'), findsOneWidget); // le titre seul
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('l’adresse est dans sa bande, toujours sous les actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(actions: const SizedBox(key: Key('actions'), height: 38)),
    );

    final actions = tester.getBottomLeft(find.byKey(const Key('actions'))).dy;
    final address = tester
        .getTopLeft(find.text('Complexe sportif, 14 rue du Stade, Fronton'))
        .dy;
    expect(address, greaterThan(actions));
    expect(tester.takeException(), isNull);
  });

  testWidgets('un tap sur l’adresse déclenche son action', (tester) async {
    var taps = 0;
    await tester.pumpWidget(app(onAddressTap: () => taps++));

    await tester.tap(find.text('Complexe sportif, 14 rue du Stade, Fronton'));
    expect(taps, 1);
  });

  testWidgets('un nom très long ou un texte agrandi ne débordent pas', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        textScale: 2,
        title: 'Racing Club Toulouse Métropole Saint-Agne',
        score: '3-1',
        trailing: const SizedBox(width: 86, height: 40),
      ),
    );

    // Un débordement ferait échouer le test (erreur de mise en page).
    expect(tester.takeException(), isNull);
  });
}
