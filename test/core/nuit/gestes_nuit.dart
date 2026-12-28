import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';

/// Le bouton qui porte [texte].
Finder bouton(String texte) => find.widgetWithText(NuitBouton, texte);

/// Le bouton répond-il au doigt ?
bool repond(WidgetTester t, Finder bouton) {
  final b = t.widget<NuitBouton>(bouton);
  return b.onTap != null && !b.occupe;
}

/// La case à remplir appelée [nom].
Finder champ(String nom) => find.descendant(
      of: find.byWidgetPredicate((w) => w is NuitChamp && w.nom == nom),
      matching: find.byType(TextField),
    );

/// Ce qui est écrit dans la case [nom].
String ecrit(WidgetTester t, String nom) =>
    t.widget<TextField>(champ(nom)).controller!.text;

/// La vraie écriture de l'appli : celle des essais est deux fois plus large.
Future<void> vraiePolice(WidgetTester t) => t.runAsync(() async {
      final octets =
          File('assets/fonts/SofiaSansCondensed-Regular.ttf').readAsBytesSync();
      await (FontLoader('SofiaSansCondensed')
            ..addFont(Future.value(ByteData.view(octets.buffer))))
          .load();
    });

/// La ligne qui ouvre une liste ou une feuille, appelée [nom].
Finder choix(String nom) =>
    find.byWidgetPredicate((w) => w is NuitChoix && w.nom == nom);

/// Choisit [equipe] dans « Contre qui ? ». Une équipe inconnue est ajoutée.
Future<void> choisitAdversaire(WidgetTester t, String equipe) async {
  await t.ensureVisible(choix('Adversaire'));
  await t.pumpAndSettle();
  await t.tap(choix('Adversaire'));
  await t.pumpAndSettle();
  await t.enterText(
    find.descendant(
      of: find.byKey(const Key('nuit-liste-recherche')),
      matching: find.byType(TextField),
      matchRoot: true,
    ),
    equipe,
  );
  await t.pumpAndSettle();
  final neuf = find.byKey(const Key('nuit-liste-ajouter'));
  await t.tap(
    neuf.evaluate().isEmpty ? find.widgetWithText(InkWell, equipe) : neuf,
  );
  await t.pumpAndSettle();
}

/// Le compteur appelé [nom], avec ses boutons « Moins » et « Plus ».
Finder compteur(String nom) =>
    find.byWidgetPredicate((w) => w is NuitCompteur && w.nom == nom);

Finder plus(Finder compteur) => find.descendant(
      of: compteur,
      matching: find.byIcon(NuitIcones.plus),
    );

/// Un texte qui contient [mots], quels que soient ses espaces et ses retours.
Finder dit(String mots) => find.byWidgetPredicate(
      (w) =>
          w is Text &&
          (w.data ?? w.textSpan!.toPlainText())
              .replaceAll(RegExp(r'\s+'), ' ')
              .contains(mots),
    );
