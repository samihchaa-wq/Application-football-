-- Audit TA3 : une tâche planifiée qui échoue pour un club était avalée (cron « réussi »,
-- simple avertissement dans des journaux purgés à 2 jours). Désormais : alerte « À faire »
-- pour l'éditeur, une seule par tâche et par jour (pas de rafale d'e-mails).
alter table private.payment_alerts drop constraint payment_alerts_kind_check;
alter table private.payment_alerts
  add constraint payment_alerts_kind_check
  check (kind in ('dispute', 'refund_unmatched', 'payment_failed', 'sync_failed',
                  'anonymization_failed', 'email_quota', 'task_failed', 'other'));

create or replace function private.report_scheduled_task_failure(
  p_sql text, p_club uuid, p_message text, p_state text
) returns void
language plpgsql security definer
set search_path to ''
as $$
begin
  insert into private.payment_alerts (kind, stripe_object_id, message)
  values (
    'task_failed',
    'task:' || md5(p_sql) || ':' || current_date::text,
    left('Tâche planifiée en échec (club ' || coalesce(p_club::text, '?') || ', ' || p_state || ') : '
      || p_message || ' — ' || left(p_sql, 120), 500)
  )
  on conflict (stripe_object_id) do nothing;
exception when others then
  raise warning 'Alerte de tâche en échec impossible : %', sqlerrm;
end;
$$;
revoke all on function private.report_scheduled_task_failure(text, uuid, text, text)
  from public, anon, authenticated;

create or replace function private.run_for_each_club(p_sql text)
returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  v_club uuid;
begin
  for v_club in
    select club.id from public.clubs club where club.status = 'active' order by club.created_at
  loop
    begin
      perform set_config('app.club_id', v_club::text, true);
      execute p_sql;
    exception when others then
      raise warning 'Traitement planifié en échec pour le club %: % (%)',
        v_club, sqlerrm, sqlstate;
      perform private.report_scheduled_task_failure(p_sql, v_club, sqlerrm, sqlstate);
    end;
  end loop;
  perform set_config('app.club_id', '', true);
end;
$$;

create or replace function private.run_for_each_club_with_due_live_events(p_sql text)
returns void
language plpgsql security definer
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
      perform private.report_scheduled_task_failure(p_sql, v_club, sqlerrm, sqlstate);
    end;
  end loop;
  perform set_config('app.club_id', '', true);
end;
$$;
