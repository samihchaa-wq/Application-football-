// E-mail « Ton club va être effacé », envoyé aux administrateurs d'un club
// suspendu pour impayé, 30 jours avant l'effacement (3 ans après la
// suspension). Demandé uniquement par la base (tâche planifiée), avec le
// jeton interne.

import { isValidEmail, normalizeEmail } from "./account_email.ts";

export const MAX_PURGE_RECIPIENTS = 20;

export interface ClubPurgeWarning {
  recipients: string[];
  clubName: string;
  purgeOn: string;
}

/** Lit et valide la demande ; `null` si elle est incomplète ou invalide. */
export function parseClubPurgeWarning(
  body: Record<string, unknown>,
): ClubPurgeWarning | null {
  const raw = Array.isArray(body.recipients) ? body.recipients : [];
  const recipients = [...new Set(raw.map(normalizeEmail))]
    .filter(isValidEmail)
    .slice(0, MAX_PURGE_RECIPIENTS);
  const clubName = String(body.club_name ?? "").trim().slice(0, 120);
  const purgeOn = String(body.purge_on ?? "").trim();
  if (
    recipients.length === 0 ||
    !clubName ||
    !/^\d{2}\/\d{2}\/\d{4}$/.test(purgeOn)
  ) {
    return null;
  }
  return { recipients, clubName, purgeOn };
}

export function clubPurgeWarningMail(
  warning: ClubPurgeWarning,
  contactEmail: string,
  appUrl = "",
): { subject: string; text: string } {
  const base = appUrl.trim().replace(/\/+$/, "");
  const payLink = base ? `${base}/#/admin/abonnement` : "";
  return {
    subject: "Les données de ton club vont être effacées",
    text: [
      "Bonjour,",
      "",
      `L'abonnement de ${warning.clubName} à Petit Filet n'a pas été réglé et l'accès du club est suspendu depuis près de 3 ans.`,
      `Le ${warning.purgeOn}, le club et toutes ses données (membres, matchs, statistiques, photos) seront effacés définitivement.`,
      "",
      payLink
        ? `Pour éviter l'effacement, règle l'abonnement avant cette date : ${payLink}`
        : "Pour éviter l'effacement, règle l'abonnement avant cette date.",
      `Tu veux récupérer tes données ou payer autrement ? Écris-nous à ${contactEmail}.`,
      "",
      "Tu reçois ce message parce que tu es administrateur de ce club.",
    ].join("\n"),
  };
}
