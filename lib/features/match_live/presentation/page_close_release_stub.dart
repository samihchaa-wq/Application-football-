/// Sur mobile, la libération part déjà quand l'appli passe en arrière-plan.
void Function() registerPilotReleaseOnPageClose({
  required String supabaseUrl,
  required String anonKey,
  required String? Function() accessToken,
  required String matchId,
}) =>
    () {};
