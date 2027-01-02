import { createStripeWebhookHandler } from "./handler.ts";
import { stripeSignatureFor, verifyStripeSignature } from "./signature.ts";

function assertEquals(actual: unknown, expected: unknown): void {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
    );
  }
}

const SECRET = "whsec_test_secret";
const NOW = 1_800_000_000;

function fixture(
  rpcError: unknown = null,
  stripeApi: (url: string) => Response = () =>
    new Response(
      JSON.stringify({
        latest_charge: {
          receipt_url: "https://pay.stripe.com/receipts/r1",
          balance_transaction: { fee: 136 },
        },
      }),
    ),
  env = { url: "http://kong:8000", key: "sk_test_x" },
) {
  const calls: unknown[] = [];
  const handler = createStripeWebhookHandler({
    fetch: ((url: string) => {
      calls.push({ stripeApi: url });
      return Promise.resolve(stripeApi(url));
    }) as typeof fetch,
    // deno-lint-ignore no-explicit-any
    createClient: ((_url: string, key: string) => ({
      rpc: (name: string, args: unknown) => {
        calls.push({ key, name, args });
        // Les traces d'événements ne sont jamais en erreur dans ces tests.
        const error = name === "stripe_log_event"
          ? null
          : typeof rpcError === "function"
          ? rpcError(name)
          : rpcError;
        return Promise.resolve({ data: { already_recorded: false }, error });
      },
    })) as any,
    getEnv: (name) =>
      ({
        STRIPE_WEBHOOK_SECRET: SECRET,
        SUPABASE_URL: env.url,
        SUPABASE_SERVICE_ROLE_KEY: "service-key",
        STRIPE_SECRET_KEY: env.key,
      })[name],
    nowSeconds: () => NOW,
  });
  return { handler, calls };
}

async function signedRequest(
  event: unknown,
  { timestamp = NOW, secret = SECRET } = {},
): Promise<Request> {
  const body = JSON.stringify(event);
  const signature = await stripeSignatureFor(secret, String(timestamp), body);
  return new Request("https://example.test", {
    method: "POST",
    headers: { "Stripe-Signature": `t=${timestamp},v1=${signature}` },
    body,
  });
}

const paidEvent = {
  id: "evt_1",
  livemode: false,
  type: "checkout.session.completed",
  data: {
    object: {
      id: "cs_test_1",
      client_reference_id: "11111111-1111-1111-1111-111111111111",
      payment_status: "paid",
      amount_total: 7505,
      currency: "eur",
      payment_intent: "pi_1",
    },
  },
};

Deno.test("un paiement signé est enregistré, puis ses frais et son reçu", async () => {
  const { handler, calls } = fixture();
  const response = await handler(await signedRequest(paidEvent));
  assertEquals(response.status, 200);
  assertEquals(calls[0], {
    key: "service-key",
    name: "stripe_record_card_payment",
    args: {
      p_checkout_id: "11111111-1111-1111-1111-111111111111",
      p_session_id: "cs_test_1",
      p_amount_cents: 7505,
      p_currency: "eur",
    },
  });
  assertEquals(
    calls[1],
    {
      stripeApi:
        "https://api.stripe.com/v1/payment_intents/pi_1?expand[]=latest_charge.balance_transaction",
    },
  );
  assertEquals(calls[2], {
    key: "service-key",
    name: "stripe_attach_card_details",
    args: {
      p_session_id: "cs_test_1",
      p_payment_intent_id: "pi_1",
      p_fee_cents: 136,
      p_receipt_url: "https://pay.stripe.com/receipts/r1",
    },
  });
  assertEquals((calls[3] as { name: string }).name, "stripe_log_event");
});

