import { assert, assertStringIncludes } from "jsr:@std/assert@1";
import { emailAlreadyUsedMail } from "./account_email.ts";

Deno.test("l'e-mail « adresse déjà utilisée » donne l'identifiant, sans lien de confirmation", () => {
  const mail = emailAlreadyUsedMail("karimd", "https://app.petitfilet.fr/");
  assertStringIncludes(mail.text, "Ton identifiant : karimd");
  assertStringIncludes(mail.text, "https://app.petitfilet.fr");
  assertStringIncludes(mail.text, "Mot de passe oublié");
  assert(!mail.text.includes("confirm-email"));
});
