import "./weather_refresh_test.ts";

import {
  classifyPushFailure,
  describePushError,
  executePushDelivery,
  executeValidatedPushDelivery,
  invalidPushSubscriptionReason,
  isAllowedPushEndpoint,
  MAX_PUSH_DELIVERY_ATTEMPTS,
  LIVE_PUSH_DELIVERY_TTL_SECONDS,
  PUSH_DELIVERY_TTL_SECONDS,
  pushRetryDelayMs,
} from "./delivery_policy.ts";

function assertEquals<T>(actual: T, expected: T, message?: string): void {
  if (!Object.is(actual, expected)) {
    throw new Error(
      message ?? `Expected ${String(expected)}, received ${String(actual)}`,
    );
  }
}

Deno.test("classe les abonnements supprimés comme expirés", () => {
  assertEquals(classifyPushFailure(404), "expired");
  assertEquals(classifyPushFailure(410), "expired");
});

Deno.test("classe les erreurs temporaires comme relançables", () => {
  for (const status of [null, 408, 425, 429, 500, 502, 503, 504]) {
    assertEquals(classifyPushFailure(status), "retryable");
  }
});

Deno.test("ne relance pas les refus permanents", () => {
  for (const status of [400, 401, 403, 422]) {
    assertEquals(classifyPushFailure(status), "permanent");
  }
});

Deno.test("réussit au second essai après une erreur temporaire", async () => {
  let calls = 0;
  const waits: number[] = [];

  const outcome = await executePushDelivery(
    async () => {
      calls += 1;
      if (calls === 1) throw { statusCode: 503 };
      return { statusCode: 201 };
    },
    { sleep: (milliseconds) => {
      waits.push(milliseconds);
      return Promise.resolve();
    } },
  );

  assertEquals(outcome.success, true);
  assertEquals(outcome.attempts, 2);
  assertEquals(calls, 2);
  assertEquals(waits.length, 1);
  assertEquals(waits[0], pushRetryDelayMs(1));
});

Deno.test("un abonnement créé avec une autre clé d'envoi est retiré", () => {
  assertEquals(
    classifyPushFailure(400, '{"reason":"VapidPkHashMismatch"}'),
    "expired",
  );
  assertEquals(
    classifyPushFailure(
      403,
      "the VAPID credentials in the authorization header do not correspond " +
        "to the credentials used to create the subscriptions.",
    ),
    "expired",
  );
  // Les autres refus restent permanents : l'abonnement n'est pas en cause.
  assertEquals(classifyPushFailure(400, '{"reason":"BadJwtToken"}'), "permanent");
  assertEquals(classifyPushFailure(403, "forbidden"), "permanent");
  assertEquals(classifyPushFailure(500, "VapidPkHashMismatch"), "retryable");
});

Deno.test("le refus Apple pour mauvaise clé supprime l'abonnement sans relance", async () => {
  let calls = 0;
  const outcome = await executePushDelivery(async () => {
    calls += 1;
    throw { statusCode: 400, body: '{"reason":"VapidPkHashMismatch"}' };
  });
  assertEquals(calls, 1);
  if (outcome.success) throw new Error("Expected a failed delivery");
  assertEquals(outcome.failureClass, "expired");
});

Deno.test("supprime sans relance un endpoint expiré", async () => {
  let calls = 0;

  const outcome = await executePushDelivery(async () => {
    calls += 1;
    throw { statusCode: 410 };
  });

  assertEquals(outcome.success, false);
  assertEquals(outcome.attempts, 1);
  assertEquals(calls, 1);
  if (outcome.success) throw new Error("Expected a failed delivery");
  assertEquals(outcome.failureClass, "expired");
});

Deno.test("arrête la relance après la limite", async () => {
  let calls = 0;

  const outcome = await executePushDelivery(
    async () => {
      calls += 1;
      throw new Error("network unavailable");
    },
    { sleep: () => Promise.resolve() },
  );

  assertEquals(outcome.success, false);
  assertEquals(outcome.attempts, MAX_PUSH_DELIVERY_ATTEMPTS);
  assertEquals(calls, MAX_PUSH_DELIVERY_ATTEMPTS);
  if (outcome.success) throw new Error("Expected a failed delivery");
  assertEquals(outcome.failureClass, "retryable");
});

Deno.test(
  "un appareil injoignable garde sa notification vingt-quatre heures",
  () => {
    // Une heure laissait perdre définitivement l'ouverture des disponibilités
    // à qui avait son téléphone coupé au mauvais moment, sans que rien ne le
    // signale : le journal d'envoi affiche un succès dans les deux cas.
    assertEquals(PUSH_DELIVERY_TTL_SECONDS, 86_400);
  },
);


