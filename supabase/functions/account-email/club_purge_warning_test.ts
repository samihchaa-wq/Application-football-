import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { clubPurgeWarningMail, parseClubPurgeWarning } from "./club_purge_warning.ts";

Deno.test("demande valide : adresses nettoyées et dédoublonnées", () => {
  const parsed = parseClubPurgeWarning({
    recipients: ["Coach@Example.com", "coach@example.com", "pas-un-mail"],
    club_name: "AS Test",
    purge_on: "06/01/2030",
  });
  assertEquals(parsed, {
    recipients: ["coach@example.com"],
    clubName: "AS Test",
    purgeOn: "06/01/2030",
  });
});

Deno.test("demande incomplète ou mal formée : refusée", () => {
  assertEquals(parseClubPurgeWarning({ recipients: [], club_name: "A", purge_on: "06/01/2030" }), null);
  assertEquals(parseClubPurgeWarning({ recipients: ["a@b.fr"], club_name: "", purge_on: "06/01/2030" }), null);
  assertEquals(parseClubPurgeWarning({ recipients: ["a@b.fr"], club_name: "A", purge_on: "2030-01-06" }), null);
});

Deno.test("le message donne la date d'effacement et le lien de paiement", () => {
  const mail = clubPurgeWarningMail(
    { recipients: ["a@b.fr"], clubName: "AS Test", purgeOn: "06/01/2030" },
    "contact@example.com",
    "https://app.example.com/",
  );
  assertStringIncludes(mail.text, "06/01/2030");
  assertStringIncludes(mail.text, "https://app.example.com/#/admin/abonnement");
  assertStringIncludes(mail.text, "contact@example.com");
});
