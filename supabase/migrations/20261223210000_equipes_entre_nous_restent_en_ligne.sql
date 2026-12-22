-- Match entre nous : dès qu'un joueur se désistait, ou répondait « présent »
-- après la mise en ligne, les deux équipes disparaissaient pour tout le monde,
-- avec le message « Les compositions ne sont pas encore en ligne ». Une
-- composition mise en ligne le reste : le désisté laisse sa place vide, le
-- nouvel arrivant attend d'être placé. Une feuille en cours de préparation
-- (joueurs répartis sur papier, terrain incomplet) reste réservée aux admins.

create function private.internal_composition_is_online(p_match_id uuid)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select exists (
    select 1
    from public.match_internal_compositions composition
    where composition.match_id = p_match_id
      and composition.team1_formation is not null
      and composition.team2_formation is not null
  )
  and (
    -- Les deux équipes existent, et chacun y avait sa place à l'enregistrement.
    select count(distinct entry.team_no) = 2
      and bool_and(entry.team_no is not null and entry.zone <> 'available')
    from public.match_internal_composition_entries entry
    where entry.match_id = p_match_id
  );
$function$;

alter function private.internal_composition_is_online(uuid) owner to club_scope;
revoke execute on function private.internal_composition_is_online(uuid)
  from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_internal_composition(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_match_type text;
  v_team1_name text;
  v_team2_name text;
  v_team1_jersey text;
  v_team2_jersey text;
  v_team1_formation text;
  v_team2_formation text;
  v_entries jsonb;
  v_online boolean;
  v_can_see_assignments boolean;
begin
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;

  select match_type into v_match_type
  from public.matches
  where id = p_match_id;

  if v_match_type is null or v_match_type <> 'entre_nous' then
    raise exception 'Match entre nous introuvable' using errcode = 'PT404';
  end if;

  select
    comp.team1_name, comp.team2_name,
    comp.team1_jersey, comp.team2_jersey,
    comp.team1_formation, comp.team2_formation
  into
    v_team1_name, v_team2_name,
    v_team1_jersey, v_team2_jersey,
    v_team1_formation, v_team2_formation
  from public.match_internal_compositions comp
  where comp.match_id = p_match_id;

  v_online := coalesce(private.internal_composition_is_online(p_match_id), false);
  v_can_see_assignments := public.is_match_staff() or v_online;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'participant_id', participant.id,
      'season_player_id', participant.season_player_id,
      'guest_player_id', participant.guest_player_id,
      'display_name', coalesce(
        nullif(btrim(profile.surnom), ''),
        nullif(btrim(profile.first_name), ''),
        nullif(btrim(player.first_name), ''),
        nullif(btrim(guest.first_name), '')
      ),
      'last_initial', nullif(upper(left(coalesce(
        nullif(btrim(guest.last_name), ''),
        nullif(btrim(player.last_name), ''),
        nullif(btrim(profile.last_name), ''),
        ''
      ), 1)), ''),
      'last_name', coalesce(
        nullif(btrim(guest.last_name), ''),
        nullif(btrim(player.last_name), ''),
        nullif(btrim(profile.last_name), '')
      ),
      'photo_url', coalesce(profile.photo_url, player.photo_url, guest.photo_url),
      'is_goalkeeper', coalesce(player.is_goalkeeper, guest.is_goalkeeper, false),
      'is_guest', participant.guest_player_id is not null,
      'team_no', case when v_can_see_assignments then entry.team_no else null end,
      'zone', case
        when v_can_see_assignments then coalesce(entry.zone, 'available')
        else 'available'
      end,
      'x', case when v_can_see_assignments then entry.x else null end,
      'y', case when v_can_see_assignments then entry.y else null end,
      'slot_label', case
        when v_can_see_assignments then entry.slot_label else null
      end,
      'sort_order', coalesce(entry.sort_order, 999)
    )
    order by coalesce(entry.sort_order, 999),
      coalesce(
        nullif(btrim(profile.surnom), ''),
        nullif(btrim(profile.first_name), ''),
        nullif(btrim(player.first_name), ''),
        nullif(btrim(guest.first_name), '')
      )
  ), '[]'::jsonb)
  into v_entries
  from public.match_sport_participants participant
  left join public.season_players player
    on player.id = participant.season_player_id
  left join public.profiles profile
    on profile.id = player.profile_id
  left join public.guest_players guest
    on guest.id = participant.guest_player_id
  left join public.match_internal_composition_entries entry
    on entry.match_id = p_match_id
   and entry.participant_id = participant.id
  where participant.match_id = p_match_id
    and participant.convocation_status = 'convoked';

  return jsonb_build_object(
    'match_id', p_match_id,
    'online', v_online,
    'notification_sent', exists (
      select 1 from public.push_notification_log log
      where log.match_id = p_match_id
        and log.kind = 'composition_published'
    ),
    'team1_name', coalesce(v_team1_name, 'Équipe 1'),
    'team2_name', coalesce(v_team2_name, 'Équipe 2'),
    'team1_jersey', coalesce(v_team1_jersey, 'orange'),
    'team2_jersey', coalesce(v_team2_jersey, 'blue'),
    'team1_formation', case
      when v_can_see_assignments then v_team1_formation else null
    end,
    'team2_formation', case
      when v_can_see_assignments then v_team2_formation else null
    end,
    'entries', v_entries
  );
end;
$function$;
