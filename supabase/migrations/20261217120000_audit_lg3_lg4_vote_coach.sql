-- Audit de logique du 06/12/2026 : LG3 et LG4.
--
-- LG3 : la durée du vote de l'Homme du match se compte depuis la validation
--   du résultat (quand le vote s'ouvre), et non depuis le coup d'envoi. Avant,
--   un résultat validé tard ne créait aucun vote, sans message.
-- LG4 : à l'ouverture d'une saison, le coach de la saison précédente reste
--   coach (le statut n'était pas recopié, le Live n'avait alors aucun pilote).
begin;

create or replace function private.match_motm_closes_at(p_match_id uuid)
 returns timestamp with time zone
 language sql
 stable
 set search_path to ''
as $function$
  select private.match_motm_opens_at(p_match_id)
    + make_interval(hours => private.club_rule('motm_window_hours'));
$function$;

CREATE OR REPLACE FUNCTION private.seed_roster_for_season(p_season_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_club uuid;
  v_base integer;
begin
  select season.club_id into v_club from public.seasons season where season.id = p_season_id;
  if v_club is null then
    return;
  end if;
  perform set_config('app.club_id', v_club::text, true);

  select coalesce(max(sp.position), 0) into v_base
  from public.season_players sp
  where sp.season_id = p_season_id;

  insert into public.season_players(
    season_id, club_id, profile_id, player_id,
    first_name, last_name, is_goalkeeper, is_active, position, is_coach
  )
  select
    p_season_id, p.club_id, p.id, p.player_id,
    p.first_name, p.last_name, p.is_goalkeeper, true,
    v_base + row_number() over (order by p.created_at, p.id),
    -- LG4 : le coach de la saison précédente reste coach.
    coalesce((
      select previous.is_coach
      from public.season_players previous
      join public.seasons previous_season on previous_season.id = previous.season_id
      join public.seasons this_season on this_season.id = p_season_id
      where previous.profile_id = p.id
        and previous.season_id <> p_season_id
        and previous_season.club_id = v_club
        and previous_season.created_at < this_season.created_at
      order by previous_season.created_at desc
      limit 1
    ), false)
  from public.profiles p
  where p.club_id = v_club
    and p.status = 'active'
    and p.id <> '00000000-0000-0000-0000-000000000001'::uuid
  on conflict (season_id, profile_id) where profile_id is not null do nothing;
end;
$function$;

commit;
