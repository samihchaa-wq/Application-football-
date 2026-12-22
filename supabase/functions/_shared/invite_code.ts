// Messages affichés quand un code d'invitation ne mène à aucun club.
/** Message clair selon la raison pour laquelle un code ne mène à aucun club. */
export function inviteCodeFailureMessage(reason: unknown): string {
  switch (reason) {
    case "expired":
      return "Ce code d’invitation a expiré. Demande un nouveau lien à ton club.";
    case "exhausted":
      return "Ce code d’invitation a déjà servi trop de fois. Demande un nouveau lien à ton club.";
    case "inactive":
      return "L’inscription à ce club est fermée pour le moment. Contacte ton club.";
    default:
      return "Code d’invitation inconnu. Vérifie-le avec ton club.";
  }
}
