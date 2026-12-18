// Cockpit du gestionnaire : lit en direct l'état des services tiers
// (Brevo, Cloudflare, GitHub, Stripe, site, nom de domaine) pour l'écran
// « Services » de l'éditeur.
//
// Règles :
// - Les clés secrètes restent ici (variables d'environnement), jamais dans
//   l'application.
// - Seul l'éditeur y accède : la base vérifie son droit (platform_health)
//   avec le jeton de l'appelant avant toute requête vers un service tiers.
// - Un service sans clé renvoie « not_configured » ; un service qui échoue
//   renvoie « error ». Jamais de valeur inventée ni de zéro de remplacement.
import type { createClient } from "jsr:@supabase/supabase-js@2.95.0";

export interface PlatformServicesDependencies {
  createClient: typeof createClient;
  getEnv: (name: string) => string | undefined;
  fetch: typeof fetch;
  now?: () => Date;
}

type Json = Record<string, unknown>;
export type ServiceReport =
  | { status: "ok"; data: Json }
  | { status: "not_configured"; message: string }
  | { status: "error"; message: string };

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const jsonHeaders = { ...corsHeaders, "Content-Type": "application/json" };

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: jsonHeaders });
}

const TIMEOUT_MS = 8000;

function notConfigured(name: string): ServiceReport {
  return { status: "not_configured", message: `${name} : clé non configurée` };
}

async function guarded(
  run: () => Promise<Json>,
): Promise<ServiceReport> {
  try {
    return { status: "ok", data: await run() };
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    return { status: "error", message: message.slice(0, 160) };
  }
}

function withTimeout(fetcher: typeof fetch): typeof fetch {
  return (input, init) =>
    fetcher(input, { ...init, signal: AbortSignal.timeout(TIMEOUT_MS) });
}

async function getJson(
  fetcher: typeof fetch,
  url: string,
  headers: Record<string, string>,
): Promise<any> {
  const response = await fetcher(url, { headers });
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  return await response.json();
}

function isoDay(date: Date): string {
  return date.toISOString().slice(0, 10);
}

export async function brevoReport(
  fetcher: typeof fetch,
  key: string | undefined,
  now: Date,
): Promise<ServiceReport> {
  if (!key) return notConfigured("Brevo");
  return await guarded(async () => {
    const headers = { "api-key": key, accept: "application/json" };
    const from = new Date(now.getTime() - 13 * 86400000);
    const [account, week, today] = await Promise.all([
      getJson(fetcher, "https://api.brevo.com/v3/account", headers),
      getJson(
        fetcher,
        `https://api.brevo.com/v3/smtp/statistics/aggregatedReport?startDate=${
          isoDay(from)
        }&endDate=${isoDay(now)}`,
        headers,
      ),
      getJson(
        fetcher,
        `https://api.brevo.com/v3/smtp/statistics/aggregatedReport?startDate=${
          isoDay(now)
        }&endDate=${isoDay(now)}`,
        headers,
      ),
    ]);
    const plan = Array.isArray(account.plan) ? account.plan[0] : null;
    return {
      daily_limit: plan?.type === "free" ? plan?.credits ?? null : null,
      plan_type: plan?.type ?? null,
      sent_today: today.requests ?? null,
      sent_14d: week.requests ?? null,
      delivered_14d: week.delivered ?? null,
      hard_bounces_14d: week.hardBounces ?? null,
      soft_bounces_14d: week.softBounces ?? null,
      spam_14d: week.spamReports ?? null,
      blocked_14d: week.blocked ?? null,
    };
  });
}

