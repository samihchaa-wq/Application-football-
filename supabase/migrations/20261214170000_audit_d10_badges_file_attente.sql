-- Audit D10 : le recalcul des badges ne doit plus bloquer l'enregistrement
-- d'un résultat dans un gros club.
--
-- Avant : chaque résultat de match recalculait les badges de TOUS les profils
-- (de tous les clubs), pendant l'enregistrement du score.
--
-- Maintenant :
--  * seuls les profils du club du match sont recalculés ;
--  * petit club (60 profils ou moins) : recalcul immédiat, comme avant ;
--  * gros club : le club est mis en file d'attente et une tâche planifiée
--    (chaque minute) fait le recalcul, une seule fois même si plusieurs
--    résultats arrivent d'affilée.

create table if not exists private.badge_recalc_pending (
  club_id uuid primary key references public.clubs(id) on delete cascade,
  requested_at timestamptz not null default now()
);

alter table private.badge_recalc_pending enable row level security;
revoke all on table private.badge_recalc_pending from public, anon, authenticated;

create or replace function private.recalculate_club_badges(p_club uuid)
returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  r record;
begin
  for r in select profile.id from public.profiles profile where profile.club_id = p_club loop
    perform public.recalculate_profile_badges(r.id);
  end loop;
end;
$$;

revoke all on function private.recalculate_club_badges(uuid) from public, anon, authenticated;

create or replace function public.trg_badges_on_match_result()
returns trigger
language plpgsql security definer
set search_path to 'public'
as $$
begin
  if new.status in ('termine', 'archive')
     and (tg_op = 'INSERT' or new.status is distinct from old.status
          or new.score_as_grinta is distinct from old.score_as_grinta
          or new.score_adverse is distinct from old.score_adverse) then
    if (select count(*) from public.profiles profile where profile.club_id = new.club_id) <= 60 then
      perform private.recalculate_club_badges(new.club_id);
    else
      insert into private.badge_recalc_pending (club_id)
      values (new.club_id)
      on conflict (club_id) do nothing;
    end if;
  end if;
  return null;
end;
$$;

create or replace function private.process_badge_recalc()
returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  v_club uuid := private.current_club_id();
begin
  if v_club is not null
     and exists (select 1 from private.badge_recalc_pending where club_id = v_club) then
    delete from private.badge_recalc_pending where club_id = v_club;
    perform private.recalculate_club_badges(v_club);
  end if;
end;
$$;

revoke all on function private.process_badge_recalc() from public, anon, authenticated;

select cron.schedule(
  'badge-recalc-pending',
  '* * * * *',
  $cron$select private.run_for_each_club('select private.process_badge_recalc()');$cron$
);
