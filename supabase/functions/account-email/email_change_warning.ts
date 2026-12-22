// E-mail envoyé à l'adresse actuelle d'un compte quand quelqu'un demande à la
// remplacer. Le propriétaire est prévenu avant que la nouvelle adresse serve :
// s'il change son mot de passe, la demande est annulée (confirm_contact_email).

/** « samih@exemple.fr » → « sa***@exemple.fr » : assez pour se reconnaître. */
export function maskEmail(email: string): string {
  const at = email.lastIndexOf("@");
  if (at < 1) return "***";
  return `${email.slice(0, Math.min(2, at - 1))}***${email.slice(at)}`;
}

export function emailChangeWarningMail(
  newEmail: string,
  contactEmail: string,
  appUrl = "",
): { subject: string; text: string } {
  const base = appUrl.trim().replace(/\/+$/, "");
  return {
    subject: "Changement d’adresse demandé sur ton compte",
    text: [
      "Bonjour,",
      "",
      `Quelqu’un vient de demander à remplacer l’adresse e-mail de ton compte Petit Filet par ${maskEmail(newEmail)}.`,
      "Elle remplacera celle-ci dès qu’elle sera confirmée.",
      "",
      "C’est toi ? Tu n’as rien à faire.",
      "",
      `Ce n’est pas toi ? Choisis tout de suite un nouveau mot de passe avec « Mot de passe oublié »${
        base ? ` sur ${base}` : ""
      } : la demande sera annulée et les autres appareils seront déconnectés.`,
      `Besoin d’aide : ${contactEmail}.`,
    ].join("\n"),
  };
}
