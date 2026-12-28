/// Charte d'espacement commune à toute l'application.
///
/// Principe : marges extérieures minimales pour préserver l'espace utile,
/// avec des espacements internes compacts mais lisibles. Ces constantes sont
/// la source unique de vérité pour les écrans principaux : toute évolution de
/// densité doit partir d'ici afin de rester cohérente dans toute l'application.
abstract final class AppSpacing {
  /// Marge latérale standard des écrans.
  static const double screenGutter = 8;

  /// Espace entre deux blocs principaux.
  static const double sectionGap = 8;
}
