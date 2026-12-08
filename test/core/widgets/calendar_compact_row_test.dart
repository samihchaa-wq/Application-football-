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
    expect(tester.getSize(find.byType(Card)).height, lessThan(125));
  });

  testWidgets('sans adresse, la ligne ne réserve pas de place pour elle', (
    tester,
  ) async {
    await tester.pumpWidget(app(address: null));

    expect(find.textContaining('Fronton'), findsOneWidget); // le titre seul
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('la ligne d’actions apparaît sous l’adresse, sans être rognée', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(actions: const SizedBox(key: Key('actions'), height: 38)),
    );

    final actions = tester.getTopLeft(find.byKey(const Key('actions'))).dy;
    final address = tester
        .getBottomLeft(find.text('Complexe sportif, 14 rue du Stade, Fronton'))
        .dy;
    expect(actions, greaterThan(address));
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
