// Reçoit les événements de Stripe. Seule une signature valide (secret du
// point de terminaison) déclenche un enregistrement ; chaque effet passe par
// une fonction de la base réservée à service_role et idempotente.
//
// Événements traités :
//   * checkout.session.completed / async_payment_succeeded : paiement de
//     l'abonnement, puis rapprochement des frais et du reçu ;
//   * refund.created / refund.updated : remboursement (même fait depuis le
//     tableau de bord Stripe) ;
//   * checkout.session.async_payment_failed : paiement différé refusé, alerte ;
//   * charge.dispute.* : contestation de carte, alerte pour l'éditeur et
//     suspension du club.
// Chaque événement accepté est tracé (stripe_log_event), réussi ou non.
import { stripeMode } from "../_shared/stripe_mode.ts";
import type {
  createClient,
  SupabaseClient,
} from "jsr:@supabase/supabase-js@2.95.0";
import { refundState } from "../_shared/refund_status.ts";
import { verifyStripeSignature } from "./signature.ts";

export interface StripeWebhookDependencies {
  createClient: typeof createClient;
  getEnv: (name: string) => string | undefined;
  nowSeconds: () => number;
  fetch?: typeof fetch;
}

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

interface CheckoutSession {
  id?: string;
  client_reference_id?: string | null;
  payment_status?: string;
  amount_total?: number | null;
  currency?: string | null;
  payment_intent?: string | null;
}

interface StripeRefund {
  id?: string;
  amount?: number;
  payment_intent?: string | null;
  reason?: string | null;
  status?: string;
  metadata?: { reason?: string } | null;
}

/** Codes de Stripe, traduits pour le poste de contrôle. */
const REFUND_REASONS: Record<string, string> = {
  requested_by_customer: "Demande du client",
  duplicate: "Paiement en double",
  fraudulent: "Paiement frauduleux",
};

interface StripeDispute {
  id?: string;
  amount?: number;
  payment_intent?: string | null;
  reason?: string | null;
  status?: string;
}

type StripeEvent = {
  id?: string;
  type?: string;
  livemode?: boolean;
  data?: { object?: unknown };
};

const CHECKOUT = new Set([
  "checkout.session.completed",
  "checkout.session.async_payment_succeeded",
]);
const CHECKOUT_FAILED = new Set(["checkout.session.async_payment_failed"]);
const REFUND = new Set(["refund.created", "refund.updated", "refund.failed"]);
const DISPUTE = new Set([
  "charge.dispute.created",
  "charge.dispute.updated",
  "charge.dispute.closed",
]);

