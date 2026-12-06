import {
  assert,
  assertEquals,
  assertFalse,
} from "jsr:@std/assert@1.0.13";
import {
  internalCallSignature,
  internalCallSignatureV2,
  verifyInternalCall,
} from "./internal_call.ts";

const CLUB = "00000000-0000-0000-0000-000000000001";

// Valeurs calculées indépendamment (HMAC-SHA256, clé « secret ») et reprises
// dans le test de la base : les deux côtés doivent signer à l'identique.
const SEND_PUSH_CLUB =
  "d3b9f952dbad38be36c72a87896de7dcd6ee179caa8a83be9a2f2f17f575d6ab";
const ACCOUNT_EMAIL_NO_CLUB =
  "3b726fad1e4fa03266cf00188067331425a5278adcd28bf4bc96ddbae6b9e606";

function request(headers: Record<string, string>): Request {
  return new Request("https://example.invalid/functions/v1/send-push", {
    method: "POST",
    headers,
  });
}

Deno.test("la signature est la même que celle calculée par la base", async () => {
  assertEquals(
    await internalCallSignature("secret", "send-push", CLUB),
    SEND_PUSH_CLUB,
  );
  assertEquals(
    await internalCallSignature("secret", "account-email", ""),
    ACCOUNT_EMAIL_NO_CLUB,
  );
});

Deno.test("l'ancienne signature (sans heure) n'est plus acceptée", async () => {
  assertFalse(
    await verifyInternalCall(
      request({ "x-push-signature": SEND_PUSH_CLUB, "x-club-id": CLUB }),
      "secret",
      "send-push",
    ),
  );
  assertFalse(
    await verifyInternalCall(
      request({ "x-push-signature": ACCOUNT_EMAIL_NO_CLUB }),
      "secret",
      "account-email",
    ),
  );
});

Deno.test("le mot de passe brut seul n'est plus accepté", async () => {
  assertFalse(
    await verifyInternalCall(
      request({ "x-push-token": "secret", "x-club-id": CLUB }),
      "secret",
      "send-push",
    ),
  );
});

// Signature horodatée (audit S02). Valeur calculée indépendamment : HMAC-SHA256,
// clé « secret », texte
// « send-push|<club>|1700000000|<SHA-256 de {"kind":"test"}> ».
const BODY = '{"kind":"test"}';
const BODY_HASH =
  "12aaed84d588265b7ffe1b482a573a47e271256da638c627b78b38b4606fd1ba";
const V2_SIGNATURE =
  "885d0d18f22265f876f491fc3c18202b17c30530489a830aca46a2a0c0c1ae39";
const TIMESTAMP = 1700000000;

function signedRequest(
  overrides: Record<string, string> = {},
  body = BODY,
): Request {
  return new Request("https://example.invalid/functions/v1/send-push", {
    method: "POST",
    headers: {
      "x-push-signature-v2": V2_SIGNATURE,
      "x-push-timestamp": String(TIMESTAMP),
      "x-club-id": CLUB,
      ...overrides,
    },
    body,
  });
}

Deno.test("la signature horodatée est celle calculée indépendamment", async () => {
  assertEquals(
    await internalCallSignatureV2("secret", "send-push", CLUB, TIMESTAMP, BODY_HASH),
    V2_SIGNATURE,
  );
});

Deno.test("une signature horodatée récente est acceptée", async () => {
  assert(
    await verifyInternalCall(signedRequest(), "secret", "send-push", () => TIMESTAMP + 30),
  );
});

Deno.test("une signature horodatée de plus de 60 s est refusée", async () => {
  assertFalse(
    await verifyInternalCall(signedRequest(), "secret", "send-push", () => TIMESTAMP + 61),
  );
});

Deno.test("une signature horodatée ne vaut pas pour un autre contenu", async () => {
  assertFalse(
    await verifyInternalCall(
      signedRequest({}, '{"kind":"autre"}'),
      "secret",
      "send-push",
      () => TIMESTAMP,
    ),
  );
});

Deno.test("une signature horodatée avec une autre heure est refusée", async () => {
  assertFalse(
    await verifyInternalCall(
      signedRequest({ "x-push-timestamp": String(TIMESTAMP + 1) }),
      "secret",
      "send-push",
      () => TIMESTAMP,
    ),
  );
});

Deno.test("la signature horodatée présente empêche de retomber sur l'ancienne", async () => {
  assertFalse(
    await verifyInternalCall(
      signedRequest({
        "x-push-signature-v2": "0".repeat(64),
        "x-push-signature": SEND_PUSH_CLUB,
      }),
      "secret",
      "send-push",
      () => TIMESTAMP,
    ),
  );
});

Deno.test("la signature horodatée d'un club ne vaut pas pour un autre club", async () => {
  assertFalse(
    await verifyInternalCall(
      signedRequest({ "x-club-id": "00000000-0000-0000-0000-000000000002" }),
      "secret",
      "send-push",
      () => TIMESTAMP,
    ),
  );
});

Deno.test("la signature horodatée d'une fonction ne vaut pas pour une autre", async () => {
  assertFalse(
    await verifyInternalCall(signedRequest(), "secret", "account-email", () => TIMESTAMP),
  );
});

Deno.test("sans mot de passe configuré, rien n'est accepté", async () => {
  assertFalse(
    await verifyInternalCall(signedRequest(), "", "send-push", () => TIMESTAMP),
  );
});

Deno.test("corps déjà lu : la signature se vérifie avec le texte fourni (bug account-email 500)", async () => {
  const req = signedRequest();
  await req.text(); // comme la fonction, qui lit le corps avant de vérifier
  assert(
    await verifyInternalCall(req, "secret", "send-push", () => TIMESTAMP + 30, BODY),
  );
  assertFalse(
    await verifyInternalCall(
      req,
      "secret",
      "send-push",
      () => TIMESTAMP + 30,
      '{"kind":"autre"}',
    ),
  );
});
