-- Audit X05 : plafond interne d'e-mails par jour (le service gratuit coupe à
-- 300 par jour). Au-delà de 250, l'envoi est refusé côté serveur plutôt que
-- d'échouer sans explication ; une alerte « À faire » prévient l'éditeur dès
-- 200 envois et à 250.

alter table private.payment_alerts
  drop constraint payment_alerts_kind_check;
alter table private.payment_alerts
  add constraint payment_alerts_kind_check
  check (kind in ('dispute', 'refund_unmatched', 'payment_failed', 'sync_failed',
                  'anonymization_failed', 'email_quota', 'other'));

create table if not exists private.email_daily_usage (
  day date primary key,
  sent integer not null default 0
);

alter table private.email_daily_usage enable row level security;
revoke all on table private.email_daily_usage from public, anon, authenticated;

create or replace function public.consume_email_quota(p_limit integer default 250)
returns boolean
language plpgsql security definer
set search_path to ''
as $$
declare
  v_day date := (now() at time zone 'Europe/Paris')::date;
  v_sent integer;
begin
  insert into private.email_daily_usage (day, sent)
  values (v_day, 1)
  on conflict (day) do update set sent = private.email_daily_usage.sent + 1
  returning sent into v_sent;

  if v_sent = 200 or v_sent = p_limit then
    insert into private.payment_alerts (kind, stripe_object_id, message)
    values (
      'email_quota',
      'email-quota:' || v_day::text || ':' || v_sent::text,
      case when v_sent >= p_limit
        then 'Plafond d''e-mails atteint aujourd''hui (' || p_limit || ') : les envois suivants sont refusés jusqu''à demain.'
        else 'Déjà 200 e-mails envoyés aujourd''hui (limite du service : 300).'
      end
    )
    on conflict (stripe_object_id) do nothing;
  end if;

  return v_sent <= p_limit;
end;
$$;

revoke all on function public.consume_email_quota(integer) from public, anon, authenticated;
grant execute on function public.consume_email_quota(integer) to service_role;
