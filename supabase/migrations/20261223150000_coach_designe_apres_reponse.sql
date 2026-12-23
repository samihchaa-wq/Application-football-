-- Coach désigné après sa réponse.
--
-- Avant : cocher « Coach » sur un joueur déjà « présent » le retirait des
-- joueurs du match sans rien recalculer. Il disparaissait de l'effectif (ni
-- convoqué, ni en attente), sa place n'était pas rendue au suivant de la liste
-- d'attente, et la composition publiée le laissait sur le terrain. Dans
-- l'autre sens, un coach redevenu joueur s'ajoutait par-dessus la limite.
-- Maintenant : il passe aussitôt « coach » dans l'effectif de chaque match à
-- venir, sa place est rendue, et il quitte la feuille de match.

create or replace function private.apply_coach_flag_to_participants()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_matches uuid[];
  v_match uuid;
begin
  if new.is_coach is not distinct from old.is_coach then
    return new;
  end if;

  select coalesce(array_agg(match.id order by match.kickoff_at, match.id), '{}')
  into v_matches
  from public.match_sport_participants participant
  join public.matches match on match.id = participant.match_id
  where participant.season_player_id = new.id
    and match.status = 'a_venir';

  -- Même ordre de verrous qu'une réponse de présence.
  perform private.lock_match_squads(variadic v_matches);

  if new.is_coach then
    delete from public.sport_waitlist_entries entry
    where entry.season_player_id = new.id;
  end if;

  -- Écrit ici aussi, et pas seulement par le recalcul : un coach désigné dans
  -- le dernier quart d'heure, effectif déjà figé, doit apparaître et voter.
  update public.match_sport_participants participant
  set is_eligible = not new.is_coach,
      convocation_status = case
        when not new.is_coach then participant.convocation_status
        when participant.availability_status = 'available'
          then 'convoked'::public.sport_convocation_status
        else 'not_applicable'::public.sport_convocation_status
      end,
      convocation_manual_override =
        participant.convocation_manual_override and not new.is_coach,
      updated_at = now()
  where participant.season_player_id = new.id
    and participant.match_id = any (v_matches);

  if private.is_feature_enabled('sports_management') then
    foreach v_match in array v_matches loop
      if exists (
        select 1 from public.match_sport_workflows workflow
        where workflow.match_id = v_match
      ) then
        perform private.recompute_match_convocations_internal(v_match, false);
      end if;
    end loop;
  end if;

  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION private.notify_waitlist_promotion()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_profile_id uuid;
  v_promoted boolean :=
    old.convocation_status = 'not_convoked'
    and new.convocation_status = 'convoked';
  v_demoted boolean :=
    old.convocation_status = 'convoked'
    and new.convocation_status = 'not_convoked';
  v_entered_waitlist boolean :=
    old.convocation_status = 'not_applicable'
    and new.convocation_status = 'not_convoked'
    and new.availability_status::text = 'available';
