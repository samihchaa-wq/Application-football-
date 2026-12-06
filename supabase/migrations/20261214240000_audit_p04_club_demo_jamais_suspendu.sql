-- Audit P04 : un club de démonstration (ou de test) ne doit jamais être
-- suspendu en silence par la tâche de 04:23.
--
-- Avant : rien en base ne distinguait un club de démo d'un vrai club. Le jour
-- où sa période payée se terminait, la suspension automatique le bloquait
-- sans prévenir, et les prospects trouvaient une démo fermée.
-- Après : un repère « club de démonstration » (clubs.is_demo). La suspension
-- automatique ignore ces clubs. La suspension manuelle par l'éditeur reste
-- possible.

alter table public.clubs
  add column if not exists is_demo boolean not null default false;

comment on column public.clubs.is_demo is
  'Club de démonstration ou de test : jamais suspendu automatiquement pour impayé. La suspension manuelle par l''éditeur reste possible.';

-- Les clubs de démo déjà en base : ceux qui portent les comptes fixes
-- de000000-0000-4000-8000-… (voir supabase/demo/club_demo.sql).
update public.clubs club
set is_demo = true
where club.id in (
  select profile.club_id
  from public.profiles profile
  where profile.id::text like 'de000000-0000-4000-8000-%'
    and profile.club_id is not null
);

-- Même fonction qu'avant (20261124020000), avec l'exclusion des clubs de démo.
create or replace function private.suspend_unpaid_clubs(p_now timestamptz default now())
returns integer
language plpgsql
set search_path to ''
as $$
declare
  v_count integer;
begin
  with overdue as (
    update public.club_subscriptions sub
    set auto_suspended_at = p_now,
        updated_at = p_now
    from public.clubs club
    where club.id = sub.club_id
      and club.status = 'active'
      and not club.is_demo
      and sub.auto_suspended_at is null
      and private.club_suspension_due_at(
            sub.status, sub.trial_ends_at, sub.current_period_end) <= p_now
    returning sub.club_id
  )
  update public.clubs club
  set status = 'suspended'
  from overdue
  where club.id = overdue.club_id;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function private.suspend_unpaid_clubs(timestamptz) from public, anon, authenticated;
