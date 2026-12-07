// Gestion des comptes par un admin : réinitialisation par lien à usage unique
// et suppression.
//
// La création de compte se fait exclusivement par auto-inscription
// (`register-account`), qui applique le limiteur de débit. L'ancienne action
// `invite` a été retirée : elle n'avait aucun appelant et contournait
// entièrement ce limiteur.
import type {
  createClient,
  SupabaseClient,
} from "jsr:@supabase/supabase-js@2.95.0";
import {
  readBoundedJson,
  RequestBodyTooLargeError,
} from "../send-push/request_security.ts";

export interface ManageUserDependencies {
  createClient: typeof createClient;
  getEnv: (name: string) => string | undefined;
  /// Prévient un administrateur, à son adresse confirmée, qu'un autre
  /// administrateur du club a demandé un lien de réinitialisation de son mot
  /// de passe. Absente : aucun e-mail (tests, envoi non configuré).
  notifyAdminPasswordReset?: (email: string) => Promise<void>;
}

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

function isUserNotFound(error: {
  status?: number;
  code?: string;
  message?: string;
}): boolean {
  return error.status === 404 ||
    error.code === "user_not_found" ||
    error.message?.toLowerCase().includes("user not found") === true;
}

function scannerSafeRecoveryLink(
  actionLink: string,
  publicAppUrl: string,
): string {
  const actionUrl = new URL(actionLink);
  // Dans l'action_link Supabase, `token` est déjà le token hash attendu par
  // POST /verify. Ne jamais exposer l'action_link lui-même : les robots
  // d'aperçu des messageries suivent les GET et consomment les liens à usage
  // unique avant le joueur.
  const tokenHash = actionUrl.searchParams.get("token");
  if (!tokenHash) {
    throw new Error("Recovery action link has no token hash");
  }

  const appRoute = new URLSearchParams({
    recovery: "1",
    token_hash: tokenHash,
  });
  // Le token reste dans le fragment. Un fragment URL n'est jamais envoyé dans
  // la requête HTTP vers GitHub Pages : un scanner peut précharger l'app sans
  // pouvoir consommer le token Supabase.
  return `${publicAppUrl}#/auth/new-password?${appRoute.toString()}`;
}

async function deleteProfileWithRetry(
  admin: SupabaseClient,
  userId: string,
): Promise<void> {
  let lastError: unknown = null;
  for (let attempt = 0; attempt < 3; attempt++) {
    const { error } = await admin.from("profiles").delete().eq("id", userId);
    if (!error) {
      const { data: remaining, error: verifyError } = await admin
        .from("profiles")
        .select("id")
        .eq("id", userId)
        .maybeSingle();
      if (verifyError) throw verifyError;
      if (!remaining) return;
      lastError = new Error("Profile still exists after deletion");
    } else {
      lastError = error;
    }
    await new Promise((resolve) => setTimeout(resolve, 150 * (attempt + 1)));
  }
  throw lastError ?? new Error("Profile deletion failed");
}

/// Comptes du club de démonstration, partagés entre prospects : ni
/// suppression ni changement de mot de passe depuis l'application (la base
/// refuse aussi, voir 20261203020000_protection_comptes_demo.sql).
export function isDemoAccount(id: string): boolean {
  return id.toLowerCase().startsWith("de000000-0000-4000-8000-");
}

/// E-mail envoyé à un administrateur quand un autre administrateur du club a
/// demandé un lien pour changer son mot de passe.
export function adminPasswordResetAlertMail(
  contact: string,
): { subject: string; text: string } {
  return {
    subject: "Un lien pour changer ton mot de passe a été créé",
    text: [
      "Bonjour,",
      "",
      "Un autre administrateur de ton club vient de créer un lien pour changer le mot de passe de ton compte.",
      "",
      "Si c’est à ta demande, tu n’as rien à faire.",
      `Sinon, change ton mot de passe dès que possible depuis ton profil, et préviens-nous : ${contact}`,
    ].join("\n"),
  };
}