export async function cloudflareReport(
  fetcher: typeof fetch,
  token: string | undefined,
  accountId: string | undefined,
  zoneName: string,
  now: Date,
): Promise<ServiceReport> {
  if (!token) return notConfigured("Cloudflare");
  return await guarded(async () => {
    const headers = { Authorization: `Bearer ${token}` };
    const api = "https://api.cloudflare.com/client/v4";
    const zones = await getJson(fetcher, `${api}/zones?name=${zoneName}`, headers);
    const zone = zones.result?.[0];
    if (!zone) throw new Error("Zone introuvable");
    const [packs, dns, deploys] = await Promise.all([
      getJson(fetcher, `${api}/zones/${zone.id}/ssl/certificate_packs`, headers)
        .catch(() => null),
      getJson(
        fetcher,
        `${api}/zones/${zone.id}/dns_records?type=TXT&name=_dmarc.${zoneName}`,
        headers,
      ).catch(() => null),
      accountId
        ? getJson(
          fetcher,
          `${api}/accounts/${accountId}/pages/projects/petit-filet/deployments?per_page=5`,
          headers,
        ).catch(() => null)
        : Promise.resolve(null),
    ]);
    const dmarc = dns?.result?.[0]?.content as string | undefined;
    const policy = dmarc?.match(/p=([a-z]+)/)?.[1] ?? null;
    return {
      zone_status: zone.status ?? null,
      plan: zone.plan?.name ?? null,
      certificate_expires_at: packs?.result?.[0]?.certificates?.[0]
        ?.expires_on ?? null,
      dmarc_policy: dmarc ? policy : null,
      dmarc_checked: dns !== null,
      deployments: Array.isArray(deploys?.result)
        ? deploys.result.slice(0, 5).map((d: any) => ({
          created_at: d.created_on ?? null,
          status: d.latest_stage?.status ?? null,
          message: String(d.deployment_trigger?.metadata?.commit_message ?? "")
            .slice(0, 80),
        }))
        : null,
      checked_at: now.toISOString(),
    };
  });
}

export async function githubReport(
  fetcher: typeof fetch,
  token: string | undefined,
  repo: string,
): Promise<ServiceReport> {
  if (!token) return notConfigured("GitHub");
  return await guarded(async () => {
    const headers = {
      Authorization: `Bearer ${token}`,
      Accept: "application/vnd.github+json",
      "User-Agent": "petit-filet-cockpit",
    };
    const api = `https://api.github.com/repos/${repo}`;
    const [commits, pulls, runs] = await Promise.all([
      getJson(fetcher, `${api}/commits?per_page=1`, headers),
      getJson(fetcher, `${api}/pulls?state=open&per_page=100`, headers),
      getJson(fetcher, `${api}/actions/runs?per_page=6`, headers),
    ]);
    const last = commits?.[0];
    return {
      last_commit_at: last?.commit?.author?.date ?? null,
      last_commit_message: String(last?.commit?.message ?? "").split("\n")[0]
        .slice(0, 90),
      open_pulls: Array.isArray(pulls) ? pulls.length : null,
      runs: Array.isArray(runs?.workflow_runs)
        ? runs.workflow_runs.map((r: any) => ({
          name: r.name,
          conclusion: r.conclusion,
          at: r.created_at,
        }))
        : null,
    };
  });
}

export async function stripeReport(
  fetcher: typeof fetch,
  key: string | undefined,
): Promise<ServiceReport> {
  if (!key) return notConfigured("Stripe");
  return await guarded(async () => {
    const headers = { Authorization: `Bearer ${key}` };
    const api = "https://api.stripe.com/v1";
    const [balance, subs, disputes, failed] = await Promise.all([
      getJson(fetcher, `${api}/balance`, headers),
      getJson(fetcher, `${api}/subscriptions?status=active&limit=100`, headers),
      getJson(fetcher, `${api}/disputes?limit=100`, headers),
      getJson(fetcher, `${api}/payment_intents?limit=100`, headers),
    ]);
    const sum = (rows: any[] | undefined) =>
      (rows ?? []).reduce((n, r) => n + (r.amount ?? 0), 0);
    const failedCount = (failed.data ?? []).filter((p: any) =>
      p.status === "requires_payment_method" && p.last_payment_error
    ).length;
    return {
      live: balance.livemode === true,
      available_cents: sum(balance.available),
      pending_cents: sum(balance.pending),
      active_subscriptions: Array.isArray(subs.data) ? subs.data.length : null,
      disputes: Array.isArray(disputes.data) ? disputes.data.length : null,
      failed_payments: failedCount,
    };
  });
}

