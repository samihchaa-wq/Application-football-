import type { SupabaseClient } from "npm:@supabase/supabase-js@2.95.0";

/// Un appareil abonné aux notifications.
export type SubscriptionRow = {
  profile_id?: string;
  endpoint: string;
  p256dh: string;
  auth: string;
};

/// Les identifiants voyagent dans l'adresse de la requête. Au-delà d'environ
/// 200, le serveur la refuse (414) : personne n'était prévenu, sans erreur.
const PROFILES_PER_READ = 100;

/// Appareils abonnés de ces profils, lus par lots.
export async function subscriptionsOf(
  supabase: Pick<SupabaseClient, "from">,
  profileIds: string[],
): Promise<SubscriptionRow[]> {
  const ids = [...new Set(profileIds)];
  const rows = new Map<string, SubscriptionRow>();
  for (let start = 0; start < ids.length; start += PROFILES_PER_READ) {
    const batch = ids.slice(start, start + PROFILES_PER_READ);
    // Reprendre uniquement la lecture du lot en panne, jamais l’envoi.
    for (let attempt = 0; attempt < 2; attempt++) {
      try {
        const { data, error, status } = await supabase
          .from("push_subscriptions")
          .select("profile_id, endpoint, p256dh, auth")
          .in("profile_id", batch);
        if (!error) {
          for (const row of data ?? []) rows.set(row.endpoint, row);
          break;
        }
        if (attempt || (status > 0 && status < 500 && status !== 408 && status !== 429)) {
          console.error("send-push subscriptions unavailable", status, batch.length);
          break;
        }
      } catch {
        if (attempt) {
          console.error("send-push subscriptions network failure", batch.length);
          break;
        }
      }
      await new Promise((resolve) => setTimeout(resolve, 200));
    }
  }
  return [...rows.values()];
}
