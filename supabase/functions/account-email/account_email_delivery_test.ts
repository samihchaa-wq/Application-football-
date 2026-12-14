import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { deliveryStatus, sendToAll, textToHtml } from "./account_email.ts";

Deno.test("sendToAll compte les envois réussis et continue après un échec", async () => {
  const errors: unknown[] = [];
  const sent = await sendToAll(
    ["a@club.test", "b@club.test", "c@club.test"],
    (recipient) =>
      recipient === "b@club.test"
        ? Promise.reject(new Error("refusé"))
        : Promise.resolve(),
    (error) => errors.push(error),
  );
  assertEquals(sent, 2);
  assertEquals(errors.length, 1);
});

Deno.test("deliveryStatus : 502 seulement si personne n'a été joint", () => {
  assertEquals(deliveryStatus(0, 2), 502);
  assertEquals(deliveryStatus(1, 2), 200);
  assertEquals(deliveryStatus(2, 2), 200);
  assertEquals(deliveryStatus(0, 0), 200);
});

Deno.test("textToHtml rend les adresses web cliquables et échappe le reste", () => {
  const html = textToHtml(
    "Ouvre <ce> lien :\nhttps://app.petitfilet.fr/#/auth/confirm-email?token=a&b=1\nMerci",
  );
  assertStringIncludes(
    html,
    '<a href="https://app.petitfilet.fr/#/auth/confirm-email?token=a&amp;b=1">',
  );
  assertStringIncludes(html, "Ouvre &lt;ce&gt; lien :<br>");
});
