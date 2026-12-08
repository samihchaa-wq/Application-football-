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
                date: 'Sam. 12 déc. • 15:00',
                title: title,
                address: address,
                onAddressTap: onAddressTap,
                score: score,
                trailing: trailing,
              ),
            ),
          ),
        ),
      );

  testWidgets('montre la date, l’adversaire et l’adresse sur une ligne serrée',
      (
    tester,
  ) async {
    await tester.pumpWidget(app(score: '3 – 1'));

    expect(find.text('Sam. 12 déc. • 15:00'), findsOneWidget);
    expect(find.text('Olympique Fronton'), findsOneWidget);
    expect(find.text('Complexe sportif, 14 rue du Stade, Fronton'),
        findsOneWidget);
    expect(find.text('3 – 1'), findsOneWidget);
    // Beaucoup plus bas qu'une ancienne carte (environ 170 px).
    expect(tester.getSize(find.byType(Card)).height, lessThan(80));
  });

  testWidgets('sans adresse, la ligne ne réserve pas de place pour elle', (
    tester,
  ) async {
    await tester.pumpWidget(app(address: null));

    expect(find.textContaining('Fronton'), findsOneWidget); // le titre seul
    expect(find.byType(InkWell), findsNothing);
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
        score: '3 – 1',
        trailing: const SizedBox(width: 86, height: 40),
      ),
    );

    // Un débordement ferait échouer le test (erreur de mise en page).
    expect(tester.takeException(), isNull);
  });
}
