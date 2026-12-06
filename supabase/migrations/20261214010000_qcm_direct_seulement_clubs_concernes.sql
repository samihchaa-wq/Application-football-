-- CHG-02 : la tâche du direct (toutes les 5 secondes) ne parcourt plus tous
-- les clubs, seulement ceux qui ont une notification de direct à envoyer.
--
-- Avant : private.run_for_each_club exécutait la tâche pour chaque club actif,
-- 12 fois par minute et par club, même sans match en cours : la charge
-- grandissait avec le nombre de clubs. Maintenant : un club n'est parcouru que
-- s'il a au moins un événement de direct en attente et échu. Le traitement
-- d'un club reste exactement le même (même fonction, même réglage de club).

create or replace function private.run_for_each_club_with_due_live_events(p_sql text)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_club uuid;
begin
  for v_club in
    select club.id
    from public.clubs club
    where club.status = 'active'
      and exists (
        select 1
        from private.match_live_notification_events event
        where event.club_id = club.id
          and event.state = 'pending'
          and event.due_at <= now()
      )
    order by club.created_at
  loop
    begin
      perform set_config('app.club_id', v_club::text, true);
      execute p_sql;
    exception when others then
      raise warning 'Traitement du direct en échec pour le club %: % (%)',
        v_club, sqlerrm, sqlstate;
    end;
  end loop;
  perform set_config('app.club_id', '', true);
end;
$$;

revoke all on function private.run_for_each_club_with_due_live_events(text)
  from public, anon, authenticated;
grant execute on function private.run_for_each_club_with_due_live_events(text) to club_scope;

comment on function private.run_for_each_club_with_due_live_events(text) is
  'Comme run_for_each_club, mais seulement pour les clubs qui ont une notification de direct en attente et échue.';

select cron.alter_job(
  job_id := (select jobid from cron.job where jobname = 'live-match-notification-dispatch'),
  command := $cmd$select private.run_for_each_club_with_due_live_events('select private.process_due_match_live_notifications(50)');$cmd$
);
