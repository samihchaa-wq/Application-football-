-- Indisponibilité déclarée sans raison : elle ne comptait pas.
--
-- La raison est facultative depuis le 14/12, mais toutes les vérifications
-- lisaient « pas de raison » comme « pas d'indisponibilité ». Le joueur parti
-- restait convoqué, pouvait répondre présent et recevait les notifications ;
-- sa place n'était jamais rendue. Toutes passent par
-- `player_unavailability_reason_at`, qui distingue désormais les deux.

CREATE OR REPLACE FUNCTION private.player_unavailability_reason_at(p_profile_id uuid, p_kickoff_at timestamp with time zone)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- Texte vide : période déclarée sans raison. Null : aucune période.
  select coalesce(unavailability.reason, '')
  from public.player_unavailabilities unavailability
  where p_profile_id is not null
    and p_kickoff_at is not null
    and unavailability.profile_id = p_profile_id
    and (p_kickoff_at at time zone 'Europe/Paris')::date
        between unavailability.starts_on and unavailability.ends_on
  order by unavailability.starts_on
  limit 1;
$function$;

CREATE OR REPLACE FUNCTION private.sync_player_unavailability(p_profile_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_row record;
  v_changed integer := 0;
begin
  if p_profile_id is null then
    return 0;
  end if;

  -- Une indisponibilité peut toucher plusieurs matchs : tous sont verrouillés
  -- avant la première écriture, toujours dans le même ordre.
  perform private.lock_match_squads(variadic array(
    select match.id
    from public.match_sport_participants participant
    join public.season_players player
      on player.id = participant.season_player_id
    join public.matches match on match.id = participant.match_id
    where player.profile_id = p_profile_id
      and match.status = 'a_venir'
      and match.kickoff_at is not null
      and match.kickoff_at > now()
  ));

  for v_row in
    select
      participant.id as participant_id,
      participant.match_id,
      participant.availability_status,
      participant.availability_forced_by_unavailability as forced,
      participant.availability_comment_private,
      participant.convocation_status,
      participant.is_eligible,
      player.is_coach,
      workflow.convocation_state,
      private.player_unavailability_reason_at(p_profile_id, match.kickoff_at)
        as reason
    from public.match_sport_participants participant
    join public.season_players player
      on player.id = participant.season_player_id
    join public.matches match on match.id = participant.match_id
    join public.match_sport_workflows workflow
      on workflow.match_id = participant.match_id
    where player.profile_id = p_profile_id
      and match.status = 'a_venir'
      and match.kickoff_at is not null
      and match.kickoff_at > now()
    order by match.kickoff_at
  loop
    if v_row.reason is not null then
      -- Le joueur est couvert par une période. Une absence déjà posée, par
      -- lui ou par un administrateur, reste telle quelle.
      continue when v_row.availability_status = 'absent';

      update public.match_sport_participants participant
      set availability_status = 'absent',
          availability_comment_private = nullif(left(btrim(v_row.reason), 500), ''),
          availability_forced_by_unavailability = true,
          availability_updated_at = now(),
          availability_updated_by = p_profile_id,
          updated_at = now()
      where participant.id = v_row.participant_id;

      insert into public.match_sport_participant_events (
        participant_id, match_id, event_type, old_value, new_value,
        actor_profile_id, actor_kind
      ) values (
        v_row.participant_id, v_row.match_id, 'availability_changed',
        jsonb_build_object(
          'status', v_row.availability_status,
          'private_comment', v_row.availability_comment_private
        ),
        jsonb_build_object(
          'status', 'absent',
          'private_comment', nullif(left(btrim(v_row.reason), 500), ''),
          'source', 'player_unavailability'
        ),
        p_profile_id, 'player'
      );

      if v_row.is_eligible
         and not v_row.is_coach
         and v_row.convocation_state = 'published'
         and v_row.convocation_status = 'convoked' then
        perform private.handle_convoked_withdrawal(
          v_row.match_id, v_row.participant_id, p_profile_id, 'player'
        );
      else
        perform private.recompute_match_convocations_internal(
          v_row.match_id, false
        );
      end if;

      v_changed := v_changed + 1;

    elsif v_row.forced then
      -- La période ne couvre plus ce match : on rend la main au joueur.
      update public.match_sport_participants participant
      set availability_status = 'no_response',
          availability_comment_private = null,
          availability_forced_by_unavailability = false,
          availability_updated_at = now(),
          availability_updated_by = p_profile_id,
          updated_at = now()
      where participant.id = v_row.participant_id;

      insert into public.match_sport_participant_events (
        participant_id, match_id, event_type, old_value, new_value,
        actor_profile_id, actor_kind
      ) values (
        v_row.participant_id, v_row.match_id, 'availability_changed',
        jsonb_build_object(
          'status', v_row.availability_status,
          'private_comment', v_row.availability_comment_private
        ),
        jsonb_build_object(
          'status', 'no_response',
          'private_comment', null,
          'source', 'player_unavailability_cancelled'
        ),
        p_profile_id, 'player'
      );

      perform private.recompute_match_convocations_internal(
        v_row.match_id, false
      );

      v_changed := v_changed + 1;
    end if;
  end loop;

  return v_changed;
end;
$function$;

CREATE OR REPLACE FUNCTION private.apply_unavailability_on_new_participant()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_reason text;
begin
  if new.season_player_id is null then
    return new;
  end if;

  select private.player_unavailability_reason_at(player.profile_id, match.kickoff_at)
  into v_reason
  from public.season_players player
  join public.matches match on match.id = new.match_id
  where player.id = new.season_player_id
    and match.status = 'a_venir'
    and match.kickoff_at > now();

  if v_reason is null then
    return new;
  end if;

  -- La convocation n'existe pas encore à cet instant : poser la réponse
  -- suffit, le calcul de l'effectif la lira quand il passera.
  update public.match_sport_participants participant
  set availability_status = 'absent',
      availability_comment_private = nullif(left(btrim(v_reason), 500), ''),
      availability_forced_by_unavailability = true,
      availability_updated_at = now(),
      updated_at = now()
  where participant.id = new.id
    and participant.availability_status = 'no_response';

  return new;
end;
$function$;

-- Périodes déjà déclarées sans raison : les matchs à venir sont rattrapés.
do $$
declare
  v_row record;
begin
  for v_row in
    select distinct unavailability.club_id, unavailability.profile_id
    from public.player_unavailabilities unavailability
    where unavailability.reason is null
      and unavailability.ends_on >= (now() at time zone 'Europe/Paris')::date
  loop
    perform set_config('app.club_id', v_row.club_id::text, true);
    perform private.sync_player_unavailability(v_row.profile_id);
  end loop;
  perform set_config('app.club_id', '', true);
end;
$$;