for (const [label, failure] of [
  ["indisponibilité", () => new Response("{}", { status: 503 })],
  ["réseau", () => { throw new Error("offline"); }],
  ["détail en attente", () => Response.json({ latest_charge: { balance_transaction: null } })],
  ["frais invalides", () => Response.json({ latest_charge: { balance_transaction: { fee: -1 } } })],
] as const) {
  Deno.test(`frais à compléter (${label}) puis rapprochés sur la même session`, async () => {
    let count = 0;
    const { handler, calls } = fixture(null, () => {
      if (++count === 1) return failure();
      return Response.json({ latest_charge: { balance_transaction: { fee: 144 } } });
    });
    const first = await handler(await signedRequest(paidEvent));
    assertEquals(first.status, 503);
    const second = await handler(await signedRequest(paidEvent));
    assertEquals(second.status, 200);
    const writes = (calls as { name?: string; args: Record<string, unknown> }[])
      .filter((c) => c.name);
    const args = (name: string) => writes.filter((c) => c.name === name).map((c) => c.args);
    assertEquals(args("stripe_record_card_payment").map((a) => a.p_session_id), ["cs_test_1", "cs_test_1"]);
    assertEquals(args("stripe_attach_card_details").map((a) =>
      [a.p_payment_intent_id, a.p_fee_cents]), [["pi_1", null], ["pi_1", 144]]);
    assertEquals(args("stripe_log_event").map((a) => [a.p_event_id, a.p_ok]),
      [["evt_1", false], ["evt_1", true]]);
  });
}

Deno.test("commission de zéro confirmée sans nouvelle livraison", async () => {
  const { handler, calls } = fixture(null, () =>
    Response.json({ latest_charge: { balance_transaction: { fee: 0 } } })
  );
  assertEquals((await handler(await signedRequest(paidEvent))).status, 200);
  assertEquals((calls[2] as { args: { p_fee_cents: number } }).args.p_fee_cents, 0);
});

Deno.test("référence absente signalée sans relance du même objet", async () => {
  const { handler, calls } = fixture();
  const event = { ...paidEvent, data: { object: { ...paidEvent.data.object, payment_intent: null } } };
  assertEquals((await handler(await signedRequest(event))).status, 200);
  assertEquals((calls[1] as { args: { p_ok: boolean } }).args.p_ok, false);
});

Deno.test("référence du paiement non enregistrée : Stripe doit relancer", async () => {
  const { handler, calls } = fixture((name: string) =>
    name === "stripe_attach_card_details" ? { message: "coupure" } : null
  );
  const response = await handler(await signedRequest(paidEvent));
  assertEquals(response.status, 500);
  // L'échec est tracé pour le Gestionnaire.
  const log = calls.at(-1) as { name: string; args: { p_ok: boolean } };
  assertEquals([log.name, log.args.p_ok], ["stripe_log_event", false]);
});

Deno.test("un remboursement Stripe est enregistré", async () => {
  const { handler, calls } = fixture();
  const response = await handler(
    await signedRequest({
      livemode: false,      id: "evt_2",
      type: "refund.created",
      data: {
        object: {
          id: "re_1",
          amount: 1000,
          payment_intent: "pi_1",
          reason: "requested_by_customer",
          status: "succeeded",
        },
      },
    }),
  );
  assertEquals(response.status, 200);
  assertEquals(calls[0], {
    key: "service-key",
    name: "stripe_record_refund",
    args: {
      p_payment_intent_id: "pi_1",
      p_refund_id: "re_1",
      p_amount_cents: 1000,
      p_reason: "Demande du client",
    },
  });
});

Deno.test("confirmé plus tard, un remboursement garde le motif saisi", async () => {
  const { handler, calls } = fixture();
  await handler(
    await signedRequest({
      livemode: false,      id: "evt_2b",
      type: "refund.updated",
      data: {
        object: {
          id: "re_1b",
          amount: 1000,
          payment_intent: "pi_1",
          reason: "requested_by_customer",
          status: "succeeded",
          metadata: { reason: "Geste commercial" },
        },
      },
    }),
  );
  assertEquals(
    (calls[0] as { args: { p_reason: string } }).args.p_reason,
    "Geste commercial",
  );
});

Deno.test("un remboursement échoué est ignoré", async () => {
  const { handler, calls } = fixture();
  await handler(
    await signedRequest({
      livemode: false,      id: "evt_3",
      type: "refund.updated",
      data: { object: { id: "re_2", amount: 10, payment_intent: "pi_1", status: "failed" } },
    }),
  );
  assertEquals(
    calls.filter((call) => (call as { name?: string }).name === "stripe_record_refund"),
    [],
  );
});

