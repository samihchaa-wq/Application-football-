// Les dépenses de la saison, avec les données de la maquette
// (docs/refonte/ecrans/licences). La licence y est une dépense comme les
// autres : le club l'ajoute s'il la veut (décidé le 28 décembre 2026).
import 'dart:io';

import 'package:flutter/material.dart' hide LicensePage;
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/license/data/license_repository.dart';
import 'package:petit_filet/features/license/domain/license_models.dart';
import 'package:petit_filet/features/license/presentation/license_page.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';

import 'photo_outils.dart';

RosterPlayer _j(String id, String prenom, String nom) => RosterPlayer(
      id: id,
      firstName: prenom,
      lastName: nom,
      isGoalkeeper: false,
      isCoach: false,
      isActive: true,
      linkedProfileId: null,
      linkedProfileName: null,
      linkedProfileUsername: null,
    );

final _joueurs = [
  _j('1', 'Adam', 'Keller'),
  _j('2', 'Driss', 'Amrani'),
  _j('3', 'Hugo', 'Lefort'),
  _j('4', 'Karim', 'Benali'),
  _j('5', 'Lucas', 'Perrin'),
  _j('6', 'Maximilien', 'de la Roche-Vauvert'),
  _j('7', 'Théo', 'Marchand'),
  _j('8', 'Yanis', 'Costa'),
];

class _Depot implements LicenseRepository {
  _Depot({this.depenses = true, this.tousPaye = false});

  final bool depenses;
  final bool tousPaye;

  @override
  Future<List<LicenseExpense>> fetchExpenses(String seasonId) async => [
        if (depenses) ...const [
          LicenseExpense(id: 'e0', label: 'Licence'),
          LicenseExpense(id: 'e1', label: 'Survêtement'),
          LicenseExpense(id: 'e2', label: 'Repas de fin de saison'),
        ],
      ];
  @override
  Future<SeasonLicenses> fetchSeason(String seasonId) async {
    final tous = {for (final j in _joueurs) j.id};
    return SeasonLicenses(
      expensePaid: {
        'e0': tousPaye ? tous : const {'1', '2', '4', '5', '7', '8'},
        'e1': tousPaye ? tous : const {'1', '2', '5', '8'},
        'e2': tousPaye ? tous : const {'1', '5'},
      },
    );
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  Future<void> ouvre(
    WidgetTester t, {
    _Depot? depot,
    List<RosterPlayer>? joueurs,
    String? saison = 's',
    bool panne = false,
    double hauteur = 845,
  }) async {
    telephone(t, hauteur);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      appli(
        const LicensePage(),
        onglet: 0,
        reglages: [
          openSeasonIdProvider.overrideWith((ref) async => saison),
          rosterProvider('s').overrideWith((ref) async {
            if (panne) throw const SocketException('Failed host lookup');
            return joueurs ?? _joueurs;
          }),
          licenseRepositoryProvider.overrideWithValue(depot ?? _Depot()),
        ],
      ),
    );
    await attends(t);
  }

  photographie('licences', (t) async {
    for (final (h, suite) in [(845.0, ''), (1700.0, '-long')]) {
      await ouvre(t, hauteur: h);
      await photo(t, 'licences$suite');
      if (nouveau) {
        await t.tap(find.text('Impayés (6)'));
        await attends(t, 8);
        await photo(t, 'licences-impayes$suite');
      }
      await ouvre(t, depot: _Depot(depenses: false), hauteur: h);
      await photo(t, 'licences-aucune$suite');
    }
    await ouvre(t, joueurs: []);
    await photo(t, 'licences-vide');
    await ouvre(t, saison: null);
    await photo(t, 'licences-sans-saison');
    await ouvre(t, panne: true);
    await photo(t, 'licences-panne');
    if (!nouveau) return;
    await ouvre(t, depot: _Depot(tousPaye: true));
    await t.tap(find.text('Impayés (0)'));
    await attends(t, 8);
    await photo(t, 'licences-a-jour');
  });

  photographie('licences, la panne se dit comme sur la maquette', (t) async {
    if (!nouveau) return;
    await ouvre(t, panne: true);
    expect(find.byIcon(NuitIcones.erreur), findsOneWidget);
    expect(find.text('Vérifie ta connexion, puis réessaie.'), findsOneWidget);
    expect(t.widget<NuitBouton>(find.byType(NuitBouton)).rouge, isTrue);
  });
}
