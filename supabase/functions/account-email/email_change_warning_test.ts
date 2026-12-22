import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { emailChangeWarningMail, maskEmail } from "./email_change_warning.ts";

Deno.test("l'adresse demandée est masquée, le domaine reste lisible", () => {
  assertEquals(maskEmail("samih@exemple.fr"), "sa***@exemple.fr");
  assertEquals(maskEmail("ab@exemple.fr"), "a***@exemple.fr");
  assertEquals(maskEmail("a@exemple.fr"), "***@exemple.fr");
  assertEquals(maskEmail("pas-une-adresse"), "***");
});

Deno.test("l'alerte dit quoi faire si la demande ne vient pas du propriétaire", () => {
  const mail = emailChangeWarningMail(
    "pirate@exemple.fr",
    "contact@example.com",
    "https://app.example.com/",
  );
  assertStringIncludes(mail.text, "pi***@exemple.fr");
  assertEquals(mail.text.includes("pirate@exemple.fr"), false);
  assertStringIncludes(mail.text, "« Mot de passe oublié » sur https://app.example.com :");
  assertStringIncludes(mail.text, "contact@example.com");
});
