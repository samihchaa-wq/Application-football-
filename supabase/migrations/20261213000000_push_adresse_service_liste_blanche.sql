-- Faille « SSRF » des notifications : un membre pouvait enregistrer comme
-- « service de notification » n'importe quelle adresse HTTPS (y compris par
-- l'API directe, la politique d'insertion le permettait), et le serveur y
-- envoyait ensuite une requête. Seuls les services push des navigateurs
-- (Chrome/Android, Firefox, Safari, Edge) sont désormais acceptés.
--
-- NOT VALID : les lignes déjà présentes ne bloquent pas la migration ; la
-- contrainte s'applique à toute nouvelle ligne et à toute modification.
-- Les adresses en `.invalid` (réservées par la norme, jamais résolues) restent
-- permises : ce sont les fausses adresses des tests de base.
-- La liste est la même que dans supabase/functions/send-push/delivery_policy.ts
-- (le serveur la revérifie avant chaque envoi).
alter table public.push_subscriptions
  add constraint push_subscriptions_endpoint_service_connu
  check (
    endpoint ~* '^https://(fcm\.googleapis\.com|([a-z0-9-]+\.)+push\.services\.mozilla\.com|([a-z0-9-]+\.)+push\.apple\.com|([a-z0-9-]+\.)+notify\.windows\.com|([a-z0-9-]+\.)*invalid)/'
  ) not valid;
