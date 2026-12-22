// Inscription publique. Deux parcours :
// - rejoindre un club avec son code d'invitation : le compte reste en attente
//   de validation par un administrateur du club ;
// - créer un club : le demandeur en devient le premier administrateur.
import "jsr:@supabase/functions-js@2.95.0/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2.95.0";
import {
  confirmationLink,
  confirmationMail,
  emailAlreadyUsedMail,
  isValidEmail,
  normalizeEmail,
  randomToken,
  readMailConfig,
  sendMail,
  sha256Hex,
} from "./account_email.ts";
import { checkCaptcha } from "./captcha.ts";
import { welcomeMail } from "./welcome_mail.ts";
import { parseClubContractVersion, parseConsent } from "./consent.ts";
import { isDuplicateError, reserveUsername } from "./username.ts";
import { validatePassword } from "./password_policy.ts";
import {
  isWeakPasswordError,
  WEAK_PASSWORD_MESSAGE,
} from "./password_policy.ts";
import { withCors } from "../_shared/cors.ts";
import { inviteCodeFailureMessage } from "../_shared/invite_code.ts";

/** Fin d'essai et prix du club ; vides si l'abonnement n'est pas lisible. */
async function readClubOffer(
  admin: ReturnType<typeof createClient>,
  clubId: string,
): Promise<{ trialEndsAt: Date | null; priceCents: number | null }> {
  try {
    const { data } = await admin
      .from("club_subscriptions")
      .select("trial_ends_at, base_price_cents")
      .eq("club_id", clubId)
      .maybeSingle();
    const row = data as
      | { trial_ends_at?: string | null; base_price_cents?: number | null }
      | null;
    return {
      trialEndsAt: row?.trial_ends_at ? new Date(row.trial_ends_at) : null,
      priceCents: row?.base_price_cents ?? null,
    };
  } catch {
    return { trialEndsAt: null, priceCents: null };
  }
}

const USERNAME_DOMAIN = Deno.env.get("USERNAME_DOMAIN")?.trim() ||
  "comptes.club-app.local";
const INVITE_CODE_PATTERN = /^[A-Z2-9]{8,12}$/;
const MAX_BODY_BYTES = 4_096;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const jsonHeaders = { ...corsHeaders, "Content-Type": "application/json" };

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

async function readBoundedJson<T>(req: Request, maxBytes: number): Promise<T> {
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

  return JSON.parse(json) as T;
}

function normalizeName(value: string): string {
  return value
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]/g, "");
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

