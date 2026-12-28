import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';

Future<void> _montre(WidgetTester t, Widget w, {double texte = 1}) =>
    t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(320, 700),
            textScaler: TextScaler.linear(texte),
          ),
          child: w,
        ),
      ),
    );

void main() {
  test('tout ce qui est partagé a la même allure', () {
    expect(AppTheme.surface, NuitTeinte.ardoise.fond);
    expect(AppTheme.displayFont, NuitTexte.police);
    expect(AppTheme.cardShadows, isEmpty);
    expect(AppTheme.light.textTheme.bodyLarge?.fontFamily, NuitTexte.police);
  });

  testWidgets('une question prend la boîte de la maquette', (t) async {
    const question = Scaffold(
      body: PfDialogue(
        title: Text('Supprimer ?'),
        content: Text('Pour de bon.'),
        actions: [Text('Annuler'), Text('Supprimer')],
      ),
    );
    await _montre(t, question);
    expect(find.byType(AlertDialog), findsNothing);
    for (final mot in ['Supprimer ?', 'Pour de bon.', 'Annuler', 'Supprimer']) {
      expect(find.text(mot), findsOneWidget);
    }
  });

  testWidgets('texte très agrandi : les deux boutons passent l’un sous l’autre',
      (t) async {
    const duo = Scaffold(body: NuitDuo(Text('Fermer'), Text('Enregistrer')));
    await _montre(t, duo);
    expect(t.getTopLeft(find.text('Fermer')).dy,
        t.getTopLeft(find.text('Enregistrer')).dy);
    await _montre(t, duo, texte: 1.6);
    expect(t.getTopLeft(find.text('Fermer')).dy,
        lessThan(t.getTopLeft(find.text('Enregistrer')).dy));
  });

  testWidgets('le mois : un jour hors limites ne se choisit pas', (t) async {
    DateTime? choisi;
    await _montre(
      t,
      Scaffold(
        body: SingleChildScrollView(
          child: NuitMois(
            titre: 'Premier jour',
            valeur: DateTime(2027, 2, 13),
            premier: DateTime(2027, 2, 10),
            dernier: DateTime(2027, 3, 5),
            surAnnule: () {},
            surChoix: (d) => choisi = d,
          ),
        ),
      ),
    );
    await t.tap(find.text('5'));
    await t.pump();
    await t.tap(find.textContaining('Choisir le'));
    expect(choisi, DateTime(2027, 2, 13));
    await t.tap(find.text('20'));
    await t.pump();
    await t.tap(find.textContaining('Choisir le'));
    expect(choisi, DateTime(2027, 2, 20));
  });

  testWidgets('le menu dit quel onglet est ouvert', (t) async {
    final touches = <int>[];
    await _montre(
      t,
      Scaffold(
        bottomNavigationBar: NuitMenu(choisi: 1, onChange: touches.add),
      ),
    );
    await t.tap(find.text('Stats'));
    expect(touches, [2]);
  });
}
