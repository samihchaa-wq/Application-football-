-- Audit RGPD RG9 : l'historique des notifications est promis effacé après
-- 90 jours, mais la purge ne tournait qu'à l'enregistrement d'une nouvelle
-- notification : un club silencieux gardait ses lignes. Tâche nocturne.

select cron.schedule(
  'purge-notification-history',
  '53 3 * * *',
  $cron$delete from private.notification_history where created_at < now() - interval '90 days'$cron$
);
