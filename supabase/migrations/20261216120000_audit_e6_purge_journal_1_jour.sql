-- Audit E6 : club_venues avait deux règles de lecture cumulées pour un admin
-- (lecture membre + règle admin « tout »), évaluées toutes les deux à chaque
-- lecture. La règle admin ne garde plus que l'écriture ; la lecture reste
-- celle du membre (l'admin est membre de son club).
drop policy club_venues_admin_write on public.club_venues;

create policy club_venues_admin_insert
on public.club_venues for insert to authenticated
with check (
  club_id = (select private.current_club_id())
  and (select private.is_admin())
);

create policy club_venues_admin_update
on public.club_venues for update to authenticated
using (
  club_id = (select private.current_club_id())
  and (select private.is_admin())
)
with check (
  club_id = (select private.current_club_id())
  and (select private.is_admin())
);

create policy club_venues_admin_delete
on public.club_venues for delete to authenticated
using (
  club_id = (select private.current_club_id())
  and (select private.is_admin())
);

-- Journal des tâches planifiées : 1 jour conservé (avant : 2).
do $$
begin
  perform cron.unschedule('purge-cron-job-run-details');
exception when others then
  null;
end $$;

select cron.schedule(
  'purge-cron-job-run-details',
  '23 3 * * *',
  $cron$delete from cron.job_run_details where end_time < now() - interval '1 day'$cron$
);
