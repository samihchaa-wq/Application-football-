// Sites autorisés à appeler les fonctions depuis un navigateur.
//
// Avant : `Access-Control-Allow-Origin: *` sur 8 fonctions, donc n'importe
// quel site web pouvait faire appeler l'API par le navigateur d'un visiteur.
// Maintenant : seule l'application officielle (et les adresses listées dans
// ALLOWED_ORIGINS, séparées par des virgules) est acceptée. Un navigateur
// qui annonce une autre origine reçoit 403 sans que la fonction s'exécute.
// Les appels sans en-tête Origin (serveur à serveur, tâches planifiées)
// ne sont pas touchés.
const DEFAULT_ORIGINS = ["https://app.petitfilet.fr"];

function originOf(value: string | undefined | null): string | null {
  if (!value) return null;
  try {
    const url = new URL(value.trim());
    if (url.protocol !== "https:" && url.hostname !== "localhost") return null;
    return url.origin;
  } catch {
    return null;
  }
}

export function allowedOrigins(
  getEnv: (name: string) => string | undefined,
): Set<string> {
  const origins = new Set<string>(DEFAULT_ORIGINS);
  const appOrigin = originOf(getEnv("PUBLIC_APP_URL"));
  if (appOrigin) origins.add(appOrigin);
  for (const raw of (getEnv("ALLOWED_ORIGINS") ?? "").split(",")) {
    const origin = originOf(raw);
    if (origin) origins.add(origin);
  }
  return origins;
}

type Handler = (req: Request) => Response | Promise<Response>;

export function withCors(
  handler: Handler,
  getEnv: (name: string) => string | undefined = (name) => Deno.env.get(name),
): Handler {
  return async (req: Request) => {
    const origin = req.headers.get("origin");
    if (origin === null) return await handler(req);

    if (!allowedOrigins(getEnv).has(origin)) {
      return new Response(JSON.stringify({ error: "Origin not allowed" }), {
        status: 403,
        headers: { "Content-Type": "application/json", Vary: "Origin" },
      });
    }

    const response = await handler(req);
    const headers = new Headers(response.headers);
    headers.set("Access-Control-Allow-Origin", origin);
    headers.set("Vary", "Origin");
    return new Response(response.body, {
      status: response.status,
      statusText: response.statusText,
      headers,
    });
  };
}