function base64Url(bytes: number[]): string {
  return btoa(String.fromCharCode(...bytes))
    .replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
}

function validWebPushKeys() {
  return {
    endpoint: "https://web.push.apple.com/abc123",
    p256dh: base64Url([4, ...Array(64).fill(42)]),
    auth: base64Url(Array(16).fill(7)),
  };
}

Deno.test("accepte les clés Web Push ayant le format navigateur P-256", () => {
  assertEquals(invalidPushSubscriptionReason(validWebPushKeys()), null);
});

Deno.test("rejette les p256dh incorrects et les secrets auth malformés", () => {
  const valid = validWebPushKeys();
  for (const invalid of [
    { ...valid, p256dh: "" },
    { ...valid, p256dh: "not-a-valid-key" },
    { ...valid, p256dh: base64Url([4, ...Array(63).fill(1)]) },
    { ...valid, p256dh: base64Url([3, ...Array(64).fill(1)]) },
    { ...valid, auth: "!!!" },
    { ...valid, auth: base64Url(Array(15).fill(7)) },
  ]) {
    if (invalidPushSubscriptionReason(invalid) === null) {
      throw new Error("Expected invalid Web Push keys to be rejected");
    }
  }
});

Deno.test("ne contacte pas le service push pour un abonnement impossible", async () => {
  let called = 0;
  const outcome = await executeValidatedPushDelivery(
    { ...validWebPushKeys(), p256dh: "bad" },
    async () => {
      called++;
      return { statusCode: 201 };
    },
  );
  assertEquals(outcome.success, false);
  assertEquals(outcome.attempts, 0);
  assertEquals(called, 0);
  if (!outcome.success) {
    assertEquals(outcome.failureClass, "expired");
    assertEquals(outcome.statusCode, null);
  }
});

Deno.test("préserve la livraison d'une souscription bien formée", async () => {
  let called = 0;
  const outcome = await executeValidatedPushDelivery(
    validWebPushKeys(),
    async () => {
      called++;
      return { statusCode: 201 };
    },
  );
  assertEquals(outcome.success, true);
  assertEquals(outcome.attempts, 1);
  assertEquals(called, 1);
});

Deno.test("la raison donnée par Apple est gardée dans le journal", () => {
  const error = Object.assign(new Error("Received unexpected response code"), {
    statusCode: 400,
    body: '{"reason":"BadJwtToken"}\n',
  });
  assertEquals(
    describePushError(error),
    'Received unexpected response code · réponse du service : {"reason":"BadJwtToken"}',
  );
});

Deno.test("sans corps de réponse, le message reste tel quel et borné", () => {
  assertEquals(describePushError(new Error("timeout")), "timeout");
  assertEquals(describePushError("x".repeat(800)).length, 500);
});

Deno.test("n'accepte que les vrais services push des navigateurs", () => {
  for (
    const ok of [
      "https://fcm.googleapis.com/fcm/send/abc",
      "https://updates.push.services.mozilla.com/wpush/v2/abc",
      "https://web.push.apple.com/abc",
      "https://wns2-par02p.notify.windows.com/w/?token=abc",
    ]
  ) {
    assertEquals(isAllowedPushEndpoint(ok), true, ok);
  }
  for (
    const bad of [
      "http://fcm.googleapis.com/fcm/send/abc",
      "https://evil.example/push",
      "https://169.254.169.254/latest/meta-data",
      "https://localhost/x",
      "https://fcm.googleapis.com@evil.example/x",
      "https://fcm.googleapis.com:8443/x",
      "https://user:pw@web.push.apple.com/x",
      "https://push.apple.com.evil.example/x",
      "https://evilpush.apple.com.evil.example/x",
      "https://push.apple.com/x",
      "javascript:alert(1)",
      "",
      "not a url",
    ]
  ) {
    assertEquals(isAllowedPushEndpoint(bad), false, bad);
  }
  assertEquals(isAllowedPushEndpoint(null), false);
});

Deno.test("ne contacte jamais une adresse push hors liste", async () => {
  let called = 0;
  const outcome = await executeValidatedPushDelivery(
    { ...validWebPushKeys(), endpoint: "https://evil.example/x" },
    async () => {
      called++;
      return { statusCode: 201 };
    },
  );
  assertEquals(outcome.success, false);
  assertEquals(called, 0);
  if (!outcome.success) assertEquals(outcome.failureClass, "expired");
});

Deno.test("une alerte de match en direct expire en quelques minutes", () => {
  assertEquals(LIVE_PUSH_DELIVERY_TTL_SECONDS, 180);
});
