import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';

/// Le thème du nouveau design : tout ce qui n'a pas encore son morceau à soi
/// (questions, feuilles, champs, messages…) prend déjà la bonne allure.
ThemeData nuitTheme(PageTransitionsTheme transitions) {
  const encre = NuitCouleurs.encre;
  const gris = NuitCouleurs.gris;
  const sol = NuitCouleurs.sol;
  const rouge = NuitCouleurs.rouge;
  final ardoise = NuitTeinte.ardoise.fond;
  final ardoiseClaire = NuitTeinte.ardoise.bandeau;
  final texte = NuitTexte.texte;
  final petit = NuitTexte.petit;
  final grand = NuitTexte.grand;

  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: NuitTexte.police,
    colorScheme: ColorScheme.dark(
      primary: rouge,
      onPrimary: Colors.white,
      primaryContainer: ardoiseClaire,
      onPrimaryContainer: encre,
      secondary: NuitCouleurs.ambre,
      onSecondary: sol,
      secondaryContainer: rouge,
      onSecondaryContainer: Colors.white,
      tertiary: NuitCouleurs.ambre,
      onTertiary: sol,
      surface: ardoise,
      onSurface: encre,
      onSurfaceVariant: gris,
      surfaceContainerLowest: sol,
      surfaceContainerLow: ardoise,
      surfaceContainer: ardoise,
      surfaceContainerHigh: ardoise,
      surfaceContainerHighest: ardoiseClaire,
      error: NuitCouleurs.non,
      onError: sol,
      errorContainer: NuitTeinte.bordeaux.fond,
      onErrorContainer: encre,
      outline: NuitCouleurs.bord,
      outlineVariant: NuitCouleurs.trait,
    ),
    scaffoldBackgroundColor: sol,
    splashFactory: NoSplash.splashFactory,
    highlightColor: const Color(0x14FFFFFF),
    visualDensity: VisualDensity.standard,
    pageTransitionsTheme: transitions,
  );

  final forme = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
  );
  const marges = EdgeInsets.symmetric(horizontal: 14, vertical: 6);
  const hauteur = Size(64, 50);

  OutlineInputBorder tour(Color c, double l) => OutlineInputBorder(
        // Le texte part de la même marge que le reste de la bulle.
        gapPadding: 0,
        borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
        borderSide: BorderSide(color: c, width: l),
      );

  Color? eteint(Set<WidgetState> s, Color c) =>
      s.contains(WidgetState.disabled) ? c.withValues(alpha: .42) : c;

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displayLarge: grand,
      displayMedium: grand,
      displaySmall: grand,
      headlineLarge: grand,
      headlineMedium: grand,
      headlineSmall: grand,
      titleLarge: grand,
      titleMedium: texte.enDemi,
      titleSmall: texte.enDemi,
      bodyLarge: texte,
      bodyMedium: texte,
      bodySmall: petit.enGris,
      labelLarge: texte,
      labelMedium: petit,
      labelSmall: petit.enGris,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: sol,
      surfaceTintColor: Colors.transparent,
      foregroundColor: encre,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 52,
      titleSpacing: 4,
      titleTextStyle: grand,
    ),
    cardTheme: CardThemeData(
      color: ardoise,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(hauteur),
        padding: const WidgetStatePropertyAll(marges),
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => eteint(s, rouge),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => eteint(s, Colors.white),
        ),
        shape: WidgetStatePropertyAll(forme),
        textStyle: WidgetStatePropertyAll(texte.enFort),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(hauteur),
        padding: const WidgetStatePropertyAll(marges),
        side: const WidgetStatePropertyAll(BorderSide.none),
        backgroundColor: const WidgetStatePropertyAll(sol),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => eteint(s, encre),
        ),
        shape: WidgetStatePropertyAll(forme),
        textStyle: WidgetStatePropertyAll(texte),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(44, 46)),
        padding: const WidgetStatePropertyAll(marges),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => eteint(s, encre),
        ),
        shape: WidgetStatePropertyAll(forme),
        textStyle: WidgetStatePropertyAll(texte.enDemi),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(44, 50)),
        side: const WidgetStatePropertyAll(BorderSide.none),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? rouge : sol,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : gris,
        ),
        textStyle: WidgetStatePropertyAll(texte),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: sol,
      selectedColor: rouge,
      side: BorderSide.none,
      labelStyle: texte,
      shape: forme,
    ),
    iconTheme: const IconThemeData(color: encre, size: 24),
    listTileTheme: ListTileThemeData(
      titleTextStyle: texte,
      subtitleTextStyle: petit.enGris,
      iconColor: encre,
      textColor: encre,
      minTileHeight: 54,
      contentPadding: const EdgeInsets.symmetric(horizontal: NuitMesures.marge),
    ),
    dividerTheme: const DividerThemeData(
      color: NuitCouleurs.trait,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      helperMaxLines: 12,
      errorMaxLines: 12,
      filled: true,
      fillColor: sol,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: NuitMesures.marge,
        vertical: 15.5,
      ),
      hintStyle: texte.enGris,
      labelStyle: texte.enGris,
      floatingLabelStyle: petit.enGris,
      helperStyle: petit.enGris,
      errorStyle: petit.copyWith(color: NuitCouleurs.non),
      prefixIconColor: gris,
      suffixIconColor: encre,
      border: tour(NuitCouleurs.bord, 2),
      enabledBorder: tour(NuitCouleurs.bord, 2),
      disabledBorder: tour(NuitCouleurs.trait, 2),
      focusedBorder: tour(Colors.white, 3),
      errorBorder: tour(NuitCouleurs.perdu, 3),
      focusedErrorBorder: tour(NuitCouleurs.perdu, 3),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: Colors.white,
      selectionColor: Colors.white.withValues(alpha: .28),
      selectionHandleColor: Colors.white,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? rouge : Colors.transparent,
      ),
      checkColor: const WidgetStatePropertyAll(Colors.white),
      side: const BorderSide(color: NuitCouleurs.bord, width: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? rouge : NuitCouleurs.bord,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? rouge : sol,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : gris,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ardoise,
      surfaceTintColor: Colors.transparent,
      barrierColor: NuitCouleurs.voile,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      titleTextStyle: grand,
      contentTextStyle: texte.enGris,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: ardoise,
      modalBackgroundColor: ardoise,
      modalBarrierColor: NuitCouleurs.voile,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(NuitMesures.rayonBulle),
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: encre,
      contentTextStyle: texte.enDemi.copyWith(color: sol),
      actionTextColor: sol,
      closeIconColor: sol,
      behavior: SnackBarBehavior.floating,
      insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: Colors.white,
      circularTrackColor: Colors.white.withValues(alpha: .35),
      linearTrackColor: ardoiseClaire,
      linearMinHeight: 4,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: rouge,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: Colors.white,
      unselectedLabelColor: gris,
      labelStyle: texte.enDemi,
      unselectedLabelStyle: texte,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      indicator: BoxDecoration(
        color: rouge,
        borderRadius: BorderRadius.circular(20),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: encre,
        borderRadius: BorderRadius.circular(12),
      ),
      textStyle: petit.copyWith(color: sol),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: ardoiseClaire,
      surfaceTintColor: Colors.transparent,
      textStyle: texte,
      shape: forme,
    ),
  );
}
