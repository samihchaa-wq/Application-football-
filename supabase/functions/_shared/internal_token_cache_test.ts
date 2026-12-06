import {
  bodySha256,
  internalCallSignature,
  internalCallSignatureV2,
} from "./internal_call.ts";
import {
  resetInternalTokenCache,
  verifyInternalCallCached,
} from "./internal_token_cache.ts";

function assertEquals<T>(actual: T, expected: T, message?: string): void {
  if (!Object.is(actual, expected)) {
    throw new Error(message ?? `Expected ${expected}, received ${actual}`);
  }
}

const CLUB = "11111111-1111-4111-8111-111111111111";

async function request(token: string, fn = "send-push", club = CLUB) {
  const timestamp = Math.floor(Date.now() / 1000);
  const body = '{"kind":"test"}';
  return new Request("https://f/x", {
    method: "POST",
    headers: {
      "x-club-id": club,
      "x-push-timestamp": String(timestamp),
      "x-push-signature-v2": await internalCallSignatureV2(
        token,
        fn,
        club,
        timestamp,
        await bodySha256(body),
      ),
    },
    body,
  });
}

Deno.test("jeton interne : une signature valide passe, la base est lue une fois", async () => {
  resetInternalTokenCache();
  let reads = 0;
  const fetchToken = async () => (reads++, "secret-token");
  const clock = () => 1_000;
  assertEquals(
    await verifyInternalCallCached(await request("secret-token"), "send-push", fetchToken, clock),
    true,
  );
  assertEquals(
    await verifyInternalCallCached(await request("secret-token"), "send-push", fetchToken, clock),
    true,
  );
  assertEquals(reads, 1);
});

Deno.test("jeton interne : sans signature ou mal formée, aucune lecture de base", async () => {
  resetInternalTokenCache();
  let reads = 0;
  const fetchToken = async () => (reads++, "secret-token");
  for (const sig of [null, "", "abc", "z".repeat(64)]) {
    const headers = new Headers({ "x-club-id": CLUB });
    if (sig !== null) headers.set("x-push-signature-v2", sig);
    assertEquals(
      await verifyInternalCallCached(new Request("https://f/x", { headers }), "send-push", fetchToken),
      false,
    );
  }
  assertEquals(reads, 0);
});

Deno.test("jeton interne : un flot de fausses signatures ne relit la base qu'une fois par 15 s", async () => {
  resetInternalTokenCache();
  let reads = 0;
  const fetchToken = async () => (reads++, "secret-token");
  let t = 0;
  const clock = () => t;
  const fake = await request("mauvais-jeton");
  for (let i = 0; i < 500; i++) {
    t += 10; // 5 s au total
    assertEquals(await verifyInternalCallCached(fake, "send-push", fetchToken, clock), false);
  }
  assertEquals(reads, 1);
  t += 20_000;
  assertEquals(await verifyInternalCallCached(fake, "send-push", fetchToken, clock), false);
  assertEquals(reads, 2);
});

Deno.test("jeton interne : suit une rotation du mot de passe, refuse une autre fonction", async () => {
  resetInternalTokenCache();
  let token = "ancien";
  const fetchToken = async () => token;
  let t = 0;
  const clock = () => t;
  assertEquals(await verifyInternalCallCached(await request("ancien"), "send-push", fetchToken, clock), true);
  token = "nouveau";
  t += 20_000;
  assertEquals(await verifyInternalCallCached(await request("nouveau"), "send-push", fetchToken, clock), true);
  assertEquals(
    await verifyInternalCallCached(await request("nouveau", "send-push"), "account-email", fetchToken, clock),
    false,
  );
});

Deno.test("jeton interne : l'ancienne signature seule est refusée sans lire la base", async () => {
  resetInternalTokenCache();
  let reads = 0;
  const fetchToken = async () => (reads++, "secret-token");
  const req = new Request("https://f/x", {
    method: "POST",
    headers: {
      "x-club-id": CLUB,
      "x-push-signature": await internalCallSignature("secret-token", "send-push", CLUB),
    },
  });
  assertEquals(await verifyInternalCallCached(req, "send-push", fetchToken), false);
  assertEquals(reads, 0);
});

Deno.test("jeton interne : corps déjà lu, la signature passe avec le texte fourni", async () => {
  resetInternalTokenCache();
  const req = await request("secret-lu");
  await req.text();
  const ok = await verifyInternalCallCached(
    req,
    "send-push",
    () => Promise.resolve("secret-lu"),
    Date.now,
    '{"kind":"test"}',
  );
  assertEquals(ok, true);
});
