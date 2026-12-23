// Outils d'envoi des e-mails de compte : liens à usage unique et envoi par un
// service d'e-mail transactionnel.
//
// Ce fichier existe en deux exemplaires identiques (account-email et
// register-account) : chaque fonction est déployée seule. Un test de contrat
// vérifie qu'ils restent identiques.

const DEFAULT_MAIL_API_URL = "https://api.brevo.com/v3/smtp/email";

export interface MailConfig {
  apiUrl: string;
  apiKey: string;
  fromEmail: string;
  fromName: string;
}

/** Lit la configuration d'envoi ; `null` tant que le service n'est pas branché. */
export function readMailConfig(): MailConfig | null {
  const apiKey = Deno.env.get("MAIL_API_KEY")?.trim();
  const fromEmail = Deno.env.get("MAIL_FROM_EMAIL")?.trim();
  if (!apiKey || !fromEmail) return null;
  return {
    apiUrl: Deno.env.get("MAIL_API_URL")?.trim() || DEFAULT_MAIL_API_URL,
    apiKey,
    fromEmail,
    fromName: Deno.env.get("MAIL_FROM_NAME")?.trim() || "Petit Filet",
  };
}

/** Jeton aléatoire de 256 bits, lisible dans une adresse web. */
export function randomToken(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(value),
  );
  return Array.from(new Uint8Array(digest))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

export const EMAIL_PATTERN = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

export function normalizeEmail(value: unknown): string {
  return String(value ?? "").trim().toLowerCase();
}

export function isValidEmail(email: string): boolean {
  return email.length <= 254 && EMAIL_PATTERN.test(email);
}

/**
 * Plafond interne d'e-mails par jour (le service gratuit coupe à 300).
 * Renvoie false seulement si la base répond que le plafond est dépassé ; si
 * la base ne répond pas, l'envoi continue (mieux vaut un e-mail de trop
 * qu'un compte bloqué).
 */
async function consumeEmailQuota(): Promise<boolean> {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) return true;
  try {
    const response = await fetch(`${url}/rest/v1/rpc/consume_email_quota`, {
      method: "POST",
      headers: {
        apikey: key,
        authorization: `Bearer ${key}`,
        "content-type": "application/json",
      },
      body: "{}",
      signal: AbortSignal.timeout(3_000),
    });
    if (!response.ok) return true;
    return (await response.json()) !== false;
  } catch {
    return true;
  }
}

/**
 * Version HTML du texte : les adresses web deviennent des liens cliquables
 * (certaines messageries n'ouvrent pas les adresses d'un e-mail texte seul).
 * Le texte d'origine reste envoyé en parallèle.
 */
export function textToHtml(text: string): string {
  const escape = (value: string) =>
    value
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  const body = text
    .split("\n")
    .map((line) =>
      line
        .split(/(https?:\/\/\S+)/g)
        .map((part, index) =>
          index % 2 === 1
            ? `<a href="${escape(part)}">${escape(part)}</a>`
            : escape(part)
        )
        .join("")
    )
    .join("<br>\n");
  return `<html><body style="font-family:Arial,sans-serif;font-size:15px;line-height:1.5">${body}</body></html>`;
}

/** Envoie un e-mail texte. Lève une erreur si le service refuse. */
export async function sendMail(
  config: MailConfig,
  to: string,
  subject: string,
  text: string,
  options: { skipQuota?: boolean } = {},
): Promise<void> {
  // Les alertes pour l'éditeur passent hors plafond : sinon l'alerte
  // « plafond atteint » serait elle-même refusée par ce plafond.
  if (!options.skipQuota && !(await consumeEmailQuota())) {
    throw new Error("Daily mail quota reached");
  }
  const response = await fetch(config.apiUrl, {
    method: "POST",
    headers: {
      "api-key": config.apiKey,
      "content-type": "application/json",
      accept: "application/json",
    },
    body: JSON.stringify({
      sender: { name: config.fromName, email: config.fromEmail },
      // Ouverture comptée seulement de façon anonyme, en chiffre global
      // (recommandation CNIL sur les pixels : pas de suivi individuel sans
      // consentement). Ignoré si l'option n'est pas activée sur le compte.
      to: [{ email: to, contactPixelTrackingConsent: false }],
      subject,
      textContent: text,
      htmlContent: textToHtml(text),
    }),
    signal: AbortSignal.timeout(10_000),
  });
  if (!response.ok) {
    throw new Error(`Mail service refused the message (${response.status})`);
  }
}

