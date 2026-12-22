// E-mails de compte : confirmer une adresse, et retrouver son compte par
// e-mail quand on a perdu son mot de passe.
//
// Cinq actions :
// - request-confirmation (compte connecté, mot de passe actuel exigé) : envoie
//   un lien de confirmation, et prévient l'adresse remplacée ;
// - confirm (sans compte) : valide le lien reçu ;
// - request-reset (sans compte) : envoie, à l'adresse confirmée d'un compte, un
//   lien pour choisir un nouveau mot de passe ;
// - subscription-reminder (base seulement, signature interne x-push-signature-v2) :
//   prévient les administrateurs d'un club que l'abonnement arrive à échéance ;
// - club-purge-warning (base seulement, même signature) : prévient les
//   administrateurs d'un club impayé 30 jours avant son effacement ;
// - inactive-accounts (base seulement, signature interne x-push-signature-v2) : prévient
//   les comptes inutilisés depuis près de 2 ans et supprime ceux qui ont été
//   prévenus depuis au moins un mois (voir inactive_accounts.ts).
//
// La réponse à request-reset est toujours la même : elle ne révèle pas si
// l'adresse existe.
import "jsr:@supabase/functions-js@2.95.0/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2.95.0";
import {
  confirmationLink,
  confirmationMail,
  isValidEmail,
  normalizeEmail,
  randomToken,
  readMailConfig,
  recoveryMail,
  sendMail,
  sendToAll,
  sha256Hex,
  deliveryStatus,
} from "./account_email.ts";
import {
  type DeleteOutcome,
  type InactiveAccount,
  inactiveAccountWarningMail,
  parseInactiveAccount,
  planInactiveDeletion,
  runInactiveAccounts,
} from "./inactive_accounts.ts";
import {
  parseSubscriptionReminder,
  subscriptionReminderMail,
} from "./subscription_reminder.ts";
import { clubPurgeWarningMail, parseClubPurgeWarning } from "./club_purge_warning.ts";
import { emailChangeWarningMail } from "./email_change_warning.ts";
import { parsePlatformAlert, platformAlertMail } from "./platform_alert.ts";
import { verifyInternalCallCached } from "../_shared/internal_token_cache.ts";
import { withCors } from "../_shared/cors.ts";

const MAX_BODY_BYTES = 2_048;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const jsonHeaders = { ...corsHeaders, "Content-Type": "application/json" };

async function internalToken(
  admin: {
    // deno-lint-ignore no-explicit-any
    rpc: (name: string) => PromiseLike<{ data: any; error: unknown }>;
  },
): Promise<string | null> {
  const { data: config, error } = await admin.rpc("internal_push_config");
  if (error || !config?.token) return null;
  return String(config.token);
}

class RequestBodyTooLargeError extends Error {
  constructor() {
    super("Request body exceeds the allowed size");
    this.name = "RequestBodyTooLargeError";
  }
}

function jsonResponse(
  body: unknown,
  status = 200,
  extraHeaders: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...jsonHeaders, ...extraHeaders },
  });
}

async function readBoundedText(req: Request, maxBytes: number): Promise<string> {
  const declaredLength = Number(req.headers.get("content-length") ?? "0");
  if (Number.isFinite(declaredLength) && declaredLength > maxBytes) {
    throw new RequestBodyTooLargeError();
  }
  if (!req.body) {
    throw new SyntaxError("Request body is empty");
  }

  const reader = req.body.getReader();
  const decoder = new TextDecoder();
  let totalBytes = 0;
  let json = "";

  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      if (!value) continue;

      totalBytes += value.byteLength;
      if (totalBytes > maxBytes) {
        await reader.cancel();
        throw new RequestBodyTooLargeError();
      }
      json += decoder.decode(value, { stream: true });
    }
    json += decoder.decode();
  } finally {
    reader.releaseLock();
  }

  return json;
}