Deno.serve(withCors(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  let body: Record<string, unknown>;
  try {
    body = await readBoundedJson<Record<string, unknown>>(req, MAX_BODY_BYTES);
  } catch (error) {
    if (error instanceof RequestBodyTooLargeError) {
      return jsonResponse({ error: "Requête trop volumineuse." }, 413);
    }
    return jsonResponse({ error: "Requête invalide." }, 400);
  }

  const firstName = String(body.firstName ?? "").trim();
  const lastName = String(body.lastName ?? "").trim();
  const password = String(body.password ?? "");
  const mode = body.mode === "create" ? "create" : "join";
  const inviteCode = String(body.inviteCode ?? "")
    .trim()
    .toUpperCase()
    .replace(/[\s-]/g, "");
  const clubName = String(body.clubName ?? "").trim().replace(/\s+/g, " ");
  const clubShortName = String(body.clubShortName ?? "").trim();
  // Obligatoire pour créer un club (contact pour l'abonnement), facultative
  // pour rejoindre un club. Sert aussi à retrouver le compte par e-mail.
  const contactEmail = normalizeEmail(body.email);

  // Les requêtes manifestement invalides ne consomment pas le quota partagé.
  if (
    firstName.length < 2 ||
    firstName.length > 50 ||
    lastName.length < 2 ||
    lastName.length > 50 ||
    /[\u0000-\u001f\u007f]/.test(firstName + lastName)
  ) {
    return jsonResponse({ error: "Prénom ou nom invalide." }, 400);
  }
  if (mode === "join" && !INVITE_CODE_PATTERN.test(inviteCode)) {
    return jsonResponse(
      { error: "Code d’invitation invalide. Demande-le à ton club." },
      400,
    );
  }
  if (
    mode === "create" &&
    (clubName.length < 2 ||
      clubName.length > 80 ||
      clubShortName.length > 12 ||
      /[\u0000-\u001f\u007f]/.test(clubName + clubShortName))
  ) {
    return jsonResponse({ error: "Nom du club invalide." }, 400);
  }
  // Adresse obligatoire pour tous : retrouver son compte, être prévenu avant
  // la suppression d'un compte inutilisé, et pour l'abonnement d'un club.
  if (!contactEmail) {
    return jsonResponse(
      {
        error: mode === "create"
          ? "Pour créer un club, indique ton adresse e-mail."
          : "Indique ton adresse e-mail.",
      },
      400,
    );
  }
  if (contactEmail && !isValidEmail(contactEmail)) {
    return jsonResponse({ error: "Adresse e-mail invalide." }, 400);
  }
  const consent = parseConsent(body);
  if (!consent) {
    return jsonResponse(
      {
        error:
          "Accepte les conditions d’utilisation et indique ton âge pour créer ton compte. Si la page est ancienne, recharge-la.",
      },
      400,
    );
  }
  const clubContractVersion = parseClubContractVersion(body);
  if (mode === "create" && !clubContractVersion) {
    return jsonResponse(
      {
        error:
          "Pour créer le club, accepte les conditions d’abonnement et l’accord sur les données. Si la page est ancienne, recharge-la.",
      },
      400,
    );
  }
  const passwordError = validatePassword(password);
  if (passwordError) {
    return jsonResponse({ error: passwordError }, 400);
  }

  const normalizedFirst = normalizeName(firstName);
  const normalizedInitial = normalizeName(lastName).slice(0, 1);
  if (!normalizedFirst || !normalizedInitial) {
    return jsonResponse({ error: "Prénom ou nom invalide." }, 400);
  }

  // Captcha (facultatif tant que TURNSTILE_SECRET_KEY n'est pas défini) :
  // vérifié avant toute écriture et avant le quota, pour qu'un robot ne
  // consomme ni l'un ni l'autre.
  const captcha = await checkCaptcha(
    body.captchaToken,
    Deno.env.get("TURNSTILE_SECRET_KEY")?.trim(),
    requestOrigin(req),
  );
  if (captcha === "missing" || captcha === "failed") {
    return jsonResponse(
      {
        error: captcha === "missing"
          ? "Vérification anti-robot requise. Recharge la page."
          : "Vérification anti-robot échouée. Réessaie.",
        code: "captcha_" + captcha,
      },
      400,
    );
  }

  let newUserId: string | null = null;
  let createdClubId: string | null = null;
  let admin: ReturnType<typeof createClient> | null = null;

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceRoleKey) {
      throw new Error("Missing server configuration");
    }

    admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const originHash = await sha256Hex(requestOrigin(req));
    const { data: allowed, error: rateLimitError } = await admin.rpc(
      "consume_registration_rate_limit",
      // Plafond propre à chaque parcours : rejoindre un club (large) ou créer
      // un club (strict). Voir 20261203000000_quota_inscription_par_parcours.
      { p_origin_hash: originHash, p_mode: mode },
    );
    if (rateLimitError) throw rateLimitError;
    if (allowed !== true) {
      return jsonResponse(
        { error: "Trop de tentatives. Réessaie plus tard." },
        429,
        { "Retry-After": "3600" },
      );
    }

    // Le club est fixé ici, côté serveur : jamais choisi par le client
    // autrement que par un code d'invitation valide.
    let club: { id: string; name: string };
    if (mode === "create") {
      const { data: createdClub, error: clubError } = await admin.rpc(
        "create_club",
        {
          p_name: clubName,
          p_short_name: clubShortName || null,
        },
      );
      if (clubError) throw clubError;
      club = { id: createdClub.id, name: createdClub.name };
      createdClubId = club.id;
    } else {
      const { data: found, error: lookupError } = await admin.rpc(
        "club_for_invite_code",
        { p_code: inviteCode },
      );
      if (lookupError) throw lookupError;
      const match = Array.isArray(found) ? found[0] : null;
      if (!match) {
        // Expiré, épuisé ou club fermé : on le dit, au lieu de « inconnu ».
        const { data: reason } = await admin.rpc(
          "invite_code_failure_reason",
          { p_code: inviteCode },
        );
        return jsonResponse({ error: inviteCodeFailureMessage(reason) }, 404);
      }
      club = { id: match.id, name: match.name };
    }

    const base = `${normalizedFirst}${normalizedInitial}`.slice(0, 27);
    // Les identifiants sont uniques sur toute la plateforme (tous clubs
    // confondus) : « thomasd », puis « thomasd2 », « thomasd3 »… La base
    // calcule le premier libre, sans plafond ; si une inscription simultanée
    // vient de le prendre, la création du compte est refusée et on passe au
    // suivant.
    const nextFree = async (skip: string[]) => {
      if (!admin) throw new Error("Missing server client");
      const { data, error } = await admin.rpc("internal_next_free_username", {
        p_base: base,
        p_skip: skip,
      });
      if (error) throw error;
      return typeof data === "string" ? data : null;
    };
    const username = await reserveUsername(nextFree, async (candidate) => {
      if (!admin) throw new Error("Missing server client");
      const { data: created, error: createError } =
        await admin.auth.admin.createUser({
          email: `${candidate}@${USERNAME_DOMAIN}`,
          password,
          email_confirm: true,
          user_metadata: {
            first_name: firstName,
            last_name: lastName,
          },
          // Lu par le déclencheur d'inscription ; non modifiable par le compte.
          app_metadata: { club_id: club.id },
        });
      if (createError) {
        if (isDuplicateError(createError)) return "taken";
        throw createError;
      }
      newUserId = created.user?.id ?? null;
      if (!newUserId) throw new Error("Account creation returned no user id");
      return "ok";
    });
    if (!username) {
      if (createdClubId) {
        await admin.rpc("discard_empty_club", { p_club_id: createdClubId });
        createdClubId = null;
      }
      return jsonResponse(
        { error: "Impossible de générer un identifiant disponible." },
        409,
      );
    }

    // Les automatismes de la base rangent ce qu'ils écrivent dans le club
    // annoncé par cet en-tête, que seule la clé de service peut fournir.
    const scoped = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { "x-club-id": club.id } },
    });

    const { data: updatedProfiles, error: updateError } = await scoped
      .from("profiles")
      .update({
        username,
        terms_version: consent.termsVersion,
        terms_accepted_at: new Date().toISOString(),
        age_confirmation: consent.ageConfirmation,
        updated_at: new Date().toISOString(),
      })
      .eq("id", newUserId)
      .eq("club_id", club.id)
      .select("id");
    if (updateError) throw updateError;
    // Aucune ligne modifiée = profil absent du club annoncé : le compte
    // aurait été créé sans identifiant ni preuve d'acceptation des
    // conditions. On échoue ; le bloc catch supprime le compte créé.
    if (!Array.isArray(updatedProfiles) || updatedProfiles.length !== 1) {
      throw new Error("Signed-up profile not found in the announced club");
    }

    if (mode === "create") {
      // Promotion du créateur et preuve d'acceptation du contrat du club, en
      // une seule transaction (public.found_club) : si la preuve ne peut pas
      // être enregistrée, rien n'est fait, et le club vide est supprimé
      // plus bas par discard_empty_club.
      const { error: founderError } = await scoped.rpc("found_club", {
        p_club_id: club.id,
        p_profile_id: newUserId,
        p_contract_version: clubContractVersion,
      });
      if (founderError) throw founderError;
    }

    // Le compte est créé : l'envoi du lien de confirmation est un plus. S'il
    // échoue, l'inscription reste réussie et l'adresse pourra être confirmée
    // plus tard depuis le profil. L'adresse est enregistrée (en attente de
    // confirmation) même quand l'envoi d'e-mails n'est pas encore configuré.
    let emailConfirmationSent = false;
    const publicAppUrl = Deno.env.get("PUBLIC_APP_URL")?.trim();
    const mail = readMailConfig();
    if (contactEmail) {
      try {
        const token = randomToken();
        const { data: shouldSend, error: emailError } = await admin.rpc(
          "request_contact_email",
          {
            p_profile_id: newUserId,
            p_email: contactEmail,
            p_token_hash: await sha256Hex(token),
          },
        );
        if (emailError) throw emailError;
        if (shouldSend === true && mail && publicAppUrl) {
          const link = confirmationLink(publicAppUrl, token);
          // Créateur d'un club : un seul e-mail d'accueil qui contient aussi
          // le lien de confirmation (fin d'essai, prix, premières étapes).
          const message = mode === "create"
            ? welcomeMail({
              firstName,
              username,
              clubName: club.name,
              ...(await readClubOffer(admin, club.id)),
              confirmLink: link,
              contactEmail: Deno.env.get("SUPPORT_EMAIL")?.trim() ||
                mail.fromEmail,
              appUrl: publicAppUrl,
            })
            : confirmationMail(link);
          await sendMail(mail, contactEmail, message.subject, message.text);
          emailConfirmationSent = true;
        } else if (shouldSend === false && mail) {
          // Adresse déjà confirmée sur un autre compte : on écrit à son
          // propriétaire avec son identifiant. La réponse à l'écran reste
          // identique, pour ne pas révéler qui a un compte.
          const { data: ownerUsername } = await admin.rpc(
            "username_for_confirmed_email",
            { p_email: contactEmail },
          );
          if (typeof ownerUsername === "string" && ownerUsername) {
            const taken = emailAlreadyUsedMail(ownerUsername, publicAppUrl);
            await sendMail(mail, contactEmail, taken.subject, taken.text);
            emailConfirmationSent = true;
          }
        }
      } catch (emailFailure) {
        console.error("register-account confirmation mail failure", emailFailure);
      }
    }

    return jsonResponse({
      username,
      clubName: club.name,
      status: mode === "create" ? "active" : "pending",
      emailConfirmationSent,
    });
  } catch (error) {
    console.error("register-account failure", error);

    if (newUserId && admin) {
      const { error: cleanupError } = await admin.auth.admin.deleteUser(
        newUserId,
        false,
      );
      if (cleanupError) {
        console.error("register-account cleanup failure", cleanupError);
      }
    }
    if (createdClubId && admin) {
      const { error: clubCleanupError } = await admin.rpc(
        "discard_empty_club",
        { p_club_id: createdClubId },
      );
      if (clubCleanupError) {
        console.error("register-account club cleanup failure", clubCleanupError);
      }
    }

    if (isWeakPasswordError(error)) {
      return jsonResponse({ error: WEAK_PASSWORD_MESSAGE }, 400);
    }
    return jsonResponse(
      { error: "La création du compte a échoué. Réessaie plus tard." },
      400,
    );
  }
}));