const DEMO_ACCOUNT_ERROR =
  "Compte de démonstration : il ne peut être ni supprimé ni changé de mot de passe.";

/// Niveau d'authentification porté par le jeton déjà vérifié par Auth :
/// « aal2 » après un code de double authentification, « aal1 » sinon.
/// Un jeton illisible compte comme « aal1 » (jamais plus de droits).
export function tokenAssuranceLevel(token: string): "aal1" | "aal2" {
  try {
    const payload = token.split(".")[1];
    if (!payload) return "aal1";
    const normalized = payload.replace(/-/g, "+").replace(/_/g, "/");
    const padded = normalized + "=".repeat((4 - normalized.length % 4) % 4);
    const claims = JSON.parse(atob(padded));
    return claims?.aal === "aal2" ? "aal2" : "aal1";
  } catch {
    return "aal1";
  }
}

/// Double authentification des administrateurs (audit du 26/11/2026, point 39).
///
/// - Un admin qui a activé la double authentification doit avoir saisi son
///   code dans cette session : un mot de passe volé seul ne suffit plus.
/// - Un admin qui ne l'a pas activée passe, sauf si ADMIN_MFA_REQUIRED vaut
///   « true » sur le serveur. Ce réglage reste éteint tant que la propriétaire
///   n'a pas décidé de rendre la double authentification obligatoire.
///
/// Retourne null si l'action est permise, sinon le refus à renvoyer.
export function adminMfaRefusal(input: {
  aal: "aal1" | "aal2";
  hasVerifiedFactor: boolean;
  required: boolean;
}): { error: string; code: string } | null {
  if (input.aal === "aal2") return null;
  if (input.hasVerifiedFactor) {
    return {
      error:
        "Saisis le code de ton application d’authentification pour continuer.",
      code: "mfa_required",
    };
  }
  if (input.required) {
    return {
      error:
        "Active la double authentification dans ton profil pour faire cette action.",
      code: "mfa_enrollment_required",
    };
  }
  return null;
}

