abstract final class AppConfig {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );
  static const String usernameDomain = String.fromEnvironment(
    'USERNAME_DOMAIN',
  );
  static const String publicAppUrl = String.fromEnvironment('PUBLIC_APP_URL');

  /// Clé publique Cloudflare Turnstile (vérification anti-robot à
  /// l'inscription). Vide : aucune vérification n'est affichée ni envoyée, et
  /// le serveur ne doit pas non plus l'exiger (TURNSTILE_SECRET_KEY absent).
  static const String turnstileSiteKey = String.fromEnvironment(
    'TURNSTILE_SITE_KEY',
  );

  /// Adresse à laquelle les clubs écrivent pour régler ou renouveler leur
  /// abonnement. Affichée partout où l'appli dit « contacte-nous ».
  static const String supportEmail = String.fromEnvironment(
    'SUPPORT_EMAIL',
    defaultValue: 'contact@petitfilet.fr',
  );
  static const String version = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: 'dev',
  );

  static void validate() {
    final missing = <String>[
      if (supabaseUrl.isEmpty) 'SUPABASE_URL',
      if (supabaseAnonKey.isEmpty) 'SUPABASE_ANON_KEY',
      if (usernameDomain.isEmpty) 'USERNAME_DOMAIN',
      if (publicAppUrl.isEmpty) 'PUBLIC_APP_URL',
    ];

    if (missing.isNotEmpty) {
      throw StateError(
        'Configuration manquante : ${missing.join(', ')}. '
        'Utilise --dart-define-from-file=config/production.json.',
      );
    }
  }
}
