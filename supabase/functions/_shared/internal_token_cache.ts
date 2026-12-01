// Garde-fou contre les appels anonymes à une fonction interne.
//
// send-push et account-email interrogeaient la base (internal_push_config)
// AVANT de vérifier la signature : n'importe qui pouvait donc faire lire la
// base en envoyant de fausses signatures. Ici le mot de passe interne est
// gardé en mémoire 60 s ; une fausse signature est rejetée sans toucher la
// base, et la base n'est relue pour un échec qu'au plus une fois toutes les
// 15 s par instance (le temps de suivre une rotation du mot de passe).
import { verifyInternalCall } from "./internal_call.ts";

const FRESH_MS = 60_000;
const RETRY_MS = 15_000;

let cached: { token: string; at: number } | null = null;

export function resetInternalTokenCache(): void {
  cached = null;
}

export async function verifyInternalCallCached(
  req: Request,
  functionName: string,
  fetchToken: () => Promise<string | null>,
  now: () => number = Date.now,
): Promise<boolean> {
  // Pas de signature : refus immédiat, sans base. La signature horodatée
  // (audit S02) compte seule quand elle est présente.
  const signature = req.headers.get("x-push-signature-v2")?.trim() ||
    req.headers.get("x-push-signature")?.trim() || "";
  if (!/^[0-9a-fA-F]{64}$/.test(signature)) return false;

  if (!cached || now() - cached.at > FRESH_MS) {
    const token = await fetchToken();
    if (!token) return false;
    cached = { token, at: now() };
  }
  if (await verifyInternalCall(req, cached.token, functionName)) return true;

  // Échec : le mot de passe a peut-être été changé. Une seule relecture par
  // fenêtre de 15 s, quel que soit le nombre de requêtes reçues.
  if (now() - cached.at < RETRY_MS) return false;
  const fresh = await fetchToken();
  if (!fresh) return false;
  cached = { token: fresh, at: now() };
  return verifyInternalCall(req, fresh, functionName);
}
