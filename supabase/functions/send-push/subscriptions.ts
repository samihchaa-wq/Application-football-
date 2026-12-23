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
  const rows: SubscriptionRow[] = [];
  for (let start = 0; start < profileIds.length; start += PROFILES_PER_READ) {
    const { data, error } = await supabase
      .from("push_subscriptions")
      .select("profile_id, endpoint, p256dh, auth")
      .in("profile_id", profileIds.slice(start, start + PROFILES_PER_READ));
    // Un lot illisible ne prive pas les autres de leur notification.
    if (error) console.error("send-push subscriptions failure", error);
    rows.push(...(data ?? []));
  }
  return rows;
}
