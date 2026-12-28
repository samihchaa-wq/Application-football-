import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

void main() {
  setUp(() => NouveauDesign.regle(actif: true));
  tearDown(() => NouveauDesign.regle(actif: false));

  Future<void> taille(WidgetTester tester, double l, [double h = 800]) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(l, h);
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
  }

  test('la place décide, jamais l’appareil', () {
    for (final (l, h, grande) in [
      (390.0, 844.0, false),
      (699.0, 900.0, false),
      (700.0, 500.0, true),
      // Un téléphone couché : large, mais trop bas.
      (932.0, 430.0, false),
      (1280.0, 800.0, true),
    ]) {
      expect(NuitPlace.grande(Size(l, h)), grande, reason: '$l × $h');
    }
    NouveauDesign.regle(actif: false);
    expect(NuitPlace.grande(const Size(1280, 800)), isFalse);
  });

  group('une page', () {
    Widget page([List<Widget>? enfants]) => MaterialApp(
          home: NuitPage(
            titre: 'Page',
            retour: false,
            bas: NuitBouton.rouge('Ajouter', onTap: () {}),
            enfants: enfants ??
                [
                  const Text('un'),
                  const ADroite(child: Text('deux')),
                  const Text('trois'),
                ],
          ),
        );

    testWidgets('téléphone, debout ou couché : tout reste dans l’ordre',
        (tester) async {
      for (final (l, h) in [(390.0, 844.0), (932.0, 430.0)]) {
        await taille(tester, l, h);
        await tester.pumpWidget(page());
        final haut = [
          for (final mot in ['un', 'deux', 'trois', 'Ajouter'])
            tester.getTopLeft(find.text(mot)).dy,
        ];
        expect(haut, orderedEquals([...haut]..sort()), reason: '$l');
        expect(
          tester.getTopLeft(find.text('deux')).dx,
          tester.getTopLeft(find.text('un')).dx,
        );
      }
    });

    testWidgets('grand écran : à droite, avec le bouton dessous',
        (tester) async {
      await taille(tester, 1280);
      await tester.pumpWidget(page());
      final un = tester.getTopLeft(find.text('un'));
      final deux = tester.getTopLeft(find.text('deux'));
      expect(deux.dy, un.dy);
      expect(deux.dx, greaterThan(un.dx + 400));
      expect(tester.getTopLeft(find.text('Ajouter')).dx, greaterThan(deux.dx));
      expect(
        tester.getTopLeft(find.text('trois')).dy,
        lessThan(tester.getTopLeft(find.text('Ajouter')).dy + 60),
      );
    });

    testWidgets('la molette fait défiler depuis les côtés', (tester) async {
      await taille(tester, 1280);
      await tester.pumpWidget(
        page([
          for (var i = 0; i < 60; i++) SizedBox(height: 50, child: Text('$i'))
        ]),
      );
      final avant = tester.getTopLeft(find.text('3')).dy;
      final souris = TestPointer(1, PointerDeviceKind.mouse)
        ..hover(const Offset(40, 400));
      await tester.sendEventToBinding(souris.scroll(const Offset(0, 100)));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('3')).dy, avant - 100);
    });

    testWidgets(
        'une feuille : en bas du téléphone, au milieu sinon, et Échap '
        'la ferme', (tester) async {
      for (final (l, milieu) in [(390.0, false), (1280.0, true)]) {
        await taille(tester, l);
        late BuildContext ici;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                ici = context;
                return const SizedBox.expand();
              },
            ),
          ),
        );
        nuitFeuille<void>(
          ici,
          titre: 'Feuille',
          contenu: (_) => const Text('dedans'),
        );
        await tester.pumpAndSettle();
        final y = tester.getCenter(find.text('dedans')).dy;
        expect(y, milieu ? inInclusiveRange(300, 500) : greaterThan(600));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('dedans'), findsNothing, reason: '$l');
      }
    });
  });

  group('deux pans', () {
    Widget page() => MaterialApp(
          home: Builder(
            builder: (context) => DeuxPansNuit(
              deux: NuitPlace.deuxPour(context),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      children: const [
                        Text('Carte du match'),
                        PanDroit(child: _Compte()),
                      ],
                    ),
                  ),
                  const Text('Enregistrer'),
                ],
              ),
            ),
          ),
        );

    testWidgets('le terrain passe à droite, puis revient, sans rien perdre',
        (tester) async {
      await taille(tester, 1100);
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      final x = tester.getTopLeft(find.byType(_Compte)).dx;
      expect(x, greaterThan(400));
      await tester.tap(find.byType(_Compte));
      await tester.pumpAndSettle();
      expect(find.text('compte 1'), findsOneWidget);

      for (final l in [800.0, 390.0, 1100.0, 390.0, 1100.0]) {
        await taille(tester, l);
        expect(tester.takeException(), isNull, reason: '$l');
        expect(find.text('compte 1'), findsOneWidget, reason: '$l');
        expect(
          tester.getTopLeft(find.byType(_Compte)).dx,
          l < NuitPlace.deuxColonnes ? 0 : x,
          reason: '$l',
        );
      }
    });
  });
}

class _Compte extends StatefulWidget {
  const _Compte();

  @override
  State<_Compte> createState() => _CompteState();
}

class _CompteState extends State<_Compte> {
  int _n = 0;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => setState(() => _n++),
        child: SizedBox(width: double.infinity, child: Text('compte $_n')),
      );
}
