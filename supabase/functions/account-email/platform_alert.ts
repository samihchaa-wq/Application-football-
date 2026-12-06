// E-mail d'alerte à l'éditeur (échec de webhook Stripe, litige, remboursement
// sans paiement connu). Demandé uniquement par la base, avec la signature
// interne : personne d'autre ne peut faire envoyer ce message.

import { isValidEmail, normalizeEmail } from "./account_email.ts";

export interface PlatformAlert {
  recipient: string;
  subject: string;
  text: string;
}

/** Lit et valide la demande ; `null` si elle est incomplète ou invalide. */
export function parsePlatformAlert(
  body: Record<string, unknown>,
): PlatformAlert | null {
  const recipient = normalizeEmail(body.recipient);
  const subject = String(body.subject ?? "").replace(/[\r\n]+/g, " ").trim()
    .slice(0, 150);
  const text = String(body.text ?? "").trim().slice(0, 2000);
  if (!isValidEmail(recipient) || !subject || !text) return null;
  return { recipient, subject, text };
}

export function platformAlertMail(
  alert: PlatformAlert,
  appUrl = "",
): { subject: string; text: string } {
  const base = appUrl.trim().replace(/\/+$/, "");
  return {
    subject: `[Petit Filet] ${alert.subject}`,
    text: [
      alert.text,
      "",
      base
        ? `À traiter dans l’écran « À faire » du gestionnaire : ${base}/#/control`
        : "À traiter dans l’écran « À faire » du gestionnaire.",
    ].join("\n"),
  };
}
