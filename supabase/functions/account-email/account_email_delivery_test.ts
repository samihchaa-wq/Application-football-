import { assertEquals } from "jsr:@std/assert@1";
import { deliveryStatus, sendToAll } from "./account_email.ts";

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