export function createStripeWebhookHandler({
  createClient,
  getEnv,
  nowSeconds,
  fetch,
}: StripeWebhookDependencies): (req: Request) => Promise<Response> {
  return async (req: Request) => {
    if (req.method !== "POST") {
      return jsonResponse({ error: "Method not allowed" }, 405);
    }
    const contentLength = Number(req.headers.get("content-length") ?? "0");
    if (contentLength > 262_144) {
      return jsonResponse({ error: "Request body too large" }, 413);
    }
    const webhookSecret = getEnv("STRIPE_WEBHOOK_SECRET")?.trim();
    const supabaseUrl = getEnv("SUPABASE_URL");
    const serviceRoleKey = getEnv("SUPABASE_SERVICE_ROLE_KEY");
    if (!webhookSecret || !supabaseUrl || !serviceRoleKey) {
      console.error("stripe-webhook: configuration incomplète");
      return jsonResponse({ error: "Not configured" }, 503);
    }

    const payload = await req.text();
    const signed = await verifyStripeSignature(
      payload,
      req.headers.get("Stripe-Signature"),
      webhookSecret,
      nowSeconds(),
    );
    if (!signed) {
      return jsonResponse({ error: "Invalid signature" }, 400);
    }

    let event: StripeEvent;
    try {
      event = JSON.parse(payload);
    } catch {
      return jsonResponse({ error: "Invalid payload" }, 400);
    }
    if (!event || typeof event !== "object") {
      return jsonResponse({ error: "Invalid payload" }, 400);
    }
    const type = event.type ?? "";
    if (
      !CHECKOUT.has(type) && !CHECKOUT_FAILED.has(type) &&
      !REFUND.has(type) && !DISPUTE.has(type)
    ) {
      return jsonResponse({ received: true, ignored: true });
    }

    const stripeKey = getEnv("STRIPE_SECRET_KEY")?.trim();
    const mode = stripeMode(supabaseUrl, stripeKey);
    if (!mode) {
      console.error("stripe-webhook: configuration absente ou mode incompatible");
      return jsonResponse({ error: "Not configured" }, 503);
    }
    if (event.livemode !== (mode === "live")) {
      return jsonResponse({ error: "Invalid event mode" }, 400);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const object = event.data?.object;
    const outcome = CHECKOUT.has(type)
      ? await handleCheckout(admin, object as CheckoutSession, {
        fetch,
        stripeKey,
      })
      : CHECKOUT_FAILED.has(type)
      ? await handleCheckoutFailed(admin, object as CheckoutSession)
      : REFUND.has(type)
      ? await handleRefund(admin, type, object as StripeRefund)
      : await handleDispute(admin, object as StripeDispute);

    if (outcome.error) {
      console.error("stripe-webhook:", type, outcome.error);
    }
    if (event.id) {
      // Trace pour le Gestionnaire : un échec de traçage ne change rien au
      // traitement de l'événement.
      await admin.rpc("stripe_log_event", {
        p_event_id: event.id,
        p_type: type,
        p_livemode: event.livemode === true,
        p_ok: outcome.error === undefined,
        p_error: outcome.error ?? null,
      });
    }
    return jsonResponse(outcome.body, outcome.status);
  };
}

// Fonctions appelées après la vérification de la signature (plus haut).

/// Frais Stripe et reçu d'un paiement, lus après coup. Null si indisponible :
/// le paiement reste enregistré sans ces détails.
async function cardDetails(
  fetcher: typeof fetch | undefined,
  stripeKey: string | undefined,
  paymentIntentId: string,
): Promise<{ fee: number | null; receipt: string | null }> {
  if (!fetcher || !stripeKey) return { fee: null, receipt: null };
  try {
    const url = `https://api.stripe.com/v1/payment_intents/${
      encodeURIComponent(paymentIntentId)
    }?expand[]=latest_charge.balance_transaction`;
    const response = await fetcher(url, {
      headers: { Authorization: `Bearer ${stripeKey}` },
    });
    if (!response.ok) return { fee: null, receipt: null };
    const intent = await response.json() as {
      latest_charge?: {
        receipt_url?: string;
        balance_transaction?: { fee?: number } | string | null;
      } | string | null;
    };
    const charge = typeof intent.latest_charge === "object"
      ? intent.latest_charge
      : null;
    const balance = charge && typeof charge.balance_transaction === "object"
      ? charge.balance_transaction
      : null;
    return {
      fee: typeof balance?.fee === "number" && Number.isInteger(balance.fee) &&
          balance.fee >= 0 && balance.fee <= 1_000_000
        ? balance.fee
        : null,
      receipt: typeof charge?.receipt_url === "string"
        ? charge.receipt_url
        : null,
    };
  } catch {
    return { fee: null, receipt: null };
  }
}

async function handleCheckout(
  admin: SupabaseClient,
  session: CheckoutSession | undefined,
  deps: { fetch?: typeof fetch; stripeKey?: string },
): Promise<{ status: number; body: unknown; error?: string }> {
  // Paiement différé (virement SEPA…) : on attend async_payment_succeeded.
  if (session?.payment_status !== "paid") {
    return { status: 200, body: { received: true, pending: true } };
  }
  if (
    !session.id || !session.client_reference_id ||
    !Number.isInteger(session.amount_total) || !session.currency
  ) {
    return {
      status: 400,
      body: { error: "Incomplete session" },
      error: "Session incomplète",
    };
  }
  const { data, error } = await admin.rpc("stripe_record_card_payment", {
    p_checkout_id: session.client_reference_id,
    p_session_id: session.id,
    p_amount_cents: session.amount_total,
    p_currency: session.currency,
  });
  if (error) {
    // Montant ou devise différents (22023) : une relance n'y changera rien.
    // Alerte pour l'éditeur, pas de nouvelle tentative.
    if ((error as { code?: string }).code === "22023") {
      await admin.rpc("stripe_record_payment_problem", {
        p_object_id: session.id,
        p_checkout_id: session.client_reference_id,
        p_message: `Paiement reçu (${session.amount_total} centimes) mais ` +
          "différent du montant demandé : non enregistré, à vérifier dans Stripe.",
      });
      return {
        status: 200,
        body: { received: true, mismatch: true },
        error: `Paiement non enregistré : ${error.message ?? "montant différent"}`,
      };
    }
    // Stripe relance pendant plusieurs jours et prévient l'éditeur.
    return {
      status: 500,
      body: { error: "Payment not recorded" },
      error: `Paiement non enregistré : ${error.message ?? "erreur"}`,
    };
  }
  if (session.payment_intent) {
    const details = await cardDetails(
      deps.fetch,
      deps.stripeKey,
      session.payment_intent,
    );
    const attached = await admin.rpc("stripe_attach_card_details", {
      p_session_id: session.id,
      p_payment_intent_id: session.payment_intent,
      p_fee_cents: details.fee,
      p_receipt_url: details.receipt,
    });
    if (attached.error) {
      // Sans cette référence, ce paiement ne peut plus être remboursé ni
      // rapproché d'une contestation. Stripe renvoie l'événement : le paiement
      // déjà enregistré ne compte pas deux fois, seule la référence est écrite.
      return {
        status: 500,
        body: { error: "Payment details not recorded" },
        error: `Paiement enregistré sans sa référence Stripe : ${
          attached.error.message ?? "erreur"
        }`,
      };
    }
    if (details.fee === null) {
      // La référence est enregistrée. Sur la prochaine livraison de cette
      // session, la base reconnaît le paiement et accepte ses frais tardifs.
      return {
        status: 503,
        body: { error: "Card fee pending" },
        error: "Paiement enregistré. Frais de carte en attente.",
      };
    }
  } else {
    // Une nouvelle livraison du même objet ne fournit pas de référence.
    return {
      status: 200,
      body: { received: true, missingReference: true },
      error: "Paiement enregistré. Référence de carte à vérifier dans Stripe.",
    };
  }
  return { status: 200, body: { received: true, result: data } };
}

// Paiement différé (virement SEPA…) refusé après coup : l'abonnement n'est
// pas prolongé, l'éditeur est prévenu.
async function handleCheckoutFailed(
  admin: SupabaseClient,
  session: CheckoutSession | undefined,
): Promise<{ status: number; body: unknown; error?: string }> {
  if (!session?.id) {
    return { status: 200, body: { received: true, ignored: true } };
  }
  const { error } = await admin.rpc("stripe_record_payment_problem", {
    p_object_id: session.id,
    p_checkout_id: session.client_reference_id ?? null,
    p_message: "Paiement différé refusé par la banque : abonnement non " +
      "prolongé. Contacter le club.",
  });
  if (error) {
    return {
      status: 500,
      body: { error: "Alert not recorded" },
      error: `Alerte non enregistrée : ${error.message ?? "erreur"}`,
    };
  }
  return { status: 200, body: { received: true } };
}

async function handleRefund(
  admin: SupabaseClient,
  type: string,
  refund: StripeRefund | undefined,
): Promise<{ status: number; body: unknown; error?: string }> {
  const state = refundState(refund?.status);
  if (state === "waiting" && type !== "refund.failed") {
    return { status: 200, body: { received: true, ignored: true } };
  }
  if (
    type === "refund.failed" || state !== "confirmed" ||
    !refund?.id || !refund.payment_intent || !Number.isInteger(refund.amount) ||
    (refund.amount ?? 0) <= 0
  ) {
    // Conserver un signal dans le journal du gestionnaire pour rapprochement,
    // sans demander à Stripe de renvoyer en boucle un refus définitif.
    return {
      status: 200,
      body: { received: true, ignored: true },
      error: "Remboursement non confirmé ou invalide. Vérifier le paiement dans Stripe.",
    };
  }
  const { data, error } = await admin.rpc("stripe_record_refund", {
    p_payment_intent_id: refund.payment_intent,
    p_refund_id: refund.id,
    p_amount_cents: refund.amount,
    // Le motif saisi dans le poste de contrôle voyage avec le remboursement :
    // il compte quand Stripe ne le confirme que plus tard.
    p_reason: refund.metadata?.reason?.trim() ||
      REFUND_REASONS[refund.reason ?? ""] || null,
  });
  if (error) {
    return {
      status: 500,
      body: { error: "Refund not recorded" },
      error: `Remboursement non enregistré : ${error.message ?? "erreur"}`,
    };
  }
  return { status: 200, body: { received: true, result: data } };
}

async function handleDispute(
  admin: SupabaseClient,
  dispute: StripeDispute | undefined,
): Promise<{ status: number; body: unknown; error?: string }> {
  if (!dispute?.id) {
    return { status: 200, body: { received: true, ignored: true } };
  }
  const { error } = await admin.rpc("stripe_record_dispute", {
    p_dispute_id: dispute.id,
    p_payment_intent_id: dispute.payment_intent ?? null,
    p_amount_cents: Number.isInteger(dispute.amount) ? dispute.amount : null,
    p_reason: dispute.reason ?? null,
    p_status: dispute.status ?? null,
  });
  if (error) {
    return {
      status: 500,
      body: { error: "Dispute not recorded" },
      error: `Contestation non enregistrée : ${error.message ?? "erreur"}`,
    };
  }
  return { status: 200, body: { received: true } };
}
