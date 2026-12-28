import 'dart:math' as math;

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Rapport de contraste WCAG entre deux couleurs opaques.
double _contrast(Color foreground, Color background) {
  final first = foreground.computeLuminance();
  final second = background.computeLuminance();
  final lighter = math.max(first, second);
  final darker = math.min(first, second);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Seuil WCAG AA pour du texte courant.
const double _minimumContrast = 4.5;

void main() {
  test('les titres des groupes de l’effectif restent lisibles', () {
    // Le nom du groupe est écrit en clair sur le bandeau de sa teinte, et les
    // joueurs sur son fond.
    for (final (label, teinte) in [
      ('Convoqués', NuitTeinte.vert),
      ('Liste d’attente', NuitTeinte.or),
      ('Absents', NuitTeinte.bordeaux),
      ('Sans réponse', NuitTeinte.ardoise),
    ]) {
      for (final fond in [teinte.bandeau, teinte.fond]) {
        for (final texte in [NuitCouleurs.encre, NuitCouleurs.gris]) {
          expect(
            _contrast(texte, fond),
            greaterThanOrEqualTo(_minimumContrast),
            reason: 'Groupe « $label » illisible.',
          );
        }
      }
    }
  });
}
