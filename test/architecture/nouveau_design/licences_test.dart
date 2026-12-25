// Les photos d'aujourd'hui : licences et dépenses de la saison.
import 'package:flutter/material.dart' hide LicensePage;
import 'package:flutter_test/flutter_test.dart';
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

class _Depot implements LicenseRepository {
  @override
  Future<List<LicenseExpense>> fetchExpenses(String seasonId) async => const [
        LicenseExpense(id: 'e1', label: 'Survêtement'),
        LicenseExpense(id: 'e2', label: 'Repas de fin de saison'),
      ];
  @override
  Future<SeasonLicenses> fetchSeason(String seasonId) async =>
      const SeasonLicenses(licensePaid: {
        '1',
        '2',
        '4',
        '5',
        '7',
        '8'
      }, expensePaid: {
        'e1': {'1', '2', '5', '8'},
        'e2': {'1', '5'},
      });
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// La police du bouton « Impayés seulement », que l'essai ne trouve pas tout seul.
Widget _police(Widget page) => Builder(
    builder: (c) => ChipTheme(
        data: ChipTheme.of(c)
            .copyWith(labelStyle: Theme.of(c).textTheme.labelLarge),
        child: page));

void main() {
  photographie('licences', (t) async {
    for (final (nom, joueurs) in [
      ('licences', true),
      ('licences-vide', false)
    ]) {
      telephone(t);
      await t.pumpWidget(const SizedBox());
      await t
          .pumpWidget(appli(_police(const LicensePage()), onglet: 0, reglages: [
        openSeasonIdProvider.overrideWith((ref) async => 's'),
        rosterProvider('s').overrideWith((ref) async => joueurs
            ? [
                _j('1', 'Adam', 'Keller'),
                _j('2', 'Driss', 'Amrani'),
                _j('3', 'Hugo', 'Lefort'),
                _j('4', 'Karim', 'Benali'),
                _j('5', 'Lucas', 'Perrin'),
                _j('6', 'Maximilien', 'de la Roche-Vauvert'),
                _j('7', 'Théo', 'Marchand'),
                _j('8', 'Yanis', 'Costa'),
              ]
            : <RosterPlayer>[]),
        licenseRepositoryProvider.overrideWithValue(_Depot()),
      ]));
      await attends(t);
      await photo(t, nom);
    }
  });
}