/** Le jeton reste dans le fragment de l'adresse : jamais envoyé au serveur web. */
export function confirmationLink(publicAppUrl: string, token: string): string {
  const base = publicAppUrl.endsWith("/") ? publicAppUrl : `${publicAppUrl}/`;
  return `${base}#/auth/confirm-email?token=${encodeURIComponent(token)}`;
}

export function confirmationMail(link: string): { subject: string; text: string } {
  return {
    subject: "Confirme ton adresse e-mail",
    text: [
      "Bonjour,",
      "",
      "Pour confirmer cette adresse e-mail sur ton compte, ouvre ce lien :",
      link,
      "",
      "Il est valable 24 heures et ne sert qu’une fois.",
      "Une fois l’adresse confirmée, tu pourras retrouver ton compte par e-mail si tu perds ton mot de passe.",
      "",
      "Si tu n’es pas à l’origine de cette demande, ignore simplement ce message.",
    ].join("\n"),
  };
}

/** Adresse déjà confirmée sur un compte : on l'écrit à son propriétaire (jamais
 *  à l'écran de la personne qui s'inscrit, pour ne pas révéler qui a un compte). */
export function emailAlreadyUsedMail(
  username: string,
  appUrl?: string,
): { subject: string; text: string } {
  const base = (appUrl ?? "").trim().replace(/\/+$/, "");
  return {
    subject: "Cette adresse a déjà un compte Petit Filet",
    text: [
      "Bonjour,",
      "",
      "Quelqu’un vient d’utiliser cette adresse e-mail pour créer un compte, mais elle est déjà liée à un compte Petit Filet.",
      `Ton identifiant : ${username}`,
      "",
      `Pour te connecter, utilise cet identifiant${base ? ` sur ${base}` : ""}. Mot de passe perdu : « Mot de passe oublié » sur l’écran de connexion.`,
      "",
      "Si tu n’es pas à l’origine de cette demande, ignore simplement ce message : rien n’a changé sur ton compte.",
    ].join("\n"),
  };
}

export function recoveryMail(link: string): { subject: string; text: string } {
  return {
    subject: "Retrouve l’accès à ton compte",
    text: [
      "Bonjour,",
      "",
      "Tu as demandé à retrouver l’accès à ton compte. Ouvre ce lien pour choisir un nouveau mot de passe :",
      link,
      "",
      "Il est valable une heure et ne sert qu’une fois.",
      "",
      "Si tu n’es pas à l’origine de cette demande, ignore ce message : ton mot de passe actuel reste valable.",
    ].join("\n"),
  };
}

/**
 * Envoie le même message à plusieurs adresses. Renvoie le nombre d'envois
 * réussis ; un échec sur une adresse n'empêche pas les autres.
 */
export async function sendToAll(
  recipients: string[],
  send: (recipient: string) => Promise<void>,
  onError: (error: unknown) => void = () => {},
): Promise<number> {
  let sent = 0;
  for (const recipient of recipients) {
    try {
      await send(recipient);
      sent += 1;
    } catch (error) {
      onError(error);
    }
  }
  return sent;
}

/**
 * Code de réponse d'un envoi groupé. Un envoi dont personne n'a été joint
 * répond 502 : la base (qui note « livré » seulement sur un succès) le
 * réessaie au passage suivant au lieu de croire le club prévenu.
 */
export function deliveryStatus(sent: number, total: number): number {
  return total > 0 && sent === 0 ? 502 : 200;
}
