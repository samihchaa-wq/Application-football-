-- Live, mode 3 « coach + personnes choisies » : une personne choisie (ni coach
-- ni administrateur) pouvait prendre la main, puis TOUTES ses actions étaient
-- refusées (« Action réservée au coach ou à l'administrateur »), et le coach
-- perdait le pilotage. Deux corrections :
--  1. les actions de pilotage du Live acceptent aussi les personnes autorisées
--     à piloter (même règle que « prendre la main ») ;
--  2. une personne choisie ne peut pas reprendre la main à un coach ou un
--     administrateur qui pilote en ce moment ; le coach et les administrateurs
--     autorisés gardent le droit de reprendre la main à tout moment.
-- Les validations de compte rendu / récap restent réservées au coach et aux
-- administrateurs.

-- 1. Qui peut agir sur le Live ------------------------------------------------
create or replace function private.is_match_live_actor(p_match_id uuid)
returns boolean
language sql stable security definer
set search_path to ''
as $$
  select private.is_match_coach_or_admin(p_match_id)
      or private.is_match_live_pilot_coach(p_match_id);
$$;
revoke all on function private.is_match_live_actor(uuid) from public, anon, authenticated;
-- Même propriétaire que les autres contrôles du Live : soumise aux règles de club.
alter function private.is_match_live_actor(uuid) owner to club_scope;

do $$
declare
  v_name text;
  v_def text;
  v_new text;
begin
  foreach v_name in array array[
    'add_match_live_players',
    'adjust_match_live_score',
    'adjust_match_live_score_idempotent',
    'confirm_start_match_live',
    'delete_match_live_event',
    'end_match_live',
    'get_match_live_add_player_options',
    'open_match_live_workspace',
    'restart_match_live_session',
    'save_match_live_lineup',
    'save_match_live_lineup_versioned',
    'set_match_live_clock_state',
    'set_match_live_event_scorer'
  ] loop
    for v_def in
      select pg_get_functiondef(p.oid)
      from pg_proc p
      where p.pronamespace = 'private'::regnamespace and p.proname = v_name
    loop
      v_new := replace(v_def,
        'private.is_match_coach_or_admin(p_match_id)',
        'private.is_match_live_actor(p_match_id)');
      if v_new = v_def then
        raise exception 'private.% : contrôle du coach introuvable', v_name;
      end if;
      execute v_new;
    end loop;
  end loop;
end;
$$;

-- 2. Reprendre la main -----------------------------------------------------------
do $$
declare
  v_def text := pg_get_functiondef('public.take_over_match_live_pilot(uuid)'::regprocedure);
  v_old text := E'  perform private.require_club_feature(''live_takeover'');\n';
  v_new text;
begin
  if position(v_old in v_def) = 0 then
    raise exception 'take_over_match_live_pilot : repère introuvable';
  end if;
  v_new := replace(v_def, v_old, v_old || $blk$
  -- Une personne choisie ne prend pas la main à un coach ou un administrateur
  -- qui pilote en ce moment. Si leur connexion est perdue (plus de signal
  -- depuis 60 s), elle peut la prendre. Le coach et les administrateurs
  -- autorisés reprennent la main à tout moment.
  if not private.is_match_coach_or_admin(p_match_id) and exists (
    select 1
    from public.match_live_sessions s
    where s.match_id = p_match_id
      and s.pilot_profile_id is not null
      and s.pilot_profile_id <> v_actor
      and s.pilot_heartbeat_at >= now() - interval '60 seconds'
      and (
        exists (select 1 from public.profiles pr
                where pr.id = s.pilot_profile_id and pr.role = 'admin')
        or exists (select 1 from public.season_players sp
                   join public.matches m on m.season_id = sp.season_id
                   where m.id = p_match_id
                     and sp.profile_id = s.pilot_profile_id
                     and sp.is_coach = true and sp.is_active = true)
      )
  ) then
    raise exception 'Le coach pilote déjà ce Live.' using errcode = '42501';
  end if;
$blk$);
  execute v_new;
end;
$$;