export async function siteReport(
  fetcher: typeof fetch,
  url: string,
): Promise<ServiceReport> {
  return await guarded(async () => {
    const started = performance.now();
    const response = await fetcher(url, { redirect: "manual" });
    return {
      http_status: response.status,
      latency_ms: Math.round(performance.now() - started),
    };
  });
}

export async function domainReport(
  fetcher: typeof fetch,
  domain: string,
): Promise<ServiceReport> {
  return await guarded(async () => {
    const rdap = await getJson(
      fetcher,
      `https://rdap.nic.fr/domain/${domain}`,
      { accept: "application/rdap+json" },
    );
    const events: any[] = rdap.events ?? [];
    return {
      expires_at: events.find((e) => e.eventAction === "expiration")
        ?.eventDate ?? null,
    };
  });
}

export function createPlatformServicesHandler({
  createClient,
  getEnv,
  fetch: rawFetch,
  now = () => new Date(),
}: PlatformServicesDependencies): (req: Request) => Promise<Response> {
  const fetcher = withTimeout(rawFetch);
  return async (req: Request) => {
    if (req.method === "OPTIONS") {
      return new Response("ok", { headers: corsHeaders });
    }
    if (req.method !== "POST") {
      return jsonResponse({ error: "Method not allowed" }, 405);
    }
    const authHeader = req.headers.get("Authorization");
    if (!authHeader?.startsWith("Bearer ")) {
      return jsonResponse({ error: "Connexion requise." }, 401);
    }
    const supabaseUrl = getEnv("SUPABASE_URL");
    const anonKey = getEnv("SUPABASE_ANON_KEY");
    if (!supabaseUrl || !anonKey) {
      return jsonResponse({ error: "Service indisponible." }, 500);
    }
    // Droit d'éditeur vérifié par la base, au nom de l'appelant.
    const client = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false },
    });
    const health = await client.rpc("platform_health");
    if (health.error) {
      const denied = health.error.code === "42501";
      return jsonResponse(
        { error: denied ? "Accès réservé à l'éditeur." : "Santé illisible." },
        denied ? 403 : 502,
      );
    }

    const at = now();
    const zone = getEnv("CLOUDFLARE_ZONE_NAME")?.trim() || "petitfilet.fr";
    const repo = getEnv("GITHUB_REPO")?.trim() ||
      "samihchaa-wq/application-football-";
    const [brevo, cloudflare, github, stripe, site, domain] = await Promise.all(
      [
        brevoReport(fetcher, getEnv("BREVO_API_KEY")?.trim(), at),
        cloudflareReport(
          fetcher,
          getEnv("CLOUDFLARE_API_TOKEN")?.trim(),
          getEnv("CLOUDFLARE_ACCOUNT_ID")?.trim(),
          zone,
          at,
        ),
        githubReport(fetcher, getEnv("GITHUB_TOKEN")?.trim(), repo),
        stripeReport(fetcher, getEnv("STRIPE_SECRET_KEY")?.trim()),
        siteReport(fetcher, `https://app.${zone}`),
        domainReport(fetcher, zone),
      ],
    );
    return jsonResponse({
      fetched_at: at.toISOString(),
      services: {
        brevo,
        cloudflare,
        github,
        stripe,
        site,
        domain,
        // Pas encore relié : affiché tel quel, sans valeur de remplacement.
        gmail: {
          status: "not_configured",
          message: "Gmail : pas encore relié",
        },
      },
    });
  };
}
