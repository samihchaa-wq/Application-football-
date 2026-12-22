import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { frenchDate, welcomeMail } from "./welcome_mail.ts";

const base = {
  firstName: "Karim",
  clubName: "FC Les Oliviers",
  confirmLink: "https://app.petitfilet.fr/#/auth/confirm-email?token=abc",
  contactEmail: "contact@petitfilet.fr",
  appUrl: "https://app.petitfilet.fr/",
};

Deno.test("date de fin d'essai en français, heure de Paris", () => {
  // 23 h 30 UTC le 19 = déjà le 20 à Paris.
  assertEquals(frenchDate(new Date("2027-01-19T23:30:00Z")), "20 janvier 2027");
});

Deno.test("l'e-mail d'accueil contient le lien, l'essai, le prix et les 3 étapes", () => {
  const mail = welcomeMail({
    ...base,
    trialEndsAt: new Date("2027-01-20T10:00:00Z"),
    priceCents: 7900,
  });
  assertStringIncludes(mail.subject, "Ton club est sur Petit Filet");
  assertStringIncludes(mail.text, "Salut Karim,");
  assertStringIncludes(mail.text, "FC Les Oliviers est créé.");
  assertStringIncludes(mail.text, "jusqu’au 20 janvier 2027");
  assertStringIncludes(mail.text, base.confirmLink);
  assertStringIncludes(mail.text, "79 € par an pour tout le club");
  assertStringIncludes(mail.text, "1. Ouvre la saison");
  assertStringIncludes(mail.text, "2. Crée le prochain match");
  assertStringIncludes(mail.text, "3. Invite tes joueurs");
  assert(!mail.text.includes("carton"));
  assertStringIncludes(mail.text, "Écris à contact@petitfilet.fr.");
  assertStringIncludes(mail.text, "\nhttps://app.petitfilet.fr\n");
});

Deno.test("sans date ni prix lisibles, l'e-mail reste juste", () => {
  const mail = welcomeMail({ ...base, trialEndsAt: null, priceCents: null });
  assertStringIncludes(mail.text, "Ton essai gratuit commence aujourd’hui");
  assert(!mail.text.includes("undefined"));
  assert(!mail.text.includes("null"));
  assert(!mail.text.includes("€"));
});

Deno.test("l'e-mail d'accueil rappelle l'identifiant de connexion", () => {
  const mail = welcomeMail({ ...base, username: "karimd" });
  assertStringIncludes(mail.text, "Ton identifiant pour te connecter : karimd");
  assert(!welcomeMail({ ...base }).text.includes("identifiant pour"));
});
