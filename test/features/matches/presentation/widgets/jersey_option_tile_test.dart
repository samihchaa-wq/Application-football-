import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/widgets/jersey_option_tile.dart';
import 'package:petit_filet/features/matches/presentation/widgets/kit_jersey.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    ClubKits.reset();
    ClubKits.setFromJson([
      {
        'slot': 'france',
        'label': 'Rouge A',
        'body': '#2255CC',
        'trim': '#FFFF00',
        'goalkeeper_body': '#138450',
        'goalkeeper_trim': '#FFFFFF',
        'enabled': true,
      },
      {
        'slot': 'orange',
        'label': 'Ext A',
        'body': '#FFFFFF',
        'trim': '#CC2020',
        'goalkeeper_body': '#F0A100',
        'goalkeeper_trim': '#FFFFFF',
        'enabled': true,
      },
    ]);
  });
  tearDown(ClubKits.reset);

  Future<void> showPicker(
    WidgetTester tester, {
    required JerseyOption? selected,
    ValueChanged<JerseyOption?>? onChanged,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: JerseyOptionPicker(
                selected: selected,
                onChanged: onChanged,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('lecteur d’écran : nom lu une fois, maillot choisi annoncé',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await showPicker(tester, selected: JerseyOption.orange, onChanged: (_) {});

    Matcher tile(String name, {required bool selected}) => matchesSemantics(
          label: name,
          isButton: true,
          hasSelectedState: true,
          isSelected: selected,
          hasTapAction: true,
        );
    expect(
        tester.getSemantics(find.text('Ext A')), tile('Ext A', selected: true));
    expect(tester.getSemantics(find.text('Rouge A')),
        tile('Rouge A', selected: false));
    semantics.dispose();
  });

  testWidgets('un seul maillot joueur par tenue, aucun maillot gardien', (
    tester,
  ) async {
    await showPicker(tester, selected: JerseyOption.orange, onChanged: (_) {});

    expect(find.byType(KitJersey), findsNWidgets(2));
    expect(
      tester
          .widgetList<KitJersey>(find.byType(KitJersey))
          .every((jersey) => !jersey.isGoalkeeper),
      isTrue,
    );
    expect(find.text('Rouge A'), findsOneWidget);
    expect(find.text('Ext A'), findsOneWidget);
  });

  testWidgets('le maillot sélectionné a un cadre, sans coche', (tester) async {
    await showPicker(tester, selected: JerseyOption.orange, onChanged: (_) {});

    bool cadre(String nom) => tester
        .widgetList<Container>(
          find.ancestor(of: find.text(nom), matching: find.byType(Container)),
        )
        .any((c) => c.foregroundDecoration != null);
    expect(cadre('Ext A'), isTrue);
    expect(cadre('Rouge A'), isFalse);
    expect(find.byIcon(NuitIcones.check), findsNothing);
  });

  testWidgets('la sélection et la désélection restent inchangées', (
    tester,
  ) async {
    JerseyOption? chosen;
    await showPicker(
      tester,
      selected: JerseyOption.orange,
      onChanged: (value) => chosen = value,
    );

    await tester.tap(find.text('Rouge A'));
    expect(chosen, JerseyOption.france);

    await tester.tap(find.text('Ext A'));
    expect(chosen, isNull);
  });
}
