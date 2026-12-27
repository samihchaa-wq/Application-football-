// L'onglet Effectif d'un match, vu par un responsable et par un joueur, avec
// les données de la maquette (docs/refonte/valides/2-fiche-match.html).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';

import 'accueil_outils.dart';
import 'effectif_outils.dart';
import 'photo_outils.dart';

const _convoques = [
  'Franck',
  'Samba',
  'Thomas Ra.',
  'Margaux',
  'Thomas Pe.',
  'Aurélien',
  'Tiago',
  'Gaël',
  'Corentin',
  'Baptiste',
  'Rayan',
  'Driss',
  'Pierre-Emmanuel',
  'Nassim',
];
const _absents = ['Hugo', 'Moussa', 'Élodie'];
const _sansReponse = ['Yanis', 'Quentin', 'Abdoulaye', 'Sofiane'];

UnEffectif _habituel() => UnEffectif(
      convoques: _convoques,
      absents: _absents,
      sansReponse: _sansReponse,
      coach: 'Franck',
      relances: const {'Yanis': 1, 'Sofiane': 2},
    );

void main() {
  final match = ClubTime.fromWallClock(DateTime(2027, 1, 10, 10));

  /// L'onglet Effectif du match du 10 janvier. [commence] : il a commencé.
  Future<void> ouvre(
    WidgetTester t,
    UnEffectif effectif, {
    bool admin = true,
    bool commence = false,
  }) async {
    onEst(
      commence
          ? match.add(const Duration(minutes: 12))
          : ClubTime.fromWallClock(DateTime(2027, 1, 5, 12)),
    );
    telephone(t);
    effectif
      ..quand = match
      ..autre = 'AS Montcornu';
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      appli(
        const SizedBox(),
        reglages: reglagesAccueil(
          ListeDesMatchs([
            unMatch(
              'm',
              match.difference(ServerClock.now()),
              'AS Montcornu',
              journee: 12,
            ),
          ]),
          repond: true,
          meteo: false,
          effectif: effectif,
          admin: admin,
        ),
        routeur: pageDuMatch('m', 'effectif'),
      ),
    );
    await attends(t);
  }

  /// La case noire ou rouge d'une commande du haut.
  Rect commande(WidgetTester t, String mot) => t.getRect(
        find
            .ancestor(
              of: find.text(mot).first,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Container &&
                    w.decoration is BoxDecoration &&
                    [NuitCouleurs.sol, NuitCouleurs.rouge]
                        .contains((w.decoration! as BoxDecoration).color),
              ),
            )
            .first,
      );

  photographie('Vu par un responsable', (t) async {
    await ouvre(t, _habituel());
    // Le coach est dans la liste, jamais dans le compte.
    expect(find.text('Convoqués  13'), findsOneWidget);
    expect(find.text('Coach'), findsOneWidget);
    if (MediaQuery.textScalerOf(t.element(find.text('Coach'))).scale(10) ==
        10) {
      // Les quatre commandes du haut : un peu moins hautes que les boutons des
      // autres pages, et plus proches.
      final limite = commande(t, 'Limite');
      final attente = commande(t, 'Liste d’attente');
      final invite = commande(t, 'Ajouter un invité');
      final relance = commande(t, 'Relancer tous');
      expect(
        [
          for (final r in [limite, attente, invite, relance]) r.height,
        ],
        everyElement(48),
      );
      expect(attente.left - limite.right, 8);
      expect(relance.left - invite.right, 8);
      expect(invite.top - limite.bottom, 8);
    }
    await photo(t, 'fiche-resp');
  });

  photographie('Ajouter un invité', (t) async {
    await ouvre(t, _habituel());
    await t.ensureVisible(find.text('Ajouter un invité'));
    await t.tap(find.text('Ajouter un invité'));
    await t.pumpAndSettle();
    question(t, 374);
    // Sans prénom, la question reste ouverte.
    await t.ensureVisible(find.text('Ajouter'));
    await t.tap(find.text('Ajouter'));
    await t.pumpAndSettle();
    expect(find.text('Prénom *'), findsOneWidget);
    await photo(t, 'fiche-invite');
  });

  photographie('Vu par un joueur', (t) async {
    await ouvre(t, _habituel(), admin: false);
    expect(find.text('Relancer tous'), findsNothing);
    // Personne n'attend : le groupe ne s'affiche pas.
    expect(find.textContaining('Liste d’attente'), findsNothing);
    await photo(t, 'fiche-joueur');
    final voir = find.text('Voir la liste d’attente');
    await t.dragUntilVisible(
      voir,
      find.byType(Scrollable).first,
      const Offset(0, -200),
    );
    await t.pump(const Duration(seconds: 1));
    if (MediaQuery.textScalerOf(t.element(voir)).scale(10) == 10) {
      expect(t.getSize(find.byType(VoirListeNuit)).height, 48 + 10);
    }
  });

  photographie('Trop de joueurs, puis personne', (t) async {
    await ouvre(
      t,
      UnEffectif(
        convoques: [..._convoques, 'Hugo', 'Moussa'],
        attente: ['Élodie', 'Yanis'],
        absents: ['Quentin'],
        sansReponse: ['Sofiane'],
        coach: 'Franck',
        relances: const {'Sofiane': 2},
      ),
    );
    expect(find.text('15 joueurs pour une limite de 14.'), findsOneWidget);
    await photo(t, 'fiche-trop');

    await ouvre(
      t,
      UnEffectif(
        sansReponse: [..._convoques, ..._absents, ..._sansReponse],
        coach: 'Franck',
      ),
    );
    expect(find.text('Aucun joueur.'), findsWidgets);
    await photo(t, 'fiche-vide');
  });

  photographie('Après le coup d’envoi, plus rien ne change', (t) async {
    await ouvre(t, _habituel(), commence: true);
    expect(find.text('Effectif verrouillé au coup d’envoi.'), findsOneWidget);
    await photo(t, 'fiche-verrou');
  });
}
