-- Audit NE11 et NE12 : ménage autour des notifications.
--
-- NE11 : deux fonctions mortes (types de notification retirés, refusés par la
--   fonction d'envoi, appelées par aucune tâche ni aucun trigger).
-- NE12 : journaux qui grossissaient sans fin. Purge quotidienne :
--   - journal d'envoi par appareil : 90 jours ;
--   - journal « déjà envoyé » (anti-doublon par match et type) : 180 jours,
--     bien après le match, donc plus aucun risque de renvoi ;
--   - événements Live terminés : 30 jours.

drop function if exists public.push_closing_reminders();
drop function if exists public.push_on_match_insert();

create or replace function private.purge_notification_journals(p_now timestamptz default now())
returns integer
language plpgsql security definer
set search_path to ''
as $$
declare
  v_count integer := 0;
  v_n integer;
begin
  delete from public.push_delivery_log where created_at < p_now - interval '90 days';
  get diagnostics v_n = row_count;
  v_count := v_count + v_n;

  delete from public.push_notification_log where sent_at < p_now - interval '180 days';
  get diagnostics v_n = row_count;
  v_count := v_count + v_n;

  delete from private.match_live_notification_events
  where state in ('sent', 'cancelled') and created_at < p_now - interval '30 days';
  get diagnostics v_n = row_count;
  v_count := v_count + v_n;

  return v_count;
end;
$$;

alter function private.purge_notification_journals(timestamptz) owner to postgres;
revoke all on function private.purge_notification_journals(timestamptz) from public, anon, authenticated;

select cron.schedule(
  'purge-notification-journals',
  '33 3 * * *',
  $cron$select private.purge_notification_journals(now());$cron$
);
