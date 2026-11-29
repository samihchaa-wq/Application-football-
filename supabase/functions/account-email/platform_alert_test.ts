import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { parsePlatformAlert, platformAlertMail } from "./platform_alert.ts";

const valid = {
  recipient: "Editeur@Example.fr",
  subject: "Litige\nde carte",
  text: "Un client conteste un paiement.",
};

Deno.test("lit une demande valide, adresse en minuscules, objet sur une ligne", () => {
  const alert = parsePlatformAlert(valid);
  assertEquals(alert?.recipient, "editeur@example.fr");
  assertEquals(alert?.subject, "Litige de carte");
});

Deno.test("refuse une adresse invalide ou un contenu vide", () => {
  assertEquals(parsePlatformAlert({ ...valid, recipient: "x" }), null);
  assertEquals(parsePlatformAlert({ ...valid, subject: " " }), null);
  assertEquals(parsePlatformAlert({ ...valid, text: "" }), null);
});

Deno.test("l'e-mail porte l'objet préfixé et le lien vers « À faire »", () => {
  const mail = platformAlertMail(parsePlatformAlert(valid)!, "https://app.example/");
  assertEquals(mail.subject, "[Petit Filet] Litige de carte");
  assertStringIncludes(mail.text, "https://app.example/#/control");
});