/// Laisse une tâche se terminer après l'envoi de la réponse. Sur Supabase,
/// EdgeRuntime.waitUntil garde la fonction active jusqu'à la fin de la
/// tâche ; ailleurs (Deno seul, tests), la tâche continue simplement.
function runAfterResponse(task: Promise<void>): void {
  const runtime = (globalThis as {
    EdgeRuntime?: { waitUntil?: (promise: Promise<unknown>) => void };
  }).EdgeRuntime;
  if (typeof runtime?.waitUntil === "function") runtime.waitUntil(task);
}

function requestOrigin(req: Request): string {
  const forwarded = req.headers.get("x-forwarded-for")?.split(",")[0]?.trim();
  return (
    req.headers.get("cf-connecting-ip")?.trim() ||
    forwarded ||
    req.headers.get("x-real-ip")?.trim() ||
    "unknown"
  ).slice(0, 128);
}

function scannerSafeRecoveryLink(
  actionLink: string,
  publicAppUrl: string,
): string {
  const actionUrl = new URL(actionLink);
  // Dans l'action_link Supabase, `token` est déjà l'empreinte attendue par
  // POST /verify. Ne jamais exposer l'action_link lui-même : les robots
  // d'aperçu des messageries suivent les GET et consomment les liens à usage
  // unique avant la personne.
  const tokenHash = actionUrl.searchParams.get("token");
  if (!tokenHash) {
    throw new Error("Recovery action link has no token hash");
  }
  const appRoute = new URLSearchParams({
    recovery: "1",
    token_hash: tokenHash,
  });
  const base = publicAppUrl.endsWith("/") ? publicAppUrl : `${publicAppUrl}/`;
  return `${base}#/auth/new-password?${appRoute.toString()}`;
}

// Mêmes étapes qu'une suppression demandée par le membre lui-même
// (manage-user, action delete-self).
async function deleteInactiveAccount(
  supabaseUrl: string,
  serviceRoleKey: string,
  account: InactiveAccount,
): Promise<DeleteOutcome> {
  const headers: Record<string, string> = account.clubId
    ? { "x-club-id": account.clubId }
    : {};
  const scoped = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers },
  });
  const profileId = account.profileId;

  // Dernier administrateur d'un club qui a d'autres membres, ou seul membre
  // d'un club à l'abonnement payé en cours : le compte n'est pas supprimé
  // (plus personne ne gérerait le club). Il reste dans la liste et l'éditeur
  // le voit dans les journaux.
  let eraseClub = false;
  if (account.clubId) {
    const { data: profile, error: profileError } = await scoped
      .from("profiles")
      .select("role,status")
      .eq("id", profileId)
      .maybeSingle();
    if (profileError) throw profileError;
    if (!profile) return "deleted";
    const { count: adminCount, error: adminError } = await scoped
      .from("profiles")
      .select("id", { count: "exact", head: true })
      .eq("role", "admin")
      .eq("status", "active")
      .eq("club_id", account.clubId);
    if (adminError) throw adminError;
    const { count: memberCount, error: memberError } = await scoped
      .from("profiles")
      .select("id", { count: "exact", head: true })
      .eq("club_id", account.clubId)
      .neq("id", profileId);
    if (memberError) throw memberError;
    const { data: subscription, error: subscriptionError } = await scoped
      .from("club_subscriptions")
      .select("status, current_period_end")
      .eq("club_id", account.clubId)
      .maybeSingle();
    if (subscriptionError) throw subscriptionError;
    const plan = planInactiveDeletion({
      isActiveAdmin: profile.role === "admin" && profile.status === "active",
      activeAdminCount: adminCount ?? 0,
      otherMembers: memberCount ?? 0,
      subscriptionStatus: subscription?.status ?? null,
      paidUntil: subscription?.current_period_end ?? null,
      now: new Date(),
    });
    if (plan === "keep_last_admin" || plan === "keep_paid_club") {
      console.warn(
        `inactive-accounts: compte conservé (${plan})`,
        account.clubId,
      );
      return "skipped";
    }
    eraseClub = plan === "delete_and_erase_club";
  }

  const { error: prepareError } = await scoped.rpc(
    "prepare_profile_for_hard_deletion",
    { p_profile_id: profileId },
  );
  if (prepareError) throw prepareError;
  const { error: authDeleteError } = await scoped.auth.admin.deleteUser(
    profileId,
    false,
  );
  if (
    authDeleteError &&
    !(authDeleteError.status === 404 ||
      /not.?found/i.test(authDeleteError.message ?? ""))
  ) {
    throw authDeleteError;
  }
  const { error: profileDeleteError } = await scoped
    .from("profiles")
    .delete()
    .eq("id", profileId);
  if (profileDeleteError) throw profileDeleteError;
  if (eraseClub && account.clubId) {
    const { error: eraseError } = await scoped.rpc("erase_empty_club", {
      p_club_id: account.clubId,
    });
    // Le compte est déjà effacé : le club vide sera effacé à la main
    // (docs/RGPD_EFFACEMENT_CLUB.md).
    if (eraseError) {
      console.error("inactive-accounts: club vide non effacé", eraseError.message);
    }
  }
  return "deleted";
}

