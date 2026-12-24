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
  tearDown(() => NouveauDesign.regle(actif: false));

  test('éteint par défaut : couleurs et police ne changent pas', () {
    NouveauDesign.regle(actif: false);
    expect(NouveauDesign.actif, isFalse);
    expect(AppTheme.surface, const Color(0xFF141A22));
    expect(AppTheme.surfaceHigh, const Color(0xFF1F2733));
    expect(AppTheme.textFaint, const Color(0xFF93A0AD));
    expect(AppTheme.displayFont, 'Oswald');
    expect(AppTheme.radiusMd, 18);
    expect(AppTheme.cardShadows, isNotEmpty);
  });

  test('allumé : tout ce qui est partagé prend la nouvelle allure', () {
    NouveauDesign.regle(actif: true);
    expect(AppTheme.surface, NuitTeinte.ardoise.fond);
    expect(AppTheme.displayFont, NuitTexte.police);
    expect(AppTheme.cardShadows, isEmpty);
    expect(AppTheme.light.textTheme.bodyLarge?.fontFamily, NuitTexte.police);
  });

  testWidgets('une question garde le même appel dans les deux dessins',
      (t) async {
    const question = Scaffold(
      body: PfDialogue(
        title: Text('Supprimer ?'),
        content: Text('Pour de bon.'),
        actions: [Text('Annuler'), Text('Supprimer')],
      ),
    );
    NouveauDesign.regle(actif: false);
    await _montre(t, question);
    expect(find.byType(AlertDialog), findsOneWidget);
    // L'appli entière repart de zéro quand l'interrupteur bouge.
    await t.pumpWidget(const SizedBox());
    NouveauDesign.regle(actif: true);
    await _montre(t, question);
    expect(find.byType(AlertDialog), findsNothing);
    for (final mot in ['Supprimer ?', 'Pour de bon.', 'Annuler', 'Supprimer']) {
      expect(find.text(mot), findsOneWidget);
    }
  });

  testWidgets('texte très agrandi : les deux boutons passent l’un sous l’autre',
      (t) async {
    NouveauDesign.regle(actif: true);
    const duo = Scaffold(body: NuitDuo(Text('Fermer'), Text('Enregistrer')));
    await _montre(t, duo);
    expect(t.getTopLeft(find.text('Fermer')).dy,
        t.getTopLeft(find.text('Enregistrer')).dy);
    await _montre(t, duo, texte: 1.6);
    expect(t.getTopLeft(find.text('Fermer')).dy,
        lessThan(t.getTopLeft(find.text('Enregistrer')).dy));
  });

  testWidgets('le mois : un jour hors limites ne se choisit pas', (t) async {
    NouveauDesign.regle(actif: true);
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
    NouveauDesign.regle(actif: true);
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
