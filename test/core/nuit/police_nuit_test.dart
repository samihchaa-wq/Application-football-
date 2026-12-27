import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Une lettre que l'écriture n'a pas est cherchée sur internet : au bord du
/// terrain, sans réseau, « 1ʳᵉ mi-temps » montrerait deux carrés.
void main() {
  for (final (nom, poids) in const [
    ('Regular', FontWeight.w400),
    ('Medium', FontWeight.w500),
    ('SemiBold', FontWeight.w600),
  ]) {
    testWidgets('$nom sait écrire « 1ʳᵉ » et « 31ᵉ »', (t) async {
      final famille = 'Nuit$nom';
      await (FontLoader(famille)
            ..addFont(
              Future.value(
                ByteData.view(
                  File('assets/fonts/SofiaSansCondensed-$nom.ttf')
                      .readAsBytesSync()
                      .buffer,
                ),
              ),
            ))
          .load();
      double large(String lettre) {
        final p = TextPainter(
          text: TextSpan(
            text: lettre,
            style: TextStyle(
              fontFamily: famille,
              fontSize: 100,
              fontWeight: poids,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        addTearDown(p.dispose);
        return p.width;
      }

      // Aucune écriture n'a ce signe : c'est la largeur du carré.
      final carre = large('\u{E0FF}');
      expect(large('ʳ'), isNot(carre));
      expect(large('ᵉ'), isNot(carre));
      // Plus petites que les vraies lettres.
      expect(large('ʳ'), lessThan(large('r')));
      expect(large('ᵉ'), lessThan(large('e')));
    });
  }
}
