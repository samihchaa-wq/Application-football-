import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/match_live/domain/substitution_salvos.dart';
import 'package:flutter/material.dart';

/// Douze couleurs bien distinctes, une par salve de remplacements. Au-delà de
/// douze salves, la série recommence.
const substitutionSalvoPalette = <Color>[
  Color(0xFF42A5F5), // bleu
  Color(0xFFFFA726), // orange
  Color(0xFFAB47BC), // violet
  Color(0xFF26A69A), // vert d'eau
  Color(0xFFEF5350), // rouge
  Color(0xFFD4E157), // citron vert
  Color(0xFFEC407A), // rose
  Color(0xFF8D6E63), // marron
  Color(0xFF5C6BC0), // indigo
  Color(0xFFFFEE58), // jaune
  Color(0xFF26C6DA), // cyan
  Color(0xFF9CCC65), // vert clair
];

/// Couleur du « 1.0 » : joueur passé par le banc sans en être jamais sorti.
/// Contour jaune du club : il n'appartient à aucune salve.
const substitutionStartColor = AppTheme.defaultAccent;

Color substitutionSalvoColor(SubstitutionSalvo salvo) =>
    substitutionSalvoColorAt(salvo.colorIndex);

Color substitutionSalvoColorAt(int colorIndex) =>
    substitutionSalvoPalette[colorIndex % substitutionSalvoPalette.length];
