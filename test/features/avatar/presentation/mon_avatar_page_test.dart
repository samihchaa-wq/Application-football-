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
  Future<_Depot> ouvre(
    WidgetTester tester, {
    Size ecran = const Size(390, 844),
    double texte = 1,
  }) async {
    tester.view
      ..physicalSize = ecran
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = texte;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final depot = _Depot();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          avatarRepositoryProvider.overrideWithValue(depot),
          monNiveauProvider.overrideWith((ref) async => 2),
        ],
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

  Future<void> touche(WidgetTester tester, String nom) async {
    final choix = find.text(nom).first;
    await tester.ensureVisible(choix);
    await tester.pumpAndSettle();
    await tester.tap(choix);
    await tester.pumpAndSettle();
  }

  testWidgets('on choisit, on enregistre', (tester) async {
    final depot = await ouvre(tester);
    await touche(tester, 'Enregistrer mon avatar');
    expect(depot.garde_, isNull, reason: 'rien n’a changé');

    await touche(tester, 'Cheveux');
    await touche(tester, 'Afro');
    await touche(tester, 'Enregistrer mon avatar');
    expect(depot.garde_, Avatar.base.avec(TraitAvatar.coupe, 13));
    expect(find.text('ouvre'), findsOneWidget);
  });

  testWidgets('partir sans enregistrer demande confirmation', (tester) async {
    final depot = await ouvre(tester);
    await touche(tester, 'Barbe');
    await touche(tester, 'Moustache');
    await tester.tap(find.bySemanticsLabel('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans enregistrer ?'), findsOneWidget);
    await touche(tester, 'Rester');
    expect(find.text('Mon avatar'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Retour'));
    await tester.pumpAndSettle();
    await touche(tester, 'Quitter');
    expect(find.text('ouvre'), findsOneWidget);
    expect(depot.garde_, isNull);
  });

  testWidgets('la silhouette reste en changeant de coupe', (tester) async {
    final depot = await ouvre(tester);
    expect(
        find.bySemanticsLabel('Ton avatar en pied, il jongle'), findsOneWidget);
    for (final (trait, fin) in [
      (TraitAvatar.taille, true),
      (TraitAvatar.corpulence, false),
      (TraitAvatar.epaules, true),
    ]) {
      final choix = find.byType(Slider).at(trait.index - 20);
      await tester.ensureVisible(choix);
      final rect = tester.getRect(choix);
      final point = fin
          ? rect.centerRight - const Offset(20, 0)
          : rect.centerLeft + const Offset(20, 0);
      await tester.tapAt(point);
      await tester.pumpAndSettle();
    }
    await touche(tester, 'Cheveux');
    expect(find.bySemanticsLabel('Ton avatar'), findsOneWidget);
    await touche(tester, 'Afro');
    await touche(tester, 'Corps');
    expect(find.text('Très grande'), findsOneWidget);
    expect(find.text('Très fine'), findsOneWidget);
    expect(find.text('Larges'), findsOneWidget);
    await touche(tester, 'Enregistrer mon avatar');
    expect(
      depot.garde_,
      Avatar.base
          .avec(TraitAvatar.coupe, 13)
          .avec(TraitAvatar.taille, 4)
          .avec(TraitAvatar.corpulence, 0)
          .avec(TraitAvatar.epaules, 2),
    );
  });

  testWidgets('on combine deux traits sans changer le reste', (tester) async {
    final depot = await ouvre(tester);
    for (final nom in ['Visage', 'Yeux', 'Ronds', 'Lunettes', 'Carrées']) {
      await touche(tester, nom);
    }
    await touche(tester, 'Enregistrer mon avatar');
    expect(
      depot.garde_,
      Avatar.base.avec(TraitAvatar.yeux, 1).avec(TraitAvatar.lunettes, 2),
    );
  });

  testWidgets('on ne règle que ce qu’on porte', (tester) async {
    final depot = await ouvre(tester);
    await touche(tester, 'Barbe');
    expect(find.text('Couleur'), findsNothing);
    await touche(tester, 'Moustache');
    await touche(tester, 'Couleur');
    await touche(tester, 'Roux');

    // Une coupe longue garde ses côtés ; revenir à une courte les rend.
    await touche(tester, 'Cheveux');
    await touche(tester, 'Côtés');
    await touche(tester, 'À blanc');
    await touche(tester, 'Coupe');
    await touche(tester, 'Long');
    expect(find.text('Côtés'), findsNothing);
    await touche(tester, 'Crop');
    expect(find.text('Côtés'), findsOneWidget);
    await touche(tester, 'Enregistrer mon avatar');
    expect(
      depot.garde_,
      Avatar.base
          .avec(TraitAvatar.barbe, 9)
          .avec(TraitAvatar.barbeCouleur, 7)
          .avec(TraitAvatar.cotes, 3)
          .avec(TraitAvatar.coupe, 7),
    );
  });

  testWidgets('petit écran et grand texte : rien ne déborde', (tester) async {
    await ouvre(tester, ecran: const Size(320, 568), texte: 1.6);
    for (final nom in [
      'Visage',
      'Forme',
      'Yeux',
      'Sourcils',
      'Nez',
      'Bouche',
      'Oreilles',
      'Marques',
      'Cheveux',
      'Couleur',
      'Côtés',
      'Bandeau',
      'Barbe',
      'Lunettes',
    ]) {
      await touche(tester, nom);
      expect(tester.takeException(), isNull, reason: nom);
    }
  });
}