Deno.test("une contestation devient une alerte", async () => {
  const { handler, calls } = fixture();
  const response = await handler(
    await signedRequest({
      livemode: false,      id: "evt_4",
      type: "charge.dispute.created",
      data: {
        object: {
          id: "dp_1",
          amount: 7505,
          payment_intent: "pi_1",
          reason: "fraudulent",
          status: "needs_response",
        },
      },
    }),
  );
  assertEquals(response.status, 200);
  assertEquals((calls[0] as { name: string }).name, "stripe_record_dispute");
});

Deno.test("un échec est tracé pour le Gestionnaire", async () => {
  const { handler, calls } = fixture({ code: "XX000", message: "Panne" });
  const response = await handler(await signedRequest(paidEvent));
  assertEquals(response.status, 500);
  const log = calls.find((call) => (call as { name?: string }).name === "stripe_log_event") as {
    args: { p_ok: boolean; p_error: string };
  };
  assertEquals(log.args.p_ok, false);
});

Deno.test("un montant différent laisse une alerte, sans relance", async () => {
  const { handler, calls } = fixture({ code: "22023", message: "Montant différent" });
  const response = await handler(await signedRequest(paidEvent));
  assertEquals(response.status, 200);
  const names = calls.map((call) => (call as { name?: string }).name);
  assertEquals(names.includes("stripe_record_payment_problem"), true);
});

Deno.test("un paiement différé refusé laisse une alerte", async () => {
  const { handler, calls } = fixture();
  const response = await handler(
    await signedRequest({
      livemode: false,      id: "evt_f1",
      type: "checkout.session.async_payment_failed",
      data: { object: { id: "cs_1", client_reference_id: "co_1" } },
    }),
  );
  assertEquals(response.status, 200);
  assertEquals(
    (calls[0] as { name: string }).name,
    "stripe_record_payment_problem",
  );
});

Deno.test("une signature fausse ne déclenche rien", async () => {
  const { handler, calls } = fixture();
  const response = await handler(
    await signedRequest(paidEvent, { secret: "whsec_autre" }),
  );
  assertEquals(response.status, 400);
  assertEquals(calls, []);
});

Deno.test("un événement trop ancien (rejeu) est refusé", async () => {
  const { handler, calls } = fixture();
  const response = await handler(
    await signedRequest(paidEvent, { timestamp: NOW - 3600 }),
  );
  assertEquals(response.status, 400);
  assertEquals(calls, []);
});

Deno.test("sans en-tête de signature, rien n'est enregistré", async () => {
  const { handler, calls } = fixture();
  const response = await handler(
    new Request("https://example.test", {
      method: "POST",
      body: JSON.stringify(paidEvent),
    }),
  );
  assertEquals(response.status, 400);
  assertEquals(calls, []);
});

Deno.test("un paiement pas encore réglé attend", async () => {
  const { handler, calls } = fixture();
  const event = structuredClone(paidEvent);
  event.data.object.payment_status = "unpaid";
  const response = await handler(await signedRequest(event));
  assertEquals(response.status, 200);
  // Seule la trace de l'événement est écrite.
  assertEquals(
    calls.map((call) => (call as { name?: string }).name),
    ["stripe_log_event"],
  );
});

Deno.test("les autres événements sont ignorés", async () => {
  const { handler, calls } = fixture();
  const response = await handler(
    await signedRequest({ type: "customer.created", data: { object: {} } }),
  );
  assertEquals(response.status, 200);
  assertEquals(calls, []);
});

Deno.test("un refus de la base renvoie une erreur pour que Stripe relance", async () => {
  const { handler } = fixture({ code: "XX000", message: "Panne" });
  const response = await handler(await signedRequest(paidEvent));
  assertEquals(response.status, 500);
});

Deno.test("plusieurs signatures v1 : une seule valide suffit", async () => {
  const body = "{}";
  const good = await stripeSignatureFor(SECRET, String(NOW), body);
  assertEquals(
    await verifyStripeSignature(body, `t=${NOW},v1=deadbeef,v1=${good}`, SECRET, NOW),
    true,
  );
});

Deno.test("une signature tronquée ou allongée est refusée", async () => {
  const payload = '{"id":"evt_1"}';
  const good = await stripeSignatureFor(SECRET, String(NOW), payload);
  for (const candidate of [good.slice(0, 10), good.slice(0, 63), good + "00"]) {
    const header = `t=${NOW},v1=${candidate}`;
    assertEquals(await verifyStripeSignature(payload, header, SECRET, NOW), false);
  }
  assertEquals(
    await verifyStripeSignature(payload, `t=${NOW},v1=${good}`, SECRET, NOW),
    true,
  );
});

