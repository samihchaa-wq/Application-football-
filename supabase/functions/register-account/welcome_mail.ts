// E-mail d'accueil envoyé au créateur d'un club, à la place du simple
// « Confirme ton adresse e-mail » : il contient le lien de confirmation, la
// date de fin d'essai et les trois premières étapes pour lancer l'équipe.

export interface WelcomeMailInput {
  firstName: string;
  /** Identifiant de connexion, à garder : l'e-mail seul ne marche qu'une fois confirmé. */
  username?: string;
  clubName: string;
  /** Fin de l'essai gratuit ; absente si l'abonnement n'a pas pu être lu. */
  trialEndsAt?: Date | null;
  /** Prix annuel du club en centimes ; absent si inconnu. */
  priceCents?: number | null;
  confirmLink: string;
  contactEmail: string;
  appUrl?: string;
}

function euros(cents: number): string {
  const value = cents / 100;
  return Number.isInteger(value)
    ? `${value} €`
    : `${value.toFixed(2).replace(".", ",")} €`;
}

/** « 20 janvier 2027 », à l'heure de Paris. */
export function frenchDate(date: Date): string {
  return new Intl.DateTimeFormat("fr-FR", {
    day: "numeric",
    month: "long",
    year: "numeric",
    timeZone: "Europe/Paris",
  }).format(date);
}

export function welcomeMail(input: WelcomeMailInput): {
  subject: string;
  text: string;
} {
  const trial = input.trialEndsAt && !Number.isNaN(input.trialEndsAt.getTime())
    ? `Ton essai gratuit court jusqu’au ${
      frenchDate(input.trialEndsAt)
    }, sans carte bancaire.`
    : "Ton essai gratuit commence aujourd’hui, sans carte bancaire.";
  const price = typeof input.priceCents === "number" &&
      Number.isInteger(input.priceCents) && input.priceCents > 0
    ? `À la fin de l’essai, l’abonnement coûte ${
      euros(input.priceCents)
    } par an pour tout le club, quel que soit le nombre de joueurs. Rien n’est prélevé tout seul.`
    : "À la fin de l’essai, l’abonnement est annuel, pour tout le club, quel que soit le nombre de joueurs. Rien n’est prélevé tout seul.";
  const base = (input.appUrl ?? "").trim().replace(/\/+$/, "");
  return {
    subject: "Ton club est sur Petit Filet : 3 choses à faire cette semaine",
    text: [
      `Salut ${input.firstName},`,
      "",
      `${input.clubName} est créé. ${trial}`,
      "",
      ...(input.username
        ? [`Ton identifiant pour te connecter : ${input.username}`, ""]
        : []),
      "D’abord, confirme ton adresse e-mail (lien valable 24 heures) :",
      input.confirmLink,
      "",
      "Ensuite, pour que ça prenne avec l’équipe, 3 étapes suffisent :",
      "1. Ouvre la saison : Paramètres, puis Saison. Sans elle, aucun match ne peut être créé.",
      "2. Crée le prochain match : date, lieu, adversaire.",
      "3. Invite tes joueurs : envoie le lien d’invitation (Paramètres, puis Effectif) dans le groupe WhatsApp du club. Chacun répond présent ou absent.",
      "",
      price,
      "",
      `Une question ? Écris à ${input.contactEmail}.`,
      "",
      "Petit Filet",
      ...(base ? [base] : []),
      "",
      "Si tu n’es pas à l’origine de cette inscription, ignore simplement ce message.",
    ].join("\n"),
  };
}
