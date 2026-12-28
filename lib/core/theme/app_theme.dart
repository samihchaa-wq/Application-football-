import 'package:petit_filet/core/nuit/nuit_style.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/nuit/nuit_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/theme/pf_card_border.dart';

class _PfPageTransitionsBuilder extends PageTransitionsBuilder {
  const _PfPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(opacity: curved, child: child);
  }
}

abstract final class AppTheme {
  // Habillage « Nuit » : fond nuit, cartes en relief, rouge vif et ambre,
  // titres et scores en condensée de stade (Oswald).
  static const Color background = Color(0xFF0B0F14);
  static Color get surface => NuitTeinte.ardoise.fond;
  static Color get surfaceHigh => NuitTeinte.ardoise.bandeau;
  static const Color surfaceHero = Color(0xFF2B1D24);
  static const Color outline = Color(0xFF6B7885);
  static const Color defaultPrimary = Color(0xFFD71932);
  static const Color defaultPrimaryBright = Color(0xFFFF6B7D);
  static const Color defaultAccent = Color(0xFFFFB020);

  /// Famille des titres et des scores (condensée de stade).
  static String get displayFont => NuitTexte.police;

  static Color _primary = defaultPrimary;
  static Color _primaryBright = defaultPrimaryBright;
  static Color _accent = defaultAccent;

  static Color get primary => _primary;
  static Color get primaryBright => NuitCouleurs.encre;
  static Color get accent => _accent;

  static final ValueNotifier<int> _colorsRevision = ValueNotifier<int>(0);

  /// Change à chaque nouvelle couleur de club : l'application se redessine.
  static ValueListenable<int> get colorsRevision => _colorsRevision;

  /// Applique les couleurs du club. La couleur principale teinte les boutons
  /// et les liens, la seconde les mises en avant. Leur clarté est ramenée
  /// dans une plage lisible sur le fond sombre de l'application : un club
  /// aux couleurs très foncées ou très pâles garde une interface lisible.
  static void applyClubColors({Color? primary, Color? secondary}) {
    final nextPrimary =
        primary == null ? defaultPrimary : _withLightness(primary, .36, .50);
    final nextBright = primary == null
        ? defaultPrimaryBright
        : _withLightness(primary, .62, .78);
    final nextAccent = secondary == null
        ? defaultAccent
        : _readableOn(_withLightness(secondary, .5, 1), selectedSurface);
    if (nextPrimary == _primary &&
        nextBright == _primaryBright &&
        nextAccent == _accent) {
      return;
    }
    _primary = nextPrimary;
    _primaryBright = nextBright;
    _accent = nextAccent;
    _colorsRevision.value += 1;
  }

  static void resetClubColors() => applyClubColors();

  /// Texte des boutons pleins : blanc tant qu'il reste lisible sur la couleur
  /// du bouton, sinon la couleur de fond sombre (couleur de club très claire).
  static Color get onPrimaryButton =>
      contrastRatio(Colors.white, primary) >= minAccentContrast
          ? Colors.white
          : background;

  /// Haut du dégradé des boutons pleins : un peu plus clair que [primary],
  /// sans jamais faire passer le texte sous le contraste AA.
  static Color get primaryLit {
    final lit = Color.lerp(primary, Colors.white, .10)!;
    return contrastRatio(onPrimaryButton, lit) >= minAccentContrast
        ? lit
        : primary;
  }

  /// Fond d'un onglet ou d'un choix sélectionné. Le texte sélectionné y est
  /// écrit avec [accent] : il doit rester lisible quelle que soit la couleur
  /// secondaire du club.
  static const Color selectedSurface = Color(0xFF3A202A);

  /// Contraste minimal (WCAG AA, texte normal) visé pour [accent].
  static const double minAccentContrast = 4.5;

  /// Éclaircit [color] jusqu'à atteindre [minAccentContrast] sur [surface].
  /// Un accent trop sombre serait illisible sur les fonds nuit.
  static Color _readableOn(Color color, Color surface) {
    var hsl = HSLColor.fromColor(color);
    while (contrastRatio(hsl.toColor(), surface) < minAccentContrast &&
        hsl.lightness < .97) {
      hsl = hsl.withLightness((hsl.lightness + .02).clamp(0, 1));
    }
    return hsl.toColor();
  }