begin
  if not (v_promoted or v_demoted or v_entered_waitlist) then
    return new;
  end if;

  if not exists (
    select 1 from public.match_sport_workflows workflow
    where workflow.match_id = new.match_id
      and workflow.convocation_state = 'published'
  ) then
    return new;
  end if;

  select player.profile_id
  into v_profile_id
  from public.season_players player
  join public.profiles profile on profile.id = player.profile_id
  where player.id = new.season_player_id
    and profile.status = 'active';

  if v_profile_id is null then
    return new;
  end if;

  -- Le coach n'attend pas de place : rien à lui confirmer.
  if v_promoted and private.participant_is_coach(new.season_player_id) then
    return new;
  end if;

  if v_promoted then
    perform private.dispatch_convocation_push(new.match_id, v_profile_id);
  else
    perform private.dispatch_waitlist_demotion_push(new.match_id, v_profile_id);
  end if;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION private.get_published_match_composition(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_result jsonb;
  v_kickoff_at timestamptz;
  v_before_kickoff boolean;
  v_entries jsonb := '[]'::jsonb;
  v_entry jsonb;
  v_participant record;
  v_snapshot_convocation text;
  v_field_count integer := 0;
  v_bench_count integer := 0;
  v_available_count integer := 0;
  v_not_selected_count integer := 0;
  v_latest_motm_version integer;
begin
  perform private.require_sports_management_enabled();
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;

  select publication.snapshot, match.kickoff_at
  into v_result, v_kickoff_at
  from public.match_composition_publications publication
  join public.matches match on match.id = publication.match_id
  where publication.match_id = p_match_id
  order by publication.version desc
  limit 1;

  if v_result is null then
    return null;
  end if;

  v_before_kickoff := now() < v_kickoff_at;

  select max(finalization_version) into v_latest_motm_version
  from public.match_sport_motm_results
  where match_id = p_match_id;

  for v_entry in
    select value
    from jsonb_array_elements(coalesce(v_result -> 'entries', '[]'::jsonb))
    order by coalesce((value ->> 'sort_order')::integer, 0)
  loop
    select
      participant.availability_status::text as availability_status,
      participant.convocation_status::text as convocation_status,
      participant.final_presence_status::text as final_presence_status,
      participant.season_player_id,
      participant.guest_player_id,
      coalesce(player.is_coach, false) as is_coach,
      coalesce(participant.final_goals, 0) as goals,
      coalesce(profile.photo_url, player.photo_url, guest.photo_url) as photo_url,
      coalesce(
        nullif(btrim(profile.surnom), ''), nullif(btrim(profile.first_name), ''),
        nullif(btrim(player.first_name), ''),
        nullif(btrim(guest.first_name), '')
      ) as display_name,
      nullif(upper(left(coalesce(
        nullif(btrim(guest.last_name), ''),
        nullif(btrim(player.last_name), ''),
        nullif(btrim(profile.last_name), ''),
        ''
      ), 1)), '') as last_initial,
      coalesce(
        nullif(btrim(guest.last_name), ''),
        nullif(btrim(player.last_name), ''),
        nullif(btrim(profile.last_name), '')
      ) as last_name,
      exists (
        select 1 from public.match_sport_motm_results result
        where result.match_id = p_match_id
          and result.participant_id = participant.id
          and result.is_winner
          and result.finalization_version = v_latest_motm_version
      ) as is_motm
    into v_participant
    from public.match_sport_participants participant
    left join public.season_players player on player.id = participant.season_player_id
    left join public.profiles profile on profile.id = player.profile_id
    left join public.guest_players guest on guest.id = participant.guest_player_id
    where participant.match_id = p_match_id
      and participant.id = (v_entry ->> 'participant_id')::uuid;

    if found then
      -- Convocation telle qu'elle était au moment de la publication : elle
      -- distingue un joueur volontairement laissé hors feuille d'un joueur
      -- convoqué après coup.
      v_snapshot_convocation := coalesce(
        v_entry ->> 'convocation_status', 'convoked'
      );
      v_entry := v_entry || jsonb_build_object(
        'availability_status', v_participant.availability_status,
        'convocation_status', v_participant.convocation_status,
        'photo_url', v_participant.photo_url,
        'goals', v_participant.goals,
        'is_motm', v_participant.is_motm,
        'display_name', coalesce(v_participant.display_name, v_entry ->> 'display_name'),
        'last_initial', coalesce(v_participant.last_initial, v_entry ->> 'last_initial'),
        'last_name', coalesce(v_participant.last_name, v_entry ->> 'last_name')
      );
      if v_before_kickoff then
        -- La composition publiée montre ce que l'admin a décidé : un convoqué
        -- reste affiché à son poste même si sa disponibilité dit le contraire.
        -- Un joueur désigné coach depuis la publication quitte la feuille.
        if (v_participant.convocation_status <> 'convoked' or v_participant.is_coach)
           and (v_entry ->> 'zone') in ('field', 'bench', 'available') then
          -- Le joueur qui quitte l'effectif libère sa place : elle reste vide,
          -- personne n'est déplacé pour la combler.
          v_entry := v_entry || jsonb_build_object(
            'zone', 'not_selected', 'x', null, 'y', null,
            'selection_status', 'not_selected'
          );
        elsif v_participant.convocation_status = 'convoked'
              and not v_participant.is_coach
              and v_snapshot_convocation <> 'convoked'
              and (v_entry ->> 'zone') in ('not_selected', 'available') then
          -- Le joueur entré dans l'effectif après la feuille apparaît sur le
          -- banc. Un convoqué que l'admin avait déjà écarté de la feuille, lui,
          -- y reste : sa convocation n'a pas changé depuis la publication.
          v_entry := v_entry || jsonb_build_object(
            'zone', 'bench', 'x', null, 'y', null,
            'selection_status', 'substitute'
          );
        end if;
      elsif v_participant.final_presence_status = 'present'
            and (v_entry ->> 'zone') in ('available', 'not_selected') then
        v_entry := v_entry || jsonb_build_object(
          'zone', 'bench', 'selection_status', 'substitute'
        );
      end if;
    end if;

    case v_entry ->> 'zone'
      when 'field' then v_field_count := v_field_count + 1;
      when 'bench' then v_bench_count := v_bench_count + 1;
      when 'available' then v_available_count := v_available_count + 1;
      else v_not_selected_count := v_not_selected_count + 1;
    end case;

    v_entries := v_entries || jsonb_build_array(v_entry);
  end loop;

  for v_participant in
    select
      participant.id,
      participant.season_player_id,
      participant.guest_player_id,
      participant.availability_status::text as availability_status,
      coalesce(participant.final_goals, 0) as goals,
      coalesce(profile.photo_url, player.photo_url, guest.photo_url) as photo_url,
      coalesce(
        nullif(btrim(profile.surnom), ''), nullif(btrim(profile.first_name), ''),
        nullif(btrim(player.first_name), ''),
        nullif(btrim(guest.first_name), '')
      ) as display_name,
      nullif(upper(left(coalesce(
        nullif(btrim(guest.last_name), ''),
        nullif(btrim(player.last_name), ''),
        nullif(btrim(profile.last_name), ''),
        ''
      ), 1)), '') as last_initial,
      coalesce(
        nullif(btrim(guest.last_name), ''),
        nullif(btrim(player.last_name), ''),
        nullif(btrim(profile.last_name), '')
      ) as last_name,
      coalesce(player.is_goalkeeper, guest.is_goalkeeper, false) as is_goalkeeper,
      exists (
        select 1 from public.match_sport_motm_results result
        where result.match_id = p_match_id
          and result.participant_id = participant.id
          and result.is_winner
          and result.finalization_version = v_latest_motm_version
      ) as is_motm
    from public.match_sport_participants participant
    left join public.season_players player on player.id = participant.season_player_id
    left join public.profiles profile on profile.id = player.profile_id
    left join public.guest_players guest on guest.id = participant.guest_player_id
    where participant.match_id = p_match_id
      and case
        when v_before_kickoff then
          participant.is_eligible
          and participant.convocation_status = 'convoked'
        else participant.final_presence_status = 'present'
      end
      and not exists (
        select 1 from jsonb_array_elements(v_entries)
        where (value ->> 'participant_id')::uuid = participant.id
      )
    order by participant.id
  loop
    v_entry := jsonb_build_object(
      'participant_id', v_participant.id,
      'season_player_id', v_participant.season_player_id,
      'guest_player_id', v_participant.guest_player_id,
      'display_name', v_participant.display_name,
      'last_initial', v_participant.last_initial,
      'last_name', v_participant.last_name,
      'photo_url', v_participant.photo_url,
      'goals', v_participant.goals,
      'is_motm', v_participant.is_motm,
      'is_goalkeeper', v_participant.is_goalkeeper,
      'is_guest', v_participant.guest_player_id is not null,
      'zone', 'bench',
      'selection_status', 'substitute',
      'availability_status', case
        when v_before_kickoff then v_participant.availability_status
        else 'available'
      end,
      'convocation_status', 'convoked',
      'x', null, 'y', null,
      'sort_order', 999
    );
    v_bench_count := v_bench_count + 1;
    v_entries := v_entries || jsonb_build_array(v_entry);
  end loop;

  return v_result || jsonb_build_object(
    'entries', v_entries,
    'field_count', v_field_count,
    'bench_count', v_bench_count,
    'available_count', v_available_count,
    'not_selected_count', v_not_selected_count
  );
end;
$function$;
