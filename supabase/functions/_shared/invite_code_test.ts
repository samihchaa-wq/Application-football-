import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { inviteCodeFailureMessage } from "./invite_code.ts";

Deno.test("code expiré, épuisé, fermé ou inconnu : chacun son message", () => {
  assertStringIncludes(inviteCodeFailureMessage("expired"), "a expiré");
  assertStringIncludes(inviteCodeFailureMessage("exhausted"), "trop de fois");
  assertStringIncludes(inviteCodeFailureMessage("inactive"), "fermée");
  assertEquals(
    inviteCodeFailureMessage("unknown"),
    "Code d’invitation inconnu. Vérifie-le avec ton club.",
  );
  assertEquals(
    inviteCodeFailureMessage(null),
    "Code d’invitation inconnu. Vérifie-le avec ton club.",
  );
});