Deno.serve(withCors(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  let body: Record<string, unknown>;
  // Le corps n'est lisible qu'une fois : on garde le texte pour la vérification
  // de signature (qui en calcule l'empreinte) au lieu de le relire.
  let rawBody = "";
  try {
    rawBody = await readBoundedText(req, MAX_BODY_BYTES);
    body = JSON.parse(rawBody) as Record<string, unknown>;
  } catch (error) {
    if (error instanceof RequestBodyTooLargeError) {
      return jsonResponse({ error: "Requête trop volumineuse." }, 413);
    }
    return jsonResponse({ error: "Requête invalide." }, 400);
  }

  const action = String(body.action ?? "");
  if (
    ![
      "request-confirmation",
      "confirm",
      "request-reset",
      "resolve-login",
      "subscription-reminder",
      "club-purge-warning",
      "inactive-accounts",
      "platform-alert",
    ].includes(action)
  ) {
    return jsonResponse({ error: "Action inconnue." }, 400);
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const publicAppUrl = Deno.env.get("PUBLIC_APP_URL")?.trim();
    if (!supabaseUrl || !serviceRoleKey || !anonKey || !publicAppUrl) {
      throw new Error("Missing server configuration");
    }
    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    if (action === "confirm") {
      const token = String(body.token ?? "").trim();
      if (!/^[A-Za-z0-9_-]{20,128}$/.test(token)) {
        return jsonResponse({ confirmed: false });
      }
      const { data, error } = await admin.rpc("confirm_contact_email", {
        p_token_hash: await sha256Hex(token),
      });
      if (error) throw error;
      return jsonResponse({ confirmed: data === true });
    }

    // Les deux autres actions envoient un e-mail : le service d'envoi doit
    // être branché, sinon on le dit franchement plutôt que de faire croire
    // qu'un message est parti.
    const mail = readMailConfig();
    if (!mail) {
      return jsonResponse(
        { error: "L’envoi d’e-mails n’est pas encore configuré." },
        503,
      );
    }

    if (action === "subscription-reminder") {
      // Seule la base connaît le jeton interne : personne d'autre ne peut
      // faire envoyer cet e-mail.
      // Signature propre à account-email (et au club pour le rappel
      // d'abonnement) : le mot de passe brut ne suffit plus. Une fausse
      // signature est refusée sans lire la base (cache de 60 s).
      if (!(await verifyInternalCallCached(req, "account-email", () => internalToken(admin), Date.now, rawBody))) {
        return jsonResponse({ error: "Non autorisé." }, 401);
      }
      const reminder = parseSubscriptionReminder(body);
      if (!reminder) {
        return jsonResponse({ error: "Requête invalide." }, 400);
      }
      const contact = Deno.env.get("SUPPORT_EMAIL")?.trim() || mail.fromEmail;
      const message = subscriptionReminderMail(reminder, contact, publicAppUrl);
      const sent = await sendToAll(
        reminder.recipients,
        (recipient) => sendMail(mail, recipient, message.subject, message.text),
        (error) => console.error("account-email reminder delivery failure", error),
      );
      return jsonResponse(
        { sent },
        deliveryStatus(sent, reminder.recipients.length),
      );
    }

    if (action === "club-purge-warning") {
      // Même contrôle de signature que le rappel d'abonnement.
      if (!(await verifyInternalCallCached(req, "account-email", () => internalToken(admin), Date.now, rawBody))) {
        return jsonResponse({ error: "Non autorisé." }, 401);
      }
      const warning = parseClubPurgeWarning(body);
      if (!warning) {
        return jsonResponse({ error: "Requête invalide." }, 400);
      }
      const contact = Deno.env.get("SUPPORT_EMAIL")?.trim() || mail.fromEmail;
      const message = clubPurgeWarningMail(warning, contact, publicAppUrl);
      const sent = await sendToAll(
        warning.recipients,
        (recipient) => sendMail(mail, recipient, message.subject, message.text),
        (error) => console.error("account-email purge warning delivery failure", error),
      );
      return jsonResponse(
        { sent },
        deliveryStatus(sent, warning.recipients.length),
      );
    }

    if (action === "platform-alert") {
      // Alerte pour l'éditeur (paiement, litige, échec de webhook) : demandée
      // uniquement par la base, avec la signature propre à account-email.
      if (!(await verifyInternalCallCached(req, "account-email", () => internalToken(admin), Date.now, rawBody))) {
        return jsonResponse({ error: "Non autorisé." }, 401);
      }
      const alert = parsePlatformAlert(body);
      if (!alert) {
        return jsonResponse({ error: "Requête invalide." }, 400);
      }
      const message = platformAlertMail(alert, publicAppUrl);
      await sendMail(mail, alert.recipient, message.subject, message.text, {
        skipQuota: true,
      });
      return jsonResponse({ sent: 1 });
    }

    if (action === "inactive-accounts") {
      // Signature propre à account-email (et au club pour le rappel
      // d'abonnement) : le mot de passe brut ne suffit plus. Une fausse
      // signature est refusée sans lire la base (cache de 60 s).
      if (!(await verifyInternalCallCached(req, "account-email", () => internalToken(admin), Date.now, rawBody))) {
        return jsonResponse({ error: "Non autorisé." }, 401);
      }

      const { data: rows, error: listError } = await admin.rpc(
        "internal_inactive_accounts",
      );
      if (listError) throw listError;
      const accounts = ((rows ?? []) as Record<string, unknown>[])
        .map(parseInactiveAccount)
        .filter((account): account is InactiveAccount => account !== null);

      const contact = Deno.env.get("SUPPORT_EMAIL")?.trim() || mail.fromEmail;
      const report = await runInactiveAccounts(accounts, {
        sendWarning: async (account, email) => {
          const message = inactiveAccountWarningMail(
            account,
            publicAppUrl,
            contact,
          );
          await sendMail(mail, email, message.subject, message.text);
        },
        recordNotice: async (account, emailed) => {
          const { error } = await admin.rpc("internal_record_inactive_notice", {
            p_profile_id: account.profileId,
            p_activity_at: account.lastActivityAt,
            p_emailed: emailed,
          });
          if (error) throw error;
        },
        deleteAccount: (account) =>
          deleteInactiveAccount(supabaseUrl, serviceRoleKey, account),
        log: (message, error) => console.error(message, error),
      });
      console.log("inactive-accounts", JSON.stringify(report));
      return jsonResponse(report);
    }

    if (action === "request-confirmation") {
      const authHeader = req.headers.get("Authorization");
      if (!authHeader?.startsWith("Bearer ")) {
        return jsonResponse({ error: "Connexion requise." }, 401);
      }
      const callerClient = createClient(supabaseUrl, anonKey, {
        global: { headers: { Authorization: authHeader } },
      });
      const accessToken = authHeader.slice("Bearer ".length);
      const { data: userData, error: userError } =
        await callerClient.auth.getUser(accessToken);
      if (userError || !userData.user) {
        return jsonResponse({ error: "Connexion requise." }, 401);
      }

      const email = normalizeEmail(body.email);
      if (!isValidEmail(email)) {
        return jsonResponse({ error: "Adresse e-mail invalide." }, 400);
      }

      const { data: account, error: accountError } = await admin
        .from("profiles")
        .select("contact_email,pending_contact_email")
        .eq("id", userData.user.id)
        .maybeSingle();
      if (accountError) throw accountError;

      // L'adresse d'un compte permet de le reprendre par « Mot de passe
      // oublié » : une session laissée ouverte ne suffit pas pour la choisir,
      // il faut le mot de passe actuel. Seul le renvoi du lien vers l'adresse
      // déjà en attente en est dispensé.
      if (email !== account?.pending_contact_email) {
        const password = typeof body.password === "string" ? body.password : "";
        if (password === "") {
          // Seule une version de l'appli chargée avant ce changement n'envoie
          // pas le mot de passe.
          return jsonResponse(
            {
              error:
                "Recharge l’appli, puis saisis ton mot de passe actuel pour changer d’adresse.",
            },
            403,
          );
        }
        // Mêmes plafonds que la connexion : 20 essais par heure et par compte.
        const { data: tryAllowed, error: tryError } = await admin.rpc(
          "consume_login_lookup_limit",
          {
            p_origin_hash: await sha256Hex(`email-change:${requestOrigin(req)}`),
            p_email_hash: await sha256Hex(`email-change:${userData.user.id}`),
          },
        );
        if (tryError) throw tryError;
        if (tryAllowed !== true) {
          return jsonResponse(
            { error: "Trop de tentatives. Réessaie plus tard." },
            429,
            { "Retry-After": "3600" },
          );
        }
        const { data: passwordOk, error: passwordError } = await admin.rpc(
          "account_password_matches",
          { p_profile_id: userData.user.id, p_password: password },
        );
        if (passwordError) throw passwordError;
        if (passwordOk !== true) {
          return jsonResponse({ error: "Mot de passe actuel incorrect." }, 403);
        }
      }

      const { data: allowed, error: limitError } = await admin.rpc(
        "consume_email_rate_limit",
        {
          p_origin_hash: await sha256Hex(requestOrigin(req)),
          p_email_hash: await sha256Hex(email),
        },
      );
      if (limitError) throw limitError;
      // Plafond propre au compte, en plus de celui par adresse réseau : un
      // compte ne peut pas faire envoyer des e-mails en rafale vers des
      // adresses différentes en changeant de réseau. Le même compteur sert,
      // avec une empreinte propre au compte (3 demandes par heure).
      const accountKey = await sha256Hex(
        `account-confirmation:${userData.user.id}`,
      );
      const { data: accountAllowed, error: accountLimitError } = allowed ===
          true
        ? await admin.rpc("consume_email_rate_limit", {
          p_origin_hash: accountKey,
          p_email_hash: accountKey,
        })
        : { data: false, error: null };
      if (accountLimitError) throw accountLimitError;
      if (allowed !== true || accountAllowed !== true) {
        // Une demande toutes les 3 minutes par adresse et par compte.
        return jsonResponse(
          { error: "Un lien vient déjà d’être demandé. Attends 3 minutes, puis réessaie." },
          429,
          { "Retry-After": "180" },
        );
      }

      const token = randomToken();
      const { data: shouldSend, error: requestError } = await admin.rpc(
        "request_contact_email",
        {
          p_profile_id: userData.user.id,
          p_email: email,
          p_token_hash: await sha256Hex(token),
        },
      );
      if (requestError) throw requestError;
      if (shouldSend === true) {
        const message = confirmationMail(
          confirmationLink(publicAppUrl, token),
        );
        await sendMail(mail, email, message.subject, message.text);
        // Prévenir l'adresse remplacée ne doit pas bloquer un vrai changement.
        if (account?.contact_email) {
          const warning = emailChangeWarningMail(
            email,
            Deno.env.get("SUPPORT_EMAIL")?.trim() || mail.fromEmail,
            publicAppUrl,
          );
          try {
            await sendMail(
              mail,
              account.contact_email,
              warning.subject,
              warning.text,
            );
          } catch (error) {
            console.error("account-email change warning failure", error);
          }
        }
      }
      // Même réponse que l'adresse soit libre ou déjà prise.
      return jsonResponse({ sent: true });
    }

    if (action === "resolve-login") {
      // Connexion avec l'adresse e-mail : renvoie l'adresse interne du compte,
      // seulement si le mot de passe saisi est le bon (sinon n'importe qui
      // apprendrait qu'une adresse a un compte et son identifiant).
      // Adresse inconnue ou mauvais mot de passe : null, et l'appli tente alors
      // l'adresse saisie, d'où le même « identifiants incorrects ».
      const loginEmail = normalizeEmail(body.email);
      const loginPassword = typeof body.password === "string"
        ? body.password
        : "";
      if (!isValidEmail(loginEmail) || loginPassword === "") {
        return jsonResponse({ email: null });
      }
      // Limite d'essais : sans elle, cette recherche permettait de tester des
      // adresses une à une. Au-delà, 429 ; l'appli retombe alors sur
      // « identifiants incorrects ».
      const { data: lookupAllowed, error: lookupLimitError } = await admin.rpc(
        "consume_login_lookup_limit",
        {
          p_origin_hash: await sha256Hex(`login:${requestOrigin(req)}`),
          p_email_hash: await sha256Hex(`login:${loginEmail}`),
        },
      );
      if (lookupLimitError) throw lookupLimitError;
      if (lookupAllowed !== true) {
        return jsonResponse(
          { error: "Trop de tentatives. Réessaie plus tard." },
          429,
          { "Retry-After": "3600" },
        );
      }
      // Comptes actifs ET en attente : un joueur qui vient de s'inscrire doit
      // arriver sur l'écran d'attente, pas sur « Connexion impossible ».
      const { data: found, error: lookupError } = await admin.rpc(
        "resolve_login_with_password",
        { p_email: loginEmail, p_password: loginPassword },
      );
      if (lookupError) throw lookupError;
      return jsonResponse({ email: typeof found === "string" ? found : null });
    }

    // request-reset
    const email = normalizeEmail(body.email);
    if (!isValidEmail(email)) {
      return jsonResponse({ error: "Adresse e-mail invalide." }, 400);
    }
    const { data: allowed, error: limitError } = await admin.rpc(
      "consume_email_rate_limit",
      {
        p_origin_hash: await sha256Hex(requestOrigin(req)),
        p_email_hash: await sha256Hex(email),
      },
    );
    if (limitError) throw limitError;
    if (allowed !== true) {
      // Une demande toutes les 3 minutes par adresse, qu'elle ait un compte ou
      // non : ce message ne révèle rien.
      return jsonResponse(
        { error: "Un lien vient déjà d’être demandé. Attends 3 minutes, puis réessaie." },
        429,
        { "Retry-After": "180" },
      );
    }

    // Recherche du compte, lien et envoi après la réponse : sinon le temps de
    // réponse (7 ms pour une adresse inconnue, 50 à 70 ms et plus pour un
    // compte, mesuré en local) révélait quelles adresses ont un compte.
    runAfterResponse(
      (async () => {
        const { data: found, error: lookupError } = await admin.rpc(
          "profile_for_recovery_email",
          { p_email: email },
        );
        if (lookupError) throw lookupError;
        const account = Array.isArray(found) ? found[0] : null;
        if (!account?.auth_email) return;
        const { data: linkData, error: linkError } =
          await admin.auth.admin.generateLink({
            type: "recovery",
            email: account.auth_email,
            options: { redirectTo: publicAppUrl },
          });
        if (linkError) throw linkError;
        const message = recoveryMail(
          scannerSafeRecoveryLink(linkData.properties.action_link, publicAppUrl),
        );
        await sendMail(mail, email, message.subject, message.text);
      })().catch((error) => {
        // Un échec ici ne doit pas se voir de l'extérieur : il distinguerait
        // une adresse connue d'une adresse inconnue.
        console.error("account-email reset delivery failure", error);
      }),
    );
    return jsonResponse({ sent: true });
  } catch (error) {
    console.error("account-email failure", error);
    return jsonResponse(
      { error: "La demande n’a pas pu être traitée. Réessaie plus tard." },
      500,
    );
  }
}));