export function createManageUserHandler({
  createClient,
  getEnv,
  notifyAdminPasswordReset,
}: ManageUserDependencies): (req: Request) => Promise<Response> {
  return async (req: Request) => {
    if (req.method === "OPTIONS") {
      return new Response("ok", { headers: corsHeaders });
    }
    if (req.method !== "POST") {
      return jsonResponse({ error: "Method not allowed" }, 405);
    }

    try {
      const authHeader = req.headers.get("Authorization");
      if (!authHeader?.startsWith("Bearer ")) {
        return jsonResponse({
          error: "Missing or invalid authorization header",
        }, 401);
      }
      const contentLength = Number(req.headers.get("content-length") ?? "0");
      if (contentLength > 16_384) {
        return jsonResponse({ error: "Request body too large" }, 413);
      }

      const supabaseUrl = getEnv("SUPABASE_URL");
      const serviceRoleKey = getEnv("SUPABASE_SERVICE_ROLE_KEY");
      const anonKey = getEnv("SUPABASE_ANON_KEY");
      // Adresse publique de l'application, pour les liens de réinitialisation.
      const publicAppUrl = getEnv("PUBLIC_APP_URL")?.trim();
      if (!supabaseUrl || !serviceRoleKey || !anonKey || !publicAppUrl) {
        throw new Error("Missing server configuration");
      }

      const token = authHeader.slice("Bearer ".length);
      const callerClient = createClient(supabaseUrl, anonKey, {
        global: { headers: { Authorization: authHeader } },
      });
      const { data: userData, error: userError } = await callerClient.auth
        .getUser(token);
      if (userError || !userData.user) {
        return jsonResponse({ error: "Invalid authenticated user" }, 401);
      }

      const lookup = createClient(supabaseUrl, serviceRoleKey, {
        auth: { persistSession: false, autoRefreshToken: false },
      });
      const { data: callerProfile, error: profileError } = await lookup
        .from("profiles")
        .select("role,status,club_id")
        .eq("id", userData.user.id)
        .single();

      // L'en-tête de taille peut mentir (envoi fractionné) : le corps est lu
      // une seule fois, par morceaux, et coupé au-delà de la limite, pour
      // toutes les actions (y compris la suppression de son propre compte).
      let body: Record<string, unknown>;
      try {
        body = await readBoundedJson<Record<string, unknown>>(req, 16_384);
      } catch (error) {
        if (error instanceof RequestBodyTooLargeError) {
          return jsonResponse({ error: "Request body too large" }, 413);
        }
        return jsonResponse({ error: "Invalid request body" }, 400);
      }
      if (body === null || typeof body !== "object" || Array.isArray(body)) {
        return jsonResponse({ error: "Invalid request body" }, 400);
      }

      // Suppression de son propre compte (droit à l'effacement du RGPD) :
      // ouverte à tout membre, sans passer par un administrateur.
      if (String(body.action ?? "") === "delete-self") {
        const selfClubId = String(callerProfile?.club_id ?? "");
        if (profileError || !selfClubId) {
          return jsonResponse({ error: "Compte introuvable." }, 404);
        }
        const scoped = createClient(supabaseUrl, serviceRoleKey, {
          auth: { persistSession: false, autoRefreshToken: false },
          global: { headers: { "x-club-id": selfClubId } },
        });
        const selfId = userData.user.id;
        if (isDemoAccount(selfId)) {
          return jsonResponse({ error: DEMO_ACCOUNT_ERROR }, 403);
        }

        // Le dernier administrateur d'un club qui a d'autres membres doit
        // d'abord nommer un autre administrateur : sinon plus personne ne
        // pourrait gérer le club.
        if (
          callerProfile.role === "admin" && callerProfile.status === "active"
        ) {
          const { count: adminCount, error: adminError } = await scoped
            .from("profiles")
            .select("id", { count: "exact", head: true })
            .eq("role", "admin")
            .eq("status", "active")
            .eq("club_id", selfClubId);
          if (adminError) throw adminError;
          const { count: memberCount, error: memberError } = await scoped
            .from("profiles")
            .select("id", { count: "exact", head: true })
            .eq("club_id", selfClubId)
            .neq("id", selfId);
          if (memberError) throw memberError;
          if ((adminCount ?? 0) <= 1 && (memberCount ?? 0) > 0) {
            return jsonResponse(
              {
                error:
                  "Tu es le seul administrateur du club : nomme un autre administrateur avant de supprimer ton compte.",
              },
              409,
            );
          }
        }

        // Seul membre du club (un admin seul) : le club ne doit pas rester
        // orphelin. Un abonnement payé en cours bloque la suppression : il faut
        // d'abord le clôturer avec l'éditeur. Sinon le club est effacé avec
        // le compte (les factures restent, sans lien vers le club).
        let soleMemberClub = false;
        if (
          callerProfile.role === "admin" && callerProfile.status === "active"
        ) {
          const { count: otherMembers, error: othersError } = await scoped
            .from("profiles")
            .select("id", { count: "exact", head: true })
            .eq("club_id", selfClubId)
            .neq("id", selfId);
          if (othersError) throw othersError;
          soleMemberClub = (otherMembers ?? 0) === 0;
        }
        if (soleMemberClub) {
          const { data: subscription, error: subscriptionError } = await scoped
            .from("club_subscriptions")
            .select("status, current_period_end")
            .eq("club_id", selfClubId)
            .maybeSingle();
          if (subscriptionError) throw subscriptionError;
          const paidUntil = Date.parse(
            String(subscription?.current_period_end ?? ""),
          );
          if (
            ["active", "past_due"].includes(String(subscription?.status)) &&
            Number.isFinite(paidUntil) && paidUntil > Date.now()
          ) {
            return jsonResponse(
              {
                error:
                  "Ton club a un abonnement payé en cours : contacte l'éditeur pour le clôturer avant de supprimer ton compte.",
              },
              409,
            );
          }
        }

        const { error: prepareError } = await scoped.rpc(
          "prepare_profile_for_hard_deletion",
          { p_profile_id: selfId },
        );
        if (prepareError) throw prepareError;
        const { error: authDeleteError } = await scoped.auth.admin.deleteUser(
          selfId,
          false,
        );
        if (authDeleteError && !isUserNotFound(authDeleteError)) {
          throw authDeleteError;
        }
        await deleteProfileWithRetry(scoped, selfId);
        if (soleMemberClub) {
          const { error: eraseError } = await scoped.rpc("erase_empty_club", {
            p_club_id: selfClubId,
          });
          if (eraseError) {
            // Le compte est déjà effacé : le club sans membre sera effacé à la
            // main (docs/RGPD_EFFACEMENT_CLUB.md).
            console.error("delete-self: club non effacé", eraseError.message);
            return jsonResponse({ deleted: true, club_erased: false });
          }
          return jsonResponse({ deleted: true, club_erased: true });
        }
        return jsonResponse({ deleted: true });
      }

      if (
        profileError ||
        String(callerProfile?.role) !== "admin" ||
        callerProfile?.status !== "active"
      ) {
        return jsonResponse({ error: "Active admin role required" }, 403);
      }

      // Le même prédicat SQL protège les RPC et cette fonction Edge. Il relit
      // le profil ET le club en base : un ancien JWT d'admin ne contourne pas
      // une suspension. Le client conserve le JWT vérifié du demandeur ; ne
      // jamais faire cette vérification avec la clé de service.
      const { data: clubAdminAllowed, error: clubAccessError } =
        await callerClient.rpc("is_admin");
      if (clubAccessError || clubAdminAllowed !== true) {
        return jsonResponse(
          { error: "Active club administrator required" },
          403,
        );
      }

      // Actions sensibles (lien de nouveau mot de passe, suppression d'un
      // compte) : code de double authentification exigé si l'admin l'a activée.
      const mfaRefusal = adminMfaRefusal({
        aal: tokenAssuranceLevel(token),
        hasVerifiedFactor: (userData.user.factors ?? []).some(
          (factor) => factor.status === "verified",
        ),
        required: getEnv("ADMIN_MFA_REQUIRED")?.trim().toLowerCase() === "true",
      });
      if (mfaRefusal) {
        return jsonResponse(mfaRefusal, 403);
      }

      // La clé de service passe outre les règles d'accès de la base : le
      // cloisonnement entre clubs est donc appliqué ici, explicitement. Un
      // administrateur n'agit que sur les comptes de son propre club.
      const clubId = String(callerProfile.club_id ?? "");
      if (!clubId) {
        return jsonResponse({ error: "Active admin role required" }, 403);
      }
      const admin = createClient(supabaseUrl, serviceRoleKey, {
        auth: { persistSession: false, autoRefreshToken: false },
        global: { headers: { "x-club-id": clubId } },
      });

      const action = String(body.action ?? "");

      if (action === "reset-password") {
        const userId = String(body.userId ?? "");
        const uuidIsValid =
          /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
            .test(userId);
        if (!uuidIsValid) {
          return jsonResponse({ error: "Valid user id is required" }, 400);
        }
        if (isDemoAccount(userId)) {
          return jsonResponse({ error: DEMO_ACCOUNT_ERROR }, 403);
        }
        if (userId === userData.user.id) {
          return jsonResponse(
            { error: "Utilise ton profil pour modifier ton mot de passe." },
            400,
          );
        }
        if (userId === "00000000-0000-0000-0000-000000000001") {
          return jsonResponse({ error: "Compte technique protégé." }, 400);
        }

        const { data: targetProfile, error: targetError } = await admin
          .from("profiles")
          .select("id,status,role,contact_email")
          .eq("id", userId)
          .eq("club_id", clubId)
          .maybeSingle();
        if (targetError || !targetProfile) {
          return jsonResponse({ error: "Target account not found" }, 404);
        }
        if (targetProfile.status === "archived") {
          return jsonResponse({ error: "Réactive d’abord ce compte." }, 409);
        }

        const { data: targetUser, error: targetUserError } = await admin.auth
          .admin.getUserById(userId);
        if (targetUserError || !targetUser.user?.email) {
          if (targetUserError && isUserNotFound(targetUserError)) {
            return jsonResponse(
              {
                error:
                  "Ce profil n’a plus de compte de connexion. Supprime-le puis recrée son accès.",
              },
              409,
            );
          }
          throw targetUserError ?? new Error("Target account has no email");
        }

        const { data: linkData, error: linkError } = await admin.auth.admin
          .generateLink({
            type: "recovery",
            email: targetUser.user.email,
            options: {
              redirectTo: publicAppUrl,
            },
          });
        if (linkError) throw linkError;

        // Un administrateur qui réinitialise le mot de passe d'un autre
        // administrateur obtient de quoi entrer dans son compte : la personne
        // concernée est prévenue, pour pouvoir réagir si elle n'a rien demandé.
        // L'alerte ne bloque jamais la réinitialisation.
        const contactEmail = typeof targetProfile.contact_email === "string"
          ? targetProfile.contact_email.trim()
          : "";
        if (
          targetProfile.role === "admin" && contactEmail &&
          notifyAdminPasswordReset
        ) {
          try {
            await notifyAdminPasswordReset(contactEmail);
          } catch (error) {
            console.error("manage-user admin reset alert failure", error);
          }
        }

        return jsonResponse({
          reset: true,
          resetLink: scannerSafeRecoveryLink(
            linkData.properties.action_link,
            publicAppUrl,
          ),
        });
      }

      if (action === "delete") {
        const userId = String(body.userId ?? "");
        const uuidIsValid =
          /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
            .test(userId);
        if (!uuidIsValid) {
          return jsonResponse({ error: "Valid user id is required" }, 400);
        }
        if (isDemoAccount(userId)) {
          return jsonResponse({ error: DEMO_ACCOUNT_ERROR }, 403);
        }
        if (userId === userData.user.id) {
          return jsonResponse(
            { error: "You cannot delete your own account" },
            400,
          );
        }
        if (userId === "00000000-0000-0000-0000-000000000001") {
          return jsonResponse(
            { error: "The historical import actor cannot be deleted" },
            400,
          );
        }

        const { data: targetProfile, error: targetError } = await admin
          .from("profiles")
          .select("role,status")
          .eq("id", userId)
          .eq("club_id", clubId)
          .maybeSingle();
        if (targetError || !targetProfile) {
          return jsonResponse({ error: "Target account not found" }, 404);
        }

        if (
          targetProfile.role === "admin" &&
          targetProfile.status === "active"
        ) {
          const { count, error: countError } = await admin
            .from("profiles")
            .select("id", { count: "exact", head: true })
            .eq("role", "admin")
            .eq("status", "active")
            .eq("club_id", clubId);
          if (countError) throw countError;
          if ((count ?? 0) <= 1) {
            return jsonResponse(
              { error: "The last active admin cannot be deleted" },
              409,
            );
          }
        }

        // Cette préparation est idempotente : une nouvelle tentative peut donc
        // reprendre proprement si une précédente suppression s'est interrompue.
        const { error: prepareError } = await admin.rpc(
          "prepare_profile_for_hard_deletion",
          { p_profile_id: userId },
        );
        if (prepareError) throw prepareError;

        const { error: authDeleteError } = await admin.auth.admin.deleteUser(
          userId,
          false,
        );
        if (authDeleteError && !isUserNotFound(authDeleteError)) {
          throw authDeleteError;
        }

        // La suppression Auth et celle du profil ne peuvent pas partager une
        // transaction. On rend donc la deuxième moitié répétable et vérifiée.
        await deleteProfileWithRetry(admin, userId);

        return jsonResponse({ deleted: true });
      }

      return jsonResponse({ error: "Unsupported action" }, 400);
    } catch (error) {
      console.error("manage-user failure", error);
      return jsonResponse(
        { error: "La demande n’a pas pu être traitée." },
        500,
      );
    }
  };
}
