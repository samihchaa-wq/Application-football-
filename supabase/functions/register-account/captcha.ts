// Captcha Cloudflare Turnstile, côté serveur.
//
// Activé seulement quand le secret TURNSTILE_SECRET_KEY est défini sur la
// fonction : tant qu'il est absent, l'inscription fonctionne comme avant (le
// quota par origine reste la protection). Dès qu'il est défini, une
// inscription sans jeton valide est refusée. Le formulaire de l'appli doit
// alors envoyer le jeton du widget dans le champ `captchaToken`.
const VERIFY_URL = "https://challenges.cloudflare.com/turnstile/v0/siteverify";
const MAX_TOKEN_LENGTH = 2_048;

export type CaptchaResult = "disabled" | "ok" | "missing" | "failed";

export async function checkCaptcha(
  token: unknown,
  secret: string | undefined,
  remoteIp: string,
  fetchFn: typeof fetch = fetch,
): Promise<CaptchaResult> {
  if (!secret) return "disabled";
  if (
    typeof token !== "string" || token.length === 0 ||
    token.length > MAX_TOKEN_LENGTH
  ) {
    return "missing";
  }
  const form = new URLSearchParams({ secret, response: token });
  if (remoteIp && remoteIp !== "unknown") form.set("remoteip", remoteIp);
  try {
    const response = await fetchFn(VERIFY_URL, {
      method: "POST",
      body: form,
      signal: AbortSignal.timeout(5_000),
    });
    if (!response.ok) return "failed";
    const result = await response.json();
    return result?.success === true ? "ok" : "failed";
  } catch {
    // Service du captcha injoignable : on refuse plutôt que de laisser
    // passer (sinon couper le captcha suffirait à le contourner).
    return "failed";
  }
}