for (const type of ["refund.created", "refund.updated"]) {
  for (const status of ["pending", "requires_action", "failed", "canceled", "unknown", undefined]) {
    Deno.test(`${type} ${status} : journal seulement, aucun effet sur le paiement`, async () => {
      const { handler, calls } = fixture();
      const response = await handler(await signedRequest({
        livemode: false,        id: "evt_wait", type,
        data: { object: { id: "re_1", amount: 7900, payment_intent: "pi_1", status } },
      }));
      assertEquals(response.status, 200);
      assertEquals((await response.json()).ignored, true);
      assertEquals(calls.map((call) => (call as { name: string }).name), ["stripe_log_event"]);
    });
  }
}

Deno.test("remboursement en attente puis confirmé : seul le succès déclenche l’enregistrement", async () => {
  const { handler, calls } = fixture();
  for (const [type, status] of [["refund.created", "pending"], ["refund.updated", "succeeded"]]) {
    const response = await handler(await signedRequest({
      livemode: false,      id: "evt_" + status, type,
      data: { object: { id: "re_1", amount: 7900, payment_intent: "pi_1", status } },
    }));
    assertEquals(response.status, 200);
  }
  assertEquals(calls.map((call) => (call as { name: string }).name),
    ["stripe_log_event", "stripe_record_refund", "stripe_log_event"]);
});

Deno.test("échec de la base après confirmation : demander une nouvelle livraison à Stripe", async () => {
  const { handler } = fixture({ message: "indisponible" });
  const response = await handler(await signedRequest({
    livemode: false,    id: "evt_retry", type: "refund.updated",
    data: { object: { id: "re_1", amount: 1200, payment_intent: "pi_1", status: "succeeded" } },
  }));
  assertEquals(response.status, 500);
});

Deno.test("refund.failed reste visible au gestionnaire sans modifier la comptabilité", async () => {
  const { handler, calls } = fixture();
  const response = await handler(await signedRequest({
    livemode: false,    id: "evt_failed", type: "refund.failed",
    data: { object: { id: "re_1", amount: 7900, payment_intent: "pi_1", status: "failed" } },
  }));
  assertEquals(response.status, 200);
  assertEquals(calls.length, 1);
  const event = calls[0] as { name: string; args: { p_ok: boolean } };
  assertEquals(event.name, "stripe_log_event");
  assertEquals(event.args.p_ok, false);
});

const commercial = { url: "https://jvxkhgdopslctpcjrhzw.supabase.co", key: "sk_live_x" };

Deno.test("un événement de test signé ne touche jamais la caisse commerciale", async () => {
  const { handler, calls } = fixture(null, undefined, commercial);
  for (const type of [
    "checkout.session.completed", "checkout.session.async_payment_succeeded",
    "checkout.session.async_payment_failed", "refund.created", "refund.updated",
    "refund.failed", "charge.dispute.created", "charge.dispute.updated", "charge.dispute.closed",
  ]) {
    const response = await handler(await signedRequest({ ...paidEvent, type }));
    assertEquals(response.status, 400);
  }
  assertEquals(calls, []);
});

Deno.test("mode absent, non booléen ou réel sur la pile de test : aucun effet", async () => {
  const { handler, calls } = fixture();
  for (const livemode of [undefined, null, "false", 0, true]) {
    const response = await handler(await signedRequest({ ...paidEvent, livemode }));
    assertEquals(response.status, 400);
  }
  assertEquals(calls, []);
});

Deno.test("une clé de test ne transforme pas la production en bac à sable", async () => {
  const { handler, calls } = fixture(null, undefined, { ...commercial, key: "sk_test_x" });
  assertEquals((await handler(await signedRequest(paidEvent))).status, 503);
  assertEquals(calls, []);
});

Deno.test("un événement du mode attendu est traité en production simulée", async () => {
  const { handler, calls } = fixture(null, undefined, commercial);
  const response = await handler(await signedRequest({ ...paidEvent, livemode: true }));
  assertEquals(response.status, 200);
  assertEquals((calls[0] as { name: string }).name, "stripe_record_card_payment");
});
