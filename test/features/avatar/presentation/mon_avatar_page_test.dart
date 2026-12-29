import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/presentation/mon_avatar_page.dart';

class _Depot implements AvatarRepository {
  Avatar? garde_;

  @override
  Future<void> garde(Avatar a) async => garde_ = a;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<_Depot> ouvre(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final depot = _Depot();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [avatarRepositoryProvider.overrideWithValue(depot)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const MonAvatarPage(
                      depart: Avatar.base,
                      gardien: false,
                    ),
                  ),
                ),
                child: const Text('ouvre'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvre'));
    await tester.pumpAndSettle();
    return depot;
  }

  testWidgets('on choisit, on enregistre', (tester) async {
    final depot = await ouvre(tester);
    await tester.tap(find.text('Enregistrer mon avatar'));
    await tester.pumpAndSettle();
    expect(depot.garde_, isNull, reason: 'rien n’a changé');

    await tester.tap(find.text('Coupe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Afro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer mon avatar'));
    await tester.pumpAndSettle();
    expect(depot.garde_, const Avatar(coupe: 5));
    expect(find.text('ouvre'), findsOneWidget);
  });

  testWidgets('partir sans enregistrer demande confirmation', (tester) async {
    final depot = await ouvre(tester);
    await tester.tap(find.text('Barbe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Moustache'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans enregistrer ?'), findsOneWidget);
    await tester.tap(find.text('Rester'));
    await tester.pumpAndSettle();
    expect(find.text('Mon avatar'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitter'));
    await tester.pumpAndSettle();
    expect(find.text('ouvre'), findsOneWidget);
    expect(depot.garde_, isNull);
  });

  testWidgets('la silhouette reste en changeant de coupe', (tester) async {
    final depot = await ouvre(tester);
    expect(
        find.bySemanticsLabel('Ton avatar en pied, il jongle'), findsOneWidget);
    for (final (nom, fin) in [
      ('Taille', true),
      ('Corpulence', false),
      ('Épaules', true),
    ]) {
      final choix = find.byKey(ValueKey(nom));
      await tester.ensureVisible(choix);
      final rect = tester.getRect(choix);
      final point = fin
          ? rect.centerRight - const Offset(20, 0)
          : rect.centerLeft + const Offset(20, 0);
      await tester.tapAt(point);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Coupe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Afro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Corps'));
    await tester.pumpAndSettle();
    expect(find.text('Très grande'), findsOneWidget);
    expect(find.text('Très fine'), findsOneWidget);
    expect(find.text('Larges'), findsOneWidget);
    await tester.tap(find.text('Enregistrer mon avatar'));
    await tester.pumpAndSettle();
    expect(
      depot.garde_,
      const Avatar(coupe: 5, taille: 4, corpulence: 0, epaules: 2),
    );
  });

  testWidgets('on combine deux traits sans changer le reste', (tester) async {
    final depot = await ouvre(tester);
    for (final nom in ['Visage', 'Ronds', 'Lunettes', 'Carrées']) {
      final choix = find.text(nom);
      await tester.ensureVisible(choix);
      await tester.tap(choix);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Enregistrer mon avatar'));
    await tester.pumpAndSettle();
    expect(
      depot.garde_,
      Avatar.fromJson(const {
        'traits': [1, 0, 0, 0, 0, 0, 2],
      }),
    );
  });
}
