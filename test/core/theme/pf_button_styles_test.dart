import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';

void main() {
  test('Présent et Absent : le mot reste lisible (4,5:1 minimum)', () {
    for (final couleur in [NuitCouleurs.oui, NuitCouleurs.non]) {
      // Pas choisi : en couleur sur du noir. Choisi : noir sur la couleur.
      for (final fond in [NuitCouleurs.sol, Colors.black]) {
        expect(
          AppTheme.contrastRatio(couleur, fond),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });
}