  /// Rapport de contraste WCAG entre deux couleurs (de 1 à 21).
  static double contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + .05) / (lo + .05);
  }

  static Color _withLightness(Color color, double min, double max) {
    final hsl = HSLColor.fromColor(color.withValues(alpha: 1));
    return hsl.withLightness(hsl.lightness.clamp(min, max)).toColor();
  }

  /// « #1F6FEB » → couleur ; null si le texte n'est pas une couleur valide.
  static Color? parseHex(String? hex) {
    if (hex == null) return null;
    final match = RegExp(r'^#([0-9A-Fa-f]{6})$').firstMatch(hex.trim());
    if (match == null) return null;
    return Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
  }

  static const Color reward = Color(0xFFFFC24A);
  static const Color success = Color(0xFF34C98A);
  static const Color warning = Color(0xFFFFB020);
  static const Color admin = Color(0xFF9AA8B5);
  static const Color error = Color(0xFFFF5A6A);

  /// Messages d'information : bleu du calendrier, pour ne pas se confondre
  /// avec le rouge de la marque, qui sert aussi aux erreurs.
  static const Color info = Color(0xFF6EA8FF);
  static const Color errorContainer = Color(0xFF3B1A21);
  static const Color onErrorContainer = Color(0xFFFFD9DE);
  static const Color textPrimary = Color(0xFFF2F4F7);
  static const Color textSecondary = Color(0xFFC3CBD4);
  static Color get textFaint => NuitCouleurs.gris;

  // Statuts de disponibilité : convoqué, liste d'attente, absent, sans réponse.
  // Ces quatre couleurs servent de titre de colonne, de bordure et de teinte de
  // fond directement sur les surfaces anthracite. Les variantes sombres
  // employées auparavant (#168A52, #B33A3A, #6B7280) n'atteignaient que 3,4:1,
  // 2,6:1 et 3,1:1 sur ce fond, sous le seuil WCAG AA de 4,5:1 : les titres
  // « Convoqués », « Absents » et « Sans réponse » étaient difficilement
  // lisibles. Les teintes claires ci-dessous restent au-dessus de 6:1.
  //
  // Ces couleurs ne conviennent qu'au texte et aux fonds teintés : sur un
  // bouton plein, c'est le libellé clair qui deviendrait illisible.
  /// Résultat d'un match : une seule série de couleurs dans toute l'appli
  /// (scores du calendrier, camembert et pastilles des statistiques…).
  static const Color resultWin = success;
  static const Color resultDraw = warning;
  static const Color resultLoss = error;

  /// Réponse choisie (Présent / Absent) : aplats plus profonds que
  /// [success] et [error], pour du texte blanc à plus de 4,5:1.
  static const Color availabilityInSolid = Color(0xFF14805A);
  static const Color availabilityOutSolid = Color(0xFFC62F3F);

  static const Color availabilityIn = success;
  static const Color availabilityWaiting = warning;
  static const Color availabilityOut = error;
  static Color get availabilityUnknown => textFaint;

  // Les textes utilisent leur graisse native sans contour artificiel.
  static const List<Shadow> textOutline = [];

  // Grille de 8 px et niveaux de surfaces communs.
  static const double spaceXs = 8;
  static const double spaceSm = 12;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double radiusSm = 12;
  static double get radiusMd => 26;
  static double get radiusLg => 26;

  static ShapeBorder cardShape({
    double? radius,
    Color? borderColor,
    double borderWidth = 1,
  }) =>
      PfCardBorder(
        radius: radius ?? radiusMd,
        borderColor: borderColor ?? Colors.white.withValues(alpha: .12),
        borderWidth: borderWidth,
      );

  /// Relief des cartes : ombre profonde et fine lueur rouge.
  static List<BoxShadow> get cardShadows => const [];

  static List<BoxShadow> get _relief => [
        BoxShadow(
          color: Colors.black.withValues(alpha: .55),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: defaultPrimary.withValues(alpha: .06),
          blurRadius: 30,
          offset: const Offset(0, 2),
        ),
      ];

  static TextStyle get _display => TextStyle(
        fontFamily: displayFont,
        fontWeight: FontWeight.w500,
        color: textPrimary,
        letterSpacing: .8,
      );

  static const _transitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: _PfPageTransitionsBuilder(),
      TargetPlatform.iOS: _PfPageTransitionsBuilder(),
      TargetPlatform.macOS: _PfPageTransitionsBuilder(),
      TargetPlatform.windows: _PfPageTransitionsBuilder(),
      TargetPlatform.linux: _PfPageTransitionsBuilder(),
      TargetPlatform.fuchsia: _PfPageTransitionsBuilder(),
    },
  );

  static ThemeData get light {
    return nuitTheme(_transitions);
  }
}
