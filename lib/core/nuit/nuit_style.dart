import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// Les couleurs du nouveau design. Une bulle par sujet, chaque sujet sa
/// couleur : voir `docs/refonte/socle/appli.css`.
abstract final class NuitCouleurs {
  static const sol = Color(0xFF0B0F14);
  static const encre = Color(0xFFF2F4F7);
  static const gris = Color(0xFFC3CBD4);
  static const rouge = Color(0xFFD71932);
  static const ambre = Color(0xFFFFB020);

  /// L'homme du match.
  static const or = Color(0xFFFFC83D);

  /// Victoire, nul, défaite : toujours avec le mot à côté.
  static const gagne = Color(0xFF34C98A);
  static const nul = Color(0xFFFFB020);
  static const perdu = Color(0xFFFF5A6A);

  /// Présent, absent.
  static const oui = Color(0xFF43E894);
  static const non = Color(0xFFFF7480);

  /// Le tour d'un champ ou d'une case à cocher.
  static const bord = Color(0xFF7F8C99);

  /// Le trait entre deux lignes.
  static const trait = Color(0x21FFFFFF);
  static const voile = Color(0xA804070A);

  /// Un message dans le vert, à la place d'un bouton.
  static const creux = Color(0x75062A14);
}

/// La couleur d'une bulle : son fond, et le bandeau plus clair du haut.
enum NuitTeinte {
  /// Ce qui n'a pas de couleur à soi.
  ardoise(Color(0xFF1F2733), Color(0xFF364152)),

  /// Un match.
  marine(Color(0xFF0F2557), Color(0xFF1D3F8A)),

  /// Ta réponse, les convoqués.
  vert(Color(0xFF0D3420), Color(0xFF165C35)),

  /// À compléter, en attente.
  or(Color(0xFF3D2F0A), Color(0xFF6A4C0B)),

  /// Les absents.
  bordeaux(Color(0xFF36141B), Color(0xFF742231)),

  /// La météo.
  ciel(Color(0xFF12333F), Color(0xFF1C5365));

  const NuitTeinte(this.fond, this.bandeau);
  final Color fond;
  final Color bandeau;

  /// La teinte qui remplace une ancienne couleur de carte : la plus proche.
  static NuitTeinte proche(Color c) {
    final h = HSLColor.fromColor(c);
    if (h.saturation < .22) return ardoise;
    return switch (h.hue) {
      < 25 || >= 325 => bordeaux,
      < 70 => or,
      < 175 => vert,
      < 205 => ciel,
      < 280 => marine,
      _ => ardoise,
    };
  }
}

/// Trois tailles seulement (24, 18, 15), et 44 pour le score d'un match.
abstract final class NuitTexte {
  static const police = 'SofiaSansCondensed';

  static const demi = FontWeight.w500;
  static const fort = FontWeight.w600;

  static const _base = TextStyle(
    fontFamily: police,
    color: NuitCouleurs.encre,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
    decoration: TextDecoration.none,
  );

  static final grand =
      _base.copyWith(fontSize: 24, height: 28 / 24, fontWeight: demi);
  static final texte = _base.copyWith(fontSize: 18, height: 21 / 18);
  static final petit = _base.copyWith(fontSize: 15, height: 19 / 15);
  static final score =
      _base.copyWith(fontSize: 44, height: 1, fontWeight: fort);
}

extension NuitTexteNuances on TextStyle {
  TextStyle get enDemi => copyWith(fontWeight: NuitTexte.demi);
  TextStyle get enFort => copyWith(fontWeight: NuitTexte.fort);
  TextStyle get enGris => copyWith(color: NuitCouleurs.gris);

  /// Des chiffres de même largeur : ils restent en colonne d'une ligne à
  /// l'autre, et ne bougent pas quand ils changent.
  TextStyle get enChiffres =>
      copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

/// Mesures propres aux fiches de match des maquettes 2 à 5.
class NuitCadreMatch extends InheritedWidget {
  const NuitCadreMatch({required super.child, super.key});

  static bool present(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NuitCadreMatch>() != null;

  @override
  bool updateShouldNotify(NuitCadreMatch oldWidget) => false;
}

abstract final class NuitMesures {
  /// L'espace entre les bulles, le même partout.
  static const espace = 10.0;

  /// La marge à l'intérieur d'une bulle.
  static const marge = 14.0;
  static const rayonBulle = 26.0;
  static const rayonBouton = 16.0;

  /// Le contenu reste centré et lisible sur un grand écran.
  static const largeurMax = 760.0;
}

abstract final class NuitMouvement {
  /// Un glissement qui se pose doucement.
  static const Curve doux = Cubic(.2, .9, .25, 1);

  /// Un ressort court : dépasse un peu, puis se pose.
  static const Curve ressort = _Ressort();
  static const duree = Duration(milliseconds: 420);

  static bool calme(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration dureeDe(BuildContext context, [Duration d = duree]) =>
      calme(context) ? Duration.zero : d;

  /// Combien de temps un petit message reste, pour qu'on ait le temps de le
  /// lire.
  static Duration lecture(String texte) =>
      Duration(milliseconds: max(1700, texte.length * 62));
}

class _Ressort extends Curve {
  const _Ressort();

  static final _simulation = SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 420, damping: 21),
    0,
    1,
    0,
  );

  @override
  double transformInternal(double t) => _simulation.x(t * .5);
}

/// « e-mail », « ouvre-le », « écris-nous » : le mot ne se coupe pas au trait
/// d'union.
String sansCoupe(String texte) => texte.replaceAll(_liaison, '\u2011');

final _liaison = RegExp(r'(?<=\be)-(?=mail)|-(?=(?:les?|toi|nous|en)\b)',
    caseSensitive: false);
