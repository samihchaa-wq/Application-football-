-- Audit performance 02/12 : le journal des tâches planifiées (cron.job_run_details)
-- pèse 56 Mo sur 94 Mo de base (200 000 lignes pour 7 jours, car des tâches
-- tournent chaque minute). On ne garde plus que 2 jours (avant : 7).
-- Reprogramme la tâche de purge existante (même nom, même heure).
do $$
begin
  perform cron.unschedule('purge-cron-job-run-details');
exception when others then
  null; -- tâche absente : on la crée simplement
end $$;

select cron.schedule(
  'purge-cron-job-run-details',
  '23 3 * * *',
  $cron$delete from cron.job_run_details where end_time < now() - interval '2 days'$cron$
);
