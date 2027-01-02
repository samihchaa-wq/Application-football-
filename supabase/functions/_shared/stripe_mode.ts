// Le serveur choisit le mode selon la destination de la comptabilité.
// Une clé de test accidentellement installée en production ne change pas ce choix.
export function stripeMode(
  supabaseUrl: string,
  key: string | undefined,
): "live" | "test" | null {
  if (!key || !URL.canParse(supabaseUrl)) return null;
  const url = new URL(supabaseUrl);
  if (url.origin === "https://jvxkhgdopslctpcjrhzw.supabase.co") {
    return /^(sk|rk)_live_.+$/.test(key) ? "live" : null;
  }
  // Pile locale, y compris la passerelle du CLI Supabase sous Docker.
  const local = ["localhost", "127.0.0.1", "[::1]", "kong"].includes(url.hostname) ||
    url.hostname.startsWith("supabase_kong_");
  return local && /^https?:$/.test(url.protocol) && /^(sk|rk)_test_.+$/.test(key)
    ? "test"
    : null;
}
