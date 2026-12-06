-- Audit S13 : toute modification faite depuis la console éditeur est journalisée.
--
-- Avant : platform_update_club (suspension, tarif, essai, quota) ne laissait
-- aucune trace de qui avait changé quoi, ni quand.
-- Maintenant : chaque appel écrit une ligne dans private.platform_audit_log
-- (opérateur, club, valeurs envoyées). Le journal n'est lisible par aucun
-- compte connecté.

create table if not exists private.platform_audit_log (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  operator_id uuid,
  club_id uuid,
  action text not null,
  details jsonb not null default '{}'::jsonb
);

alter table private.platform_audit_log enable row level security;
revoke all on table private.platform_audit_log from public, anon, authenticated;

create or replace function public.platform_update_club(
  p_club_id uuid,
  p_status text default null::text,
  p_subscription_status text default null::text,
  p_trial_ends_at timestamp with time zone default null::timestamp with time zone,
  p_current_period_end timestamp with time zone default null::timestamp with time zone,
  p_price_per_player_cents integer default null::integer,
  p_base_price_cents integer default null::integer,
  p_storage_quota_bytes bigint default null::bigint,
  p_notes text default null::text
) returns void
language plpgsql security definer
set search_path to ''
as $$
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;
  if not exists (select 1 from public.clubs where id = p_club_id) then
    raise exception 'Club inconnu.' using errcode = 'P0002';
  end if;

  insert into private.platform_audit_log (operator_id, club_id, action, details)
  values (
    (select private.uid()),
    p_club_id,
    'platform_update_club',
    jsonb_strip_nulls(jsonb_build_object(
      'status', p_status,
      'subscription_status', p_subscription_status,
      'trial_ends_at', p_trial_ends_at,
      'current_period_end', p_current_period_end,
      'price_per_player_cents', p_price_per_player_cents,
      'base_price_cents', p_base_price_cents,
      'storage_quota_bytes', p_storage_quota_bytes,
      'notes_changed', p_notes is not null
    ))
  );

  update public.clubs
  set status = coalesce(p_status, status),
      storage_quota_bytes = coalesce(p_storage_quota_bytes, storage_quota_bytes)
  where id = p_club_id;

  update public.club_subscriptions
  set status = coalesce(p_subscription_status, status),
      trial_ends_at = coalesce(p_trial_ends_at, trial_ends_at),
      current_period_end = coalesce(p_current_period_end, current_period_end),
      price_per_player_cents = coalesce(p_price_per_player_cents, price_per_player_cents),
      base_price_cents = coalesce(p_base_price_cents, base_price_cents),
      notes = coalesce(p_notes, notes),
      updated_at = now()
  where club_id = p_club_id;
end;
$$;
