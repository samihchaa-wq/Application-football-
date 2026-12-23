-- Plusieurs joueurs qui répondent « Présent » au même moment se bloquaient.
--
-- Chaque réponse verrouillait d'abord sa propre ligne, puis le suivi du match,
-- puis recalculait les lignes de toute l'équipe : deux réponses simultanées
-- s'attendaient l'une l'autre. La base en annulait une au bout d'une seconde,
-- l'API la rejouait, et avec 15 réponses en même temps (juste après une
-- notification) la plupart finissaient en erreur.
--
-- Toutes les écritures de présence prennent désormais les verrous dans le même
-- ordre : match, saison, suivi du match, puis joueurs. Elles passent donc
-- l'une après l'autre (environ 40 ms chacune). Aucune règle ne change.

CREATE OR REPLACE FUNCTION private.lock_match_squads(VARIADIC p_match_ids uuid[])
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform 1 from public.matches match
  where match.id = any (p_match_ids)
  order by match.id
  for no key update;

  perform 1 from public.seasons season
  where season.id in (
    select match.season_id from public.matches match
    where match.id = any (p_match_ids)
  )
  order by season.id
  for update;

  perform 1 from public.match_sport_workflows workflow
  where workflow.match_id = any (p_match_ids)
  order by workflow.match_id
  for update;
end;
$function$;

revoke all on function private.lock_match_squads(uuid[])
  from public, anon, authenticated, service_role;
-- Même propriétaire que les fonctions qui l'appellent : soumise aux règles de
-- club, elle ne peut pas verrouiller le match d'un autre club.
alter function private.lock_match_squads(uuid[]) owner to club_scope;

CREATE OR REPLACE FUNCTION private.set_my_match_availability(p_match_id uuid, p_status text, p_private_comment text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select private.uid());
  v_participant_id uuid;
  v_is_eligible boolean;
  v_old_status public.sport_availability_status;
  v_old_comment text;
  v_new_status public.sport_availability_status;
  v_new_comment text := nullif(btrim(p_private_comment), '');
  v_workflow_state public.sport_availability_state;
  v_opens_at timestamptz;
  v_kickoff_at timestamptz;
  v_composition_state public.sport_composition_state;
  v_convocation_state public.sport_convocation_state;
  v_changed boolean;
  v_promoted_player_id uuid;
  v_is_coach boolean;
begin
  perform private.require_sports_management_enabled();
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  if p_status is null or p_status not in ('available', 'absent') then
    raise exception 'Availability status must be available or absent' using errcode = '22023';
  end if;

  v_new_status := p_status::public.sport_availability_status;
  if v_new_status = 'available' then v_new_comment := null; end if;
  if v_new_comment is not null and char_length(v_new_comment) > 500 then
    raise exception 'Availability comment cannot exceed 500 characters' using errcode = '22023';
  end if;

  perform private.lock_match_squads(p_match_id);

  select participant.id, participant.is_eligible, player.is_coach,
    participant.availability_status,
    participant.availability_comment_private, workflow.availability_state,
    workflow.availability_opens_at, workflow.composition_state,
    workflow.convocation_state, match.kickoff_at
  into v_participant_id, v_is_eligible, v_is_coach, v_old_status, v_old_comment,
    v_workflow_state,
    v_opens_at, v_composition_state, v_convocation_state, v_kickoff_at
  from public.match_sport_participants participant
  join public.season_players player on player.id = participant.season_player_id
  join public.match_sport_workflows workflow on workflow.match_id = participant.match_id
  join public.matches match on match.id = participant.match_id
  where participant.match_id = p_match_id
    and (participant.is_eligible or player.is_coach)
    and player.profile_id = v_actor
  for update of participant, workflow;

  if not found then
    raise exception 'Eligible match participant not found' using errcode = 'P0002';
  end if;
  if now() < v_opens_at then
    raise exception 'Availability window is not open yet' using errcode = '22023';
  end if;
  if now() >= v_kickoff_at then
    raise exception 'Availability window is closed' using errcode = '22023';
  end if;
  -- Seul « Présent » est bloqué : se déclarer absent reste toujours possible.
  if v_new_status = 'available'
     and private.is_player_unavailable_at(v_actor, v_kickoff_at) then
    raise exception 'Ce match tombe dans une indisponibilité que tu as déclarée.'
      using errcode = '22023';
  end if;

  if v_workflow_state = 'pending' then
    update public.match_sport_workflows workflow
    set availability_state = 'open',
        availability_opened_at = coalesce(workflow.availability_opened_at, now()),
        updated_by = v_actor,
        updated_at = now()
    where workflow.match_id = p_match_id;
  elsif v_workflow_state <> 'open' then
    raise exception 'Availability window is closed' using errcode = '22023';
  end if;

  v_changed := v_old_status is distinct from v_new_status
    or v_old_comment is distinct from v_new_comment;

  if v_changed then
    update public.match_sport_participants participant
    set availability_status = v_new_status,
        availability_comment_private = v_new_comment,
        availability_forced_by_unavailability = false,
        availability_updated_at = now(),
        availability_updated_by = v_actor,
        updated_at = now()
    where participant.id = v_participant_id;

    insert into public.match_sport_participant_events (
      participant_id, match_id, event_type, old_value, new_value,
      actor_profile_id, actor_kind
    ) values (
      v_participant_id, p_match_id, 'availability_changed',
      jsonb_build_object('status', v_old_status, 'private_comment', v_old_comment),
      jsonb_build_object('status', v_new_status, 'private_comment', v_new_comment),
      v_actor, 'player'
    );

    -- Le coach répond comme tout le monde, mais il n'occupe aucune place de
    -- la rotation : sa réponse le pose dans l'effectif ou l'en retire sans
    -- jamais faire monter ni redescendre un joueur de la liste d'attente.
    if v_is_coach then
      perform private.recompute_match_convocations_internal(p_match_id, false);
    elsif v_is_eligible then
      if v_convocation_state = 'published'
         and v_old_status = 'available'
         and v_new_status = 'absent' then
        v_promoted_player_id := private.handle_convoked_withdrawal(
          p_match_id, v_participant_id, v_actor, 'player'
        );
      elsif v_convocation_state = 'published'
         and v_old_status = 'absent'
         and v_new_status = 'available' then
        v_promoted_player_id := private.restore_returning_convoked_player(
          p_match_id, v_participant_id, v_actor, 'player'
        );
      else
        perform private.recompute_match_convocations_internal(p_match_id, false);
      end if;
    end if;
  end if;

  return jsonb_build_object(
    'match_id', p_match_id,
    'participant_id', v_participant_id,
    'availability_status', v_new_status,
    'private_comment', v_new_comment,
    'changed', v_changed,
    'promoted_season_player_id', v_promoted_player_id,
    'composition_already_published',
      v_composition_state in ('published', 'updated', 'closed')
  );
end;
$function$;

CREATE OR REPLACE FUNCTION private.override_match_availability(p_match_id uuid, p_season_player_id uuid, p_status text, p_private_comment text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select private.uid());
  v_participant_id uuid;
  v_old_status public.sport_availability_status;
  v_old_comment text;
  v_new_status public.sport_availability_status;
  v_new_comment text := nullif(btrim(p_private_comment), '');
  v_reason text := nullif(btrim(p_reason), '');
  v_workflow_state public.sport_availability_state;
  v_opens_at timestamptz;
  v_kickoff_at timestamptz;
  v_convocation_state public.sport_convocation_state;
  v_changed boolean;
  v_promoted_player_id uuid;
  v_target_profile_id uuid;
begin
  perform private.require_sports_management_enabled();
  if not private.is_admin() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;
  if p_status is null or p_status not in ('no_response', 'available', 'absent') then
    raise exception 'Invalid availability override status' using errcode = '22023';
  end if;
  if v_reason is null then
    raise exception 'Override reason is required' using errcode = '22023';
  end if;
  if char_length(v_reason) > 500 then
    raise exception 'Override reason cannot exceed 500 characters' using errcode = '22023';
  end if;

  v_new_status := p_status::public.sport_availability_status;
  if v_new_status <> 'absent' then v_new_comment := null; end if;
  if v_new_comment is not null and char_length(v_new_comment) > 500 then
    raise exception 'Availability comment cannot exceed 500 characters' using errcode = '22023';
  end if;

  perform private.lock_match_squads(p_match_id);

  select participant.id, participant.availability_status,
    participant.availability_comment_private, workflow.availability_state,
    workflow.availability_opens_at, workflow.convocation_state, match.kickoff_at,
    player.profile_id
  into v_participant_id, v_old_status, v_old_comment, v_workflow_state,
    v_opens_at, v_convocation_state, v_kickoff_at, v_target_profile_id
  from public.match_sport_participants participant
  join public.match_sport_workflows workflow on workflow.match_id = participant.match_id
  join public.matches match on match.id = participant.match_id
  left join public.season_players player on player.id = participant.season_player_id
  where participant.match_id = p_match_id
    and participant.season_player_id = p_season_player_id
    and (
      participant.is_eligible
      or private.participant_is_coach(participant.season_player_id)
    )
  for update of participant, workflow;

  if not found then
    raise exception 'Eligible match participant not found' using errcode = 'PT404';
  end if;
  if now() < v_opens_at then
    raise exception 'Availability window is not open yet' using errcode = '22023';
  end if;
  if now() >= v_kickoff_at then
    raise exception 'Availability window is closed' using errcode = '22023';
  end if;
  -- L'indisponibilité appartient au joueur. La corriger à sa place ferait
  -- diverger l'effectif de ce qu'il a déclaré, et la prochaine relecture de
  -- sa période effacerait la correction sans prévenir.
  if private.is_player_unavailable_at(v_target_profile_id, v_kickoff_at) then
    raise exception 'Ce joueur a déclaré une indisponibilité sur cette période.'
      using errcode = '22023';
  end if;

  if v_workflow_state = 'pending' then
    update public.match_sport_workflows workflow
    set availability_state = 'open',
        availability_opened_at = coalesce(workflow.availability_opened_at, now()),
        updated_by = v_actor,
        updated_at = now()
    where workflow.match_id = p_match_id;
  elsif v_workflow_state <> 'open' then
    raise exception 'Availability window is closed' using errcode = '22023';
  end if;

  v_changed := v_old_status is distinct from v_new_status
    or v_old_comment is distinct from v_new_comment;

  if v_changed then
    update public.match_sport_participants participant
    set availability_status = v_new_status,
        availability_comment_private = v_new_comment,
        availability_forced_by_unavailability = false,
        availability_updated_at = now(),
        availability_updated_by = v_actor,
        updated_at = now()
    where participant.id = v_participant_id;

    insert into public.match_sport_participant_events (
      participant_id, match_id, event_type, old_value, new_value,
      actor_profile_id, actor_kind
    ) values (
      v_participant_id, p_match_id, 'availability_changed',
      jsonb_build_object('status', v_old_status, 'private_comment', v_old_comment),
      jsonb_build_object('status', v_new_status, 'private_comment', v_new_comment),
      v_actor, 'staff'
    );

    -- Le coach n'occupe aucune place de la rotation : le faire entrer ou
    -- sortir de l'effectif ne promeut ni ne redescend personne.
    if private.participant_is_coach(p_season_player_id) then
      perform private.recompute_match_convocations_internal(p_match_id, false);
    elsif v_convocation_state = 'published'
       and v_old_status = 'available'
       and v_new_status = 'absent' then
      v_promoted_player_id := private.handle_convoked_withdrawal(
        p_match_id, v_participant_id, v_actor, 'staff'
      );
    elsif v_convocation_state = 'published'
       and v_old_status = 'absent'
       and v_new_status = 'available' then
      v_promoted_player_id := private.restore_returning_convoked_player(
        p_match_id, v_participant_id, v_actor, 'staff'
      );
    else
      perform private.recompute_match_convocations_internal(p_match_id, false);
    end if;

    insert into private.sport_admin_audit_log (
      match_id, action, actor_profile_id, reason, metadata
    ) values (
      p_match_id, 'override_availability', v_actor, v_reason,
      jsonb_build_object(
        'participant_id', v_participant_id,
        'season_player_id', p_season_player_id,
        'old_status', v_old_status,
        'new_status', v_new_status,
        'promoted_season_player_id', v_promoted_player_id
      )
    );
  end if;

  return jsonb_build_object(
    'match_id', p_match_id,
    'participant_id', v_participant_id,
    'availability_status', v_new_status,
    'private_comment', v_new_comment,
    'changed', v_changed,
    'promoted_season_player_id', v_promoted_player_id
  );
end;
$function$;

CREATE OR REPLACE FUNCTION private.set_match_convocation(p_match_id uuid, p_season_player_id uuid, p_status text, p_turn_should_consume boolean, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select private.uid());
  v_participant_id uuid;
  v_old_status public.sport_convocation_status;
  v_old_consume boolean;
  v_new_status public.sport_convocation_status;
  v_reason text := nullif(btrim(p_reason), '');
begin
  perform private.require_sports_management_enabled();
  if not private.is_admin() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;
  if p_status not in ('convoked', 'not_convoked') then
    raise exception 'Invalid convocation status' using errcode = '22023';
  end if;
  if v_reason is not null and char_length(v_reason) > 500 then
    raise exception 'Reason cannot exceed 500 characters' using errcode = '22023';
  end if;
  v_new_status := p_status::public.sport_convocation_status;

  perform private.lock_match_squads(p_match_id);

  select participant.id, participant.convocation_status,
    participant.waitlist_turn_should_consume
  into v_participant_id, v_old_status, v_old_consume
  from public.match_sport_participants participant
  where participant.match_id = p_match_id
    and participant.season_player_id = p_season_player_id
    and participant.is_eligible
    and participant.availability_status = 'available'
  for update;

  if not found then
    raise exception 'Available participant not found' using errcode = 'PT404';
  end if;

  update public.match_sport_participants
  set convocation_status = v_new_status,
      convocation_manual_override = true,
      waitlist_recommended_not_convoked = false,
      waitlist_turn_should_consume = p_turn_should_consume,
      waitlist_turn_state = case
        when p_turn_should_consume then
          case
            when waitlist_turn_state = 'consumed'
              then 'consumed'::public.sport_waitlist_turn_state
            else 'pending'::public.sport_waitlist_turn_state
          end
        else 'waived'::public.sport_waitlist_turn_state
      end,
      waitlist_turn_updated_at = now(),
      updated_at = now()
  where id = v_participant_id;

  update public.match_sport_workflows
  set convocation_version = convocation_version + 1,
      updated_by = v_actor,
      updated_at = now()
  where match_id = p_match_id;

  insert into public.match_sport_participant_events (
    participant_id, match_id, event_type, old_value, new_value,
    actor_profile_id, actor_kind
  ) values (
    v_participant_id, p_match_id, 'convocation_overridden',
    jsonb_build_object(
      'status', v_old_status,
      'turn_should_consume', v_old_consume
    ),
    jsonb_build_object(
      'status', v_new_status,
      'turn_should_consume', p_turn_should_consume
    ),
    v_actor, 'staff'
  );

  insert into private.sport_admin_audit_log (
    match_id, action, actor_profile_id, reason, metadata
  ) values (
    p_match_id, 'override_convocation', v_actor, v_reason,
    jsonb_build_object(
      'season_player_id', p_season_player_id,
      'old_status', v_old_status,
      'new_status', v_new_status,
      'old_turn_should_consume', v_old_consume,
      'new_turn_should_consume', p_turn_should_consume
    )
  );

  perform private.recompute_match_convocations_internal(p_match_id, false);
  return private.get_match_convocations(p_match_id);
end;
$function$;

CREATE OR REPLACE FUNCTION private.configure_match_sport_workflow_v2(p_match_id uuid, p_squad_size_limit integer, p_schedule_mode text DEFAULT NULL::text, p_requested_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select private.uid());
  v_season_id uuid;
  v_kickoff_at timestamptz;
  v_cutoff timestamptz;
  v_synced jsonb;
begin
  perform private.require_sports_management_enabled();
  if not private.is_admin() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;
  if p_squad_size_limit is null or p_squad_size_limit < 1 or p_squad_size_limit > 30 then
    raise exception 'Squad size limit must be between 1 and 30' using errcode = '22023';
  end if;

  perform private.lock_match_squads(p_match_id);

  v_synced := private.sync_match_sport_workflow_v2(
    p_match_id, p_schedule_mode, p_requested_at
  );

  select match.season_id, match.kickoff_at
  into v_season_id, v_kickoff_at
  from public.matches match
  where match.id = p_match_id
  for update;

  v_cutoff := (
    (((v_kickoff_at at time zone 'Europe/Paris')::date - 1) + time '12:00')
    at time zone 'Europe/Paris'
  );

  update public.match_sport_workflows
  set squad_size_limit = p_squad_size_limit,
      late_withdrawal_cutoff_at = v_cutoff,
      updated_by = v_actor,
      updated_at = now()
  where match_id = p_match_id;

  perform private.ensure_sport_waitlist(v_season_id, v_actor);
  perform private.recompute_match_convocations_internal(p_match_id, false);

  return v_synced || jsonb_build_object('squad_size_limit', p_squad_size_limit);
end;
$function$;

CREATE OR REPLACE FUNCTION private.finalize_match_waitlist_turns_internal(p_match_id uuid, p_force boolean DEFAULT false)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_match record;
  v_activation timestamptz;
  v_old_club_setting text := coalesce(current_setting('app.club_id', true), '');
  v_processed_id uuid;
  v_credited integer := 0;
begin
  -- Le verrou match/workflow protege le roster contre une publication admin
  -- concurrente et serialise les credits de deux executions simultanees.
  perform private.lock_match_squads(p_match_id);

  select m.id, m.season_id, m.club_id, m.kickoff_at, m.status
    into v_match
  from public.matches m
  join public.match_sport_workflows w on w.match_id = m.id
  where m.id = p_match_id
  for update of m, w;

  if not found then return 0; end if;

  select a.activated_at into v_activation
  from private.waitlist_auto_activation a where a.singleton;

  if v_match.kickoff_at is null
     or v_activation is null
     or v_match.kickoff_at < v_activation
     or v_match.kickoff_at > now()
     or v_match.status in ('annule', 'reporte') then
    return 0;
  end if;

  -- Un appel depuis un profil d'un autre club n'est jamais autorise.
  if private.uid() is not null
     and private.current_club_id() is distinct from v_match.club_id then
    raise exception 'Match belongs to another club' using errcode = '42501';
  end if;

  -- Le cron ne possede aucun utilisateur et doit utiliser le bon club pour
  -- lire les regles et recalculer les convocations des autres matchs.
  perform set_config('app.club_id', v_match.club_id::text, true);

  -- Echec explicite plutot que de perdre un credit si une entree manque.
  if exists (
    select 1
    from public.match_sport_participants p
    join public.season_players sp
      on sp.id = p.season_player_id
     and sp.season_id = v_match.season_id
     and sp.club_id = v_match.club_id
    left join public.sport_waitlist_entries e
      on e.season_player_id = p.season_player_id
     and e.season_id = v_match.season_id
     and e.club_id = v_match.club_id
    where p.match_id = v_match.id
      and p.club_id = v_match.club_id
      and p.season_player_id is not null
      and p.is_eligible
      and p.availability_status = 'available'
      and p.convocation_status = 'not_convoked'
      and not sp.is_coach
      and e.season_player_id is null
  ) then
    raise exception 'Missing waitlist entry for match %', v_match.id
      using errcode = 'PT404';
  end if;

  insert into private.waitlist_auto_processed_matches(
    match_id, season_id, club_id, kickoff_at
  ) values (
    v_match.id, v_match.season_id, v_match.club_id, v_match.kickoff_at
  )
  on conflict (match_id) do nothing
  returning match_id into v_processed_id;

  if v_processed_id is null then
    perform set_config('app.club_id', v_old_club_setting, true);
    return 0;
  end if;

  -- Uniquement les presents toujours en attente au coup d'envoi, y compris
  -- ceux places manuellement par l'admin dans le mode "Par choix".
  -- Ni coach, ni absent, ni invite sans joueur de saison.
  with credited as (
    update public.sport_waitlist_entries e
       set manual_waitlist_count = e.manual_waitlist_count + 1,
           updated_at = now()
      from public.match_sport_participants p
      join public.season_players sp
        on sp.id = p.season_player_id
       and sp.season_id = v_match.season_id
       and sp.club_id = v_match.club_id
     where p.match_id = v_match.id
       and p.club_id = v_match.club_id
       and p.is_eligible
       and p.availability_status = 'available'
       and p.convocation_status = 'not_convoked'
       and not sp.is_coach
       and e.season_player_id = p.season_player_id
       and e.season_id = v_match.season_id
       and e.club_id = v_match.club_id
    returning e.season_player_id
  )
  insert into private.sport_waitlist_passage_ledger (
    match_id, season_player_id, first_eligible_at, credited_at, club_id
  )
  select v_match.id, c.season_player_id, now(), now(), v_match.club_id
  from credited c
  on conflict (match_id, season_player_id) do update
    set credited_at = excluded.credited_at,
        voided_at = null;

  get diagnostics v_credited = row_count;
  update private.waitlist_auto_processed_matches
     set credited_count = v_credited where match_id = v_match.id;

  if v_credited > 0 then
    perform private.rebuild_sport_waitlist_order(v_match.season_id, null);
    if private.is_feature_enabled('sports_management') then
      perform private.rebalance_upcoming_waitlist_matches(v_match.season_id);
    end if;
  end if;

  perform set_config('app.club_id', v_old_club_setting, true);
  return v_credited;
end;
$function$;

CREATE OR REPLACE FUNCTION private.recompute_match_convocations_internal(p_match_id uuid, p_reset_overrides boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select private.uid());
  v_season_id uuid;
  v_limit integer;
  v_match_type text;
  v_kickoff timestamptz;
  v_status text;
  v_available integer;
  v_convoked integer;
  v_waiting integer;
  v_auto_slots integer;
  -- 0 : par présence l'an dernier (rotation d'origine) ; 1 : ordre
  -- d'arrivée ; 2 : par choix de l'administrateur.
  v_mode integer := private.club_rule('waitlist_mode');
begin
  perform private.require_sports_management_enabled();
  -- La saison d'abord, le suivi du match ensuite : même ordre que
  -- lock_match_squads et que les réglages de la liste d'attente.
  perform 1 from public.seasons season
  where season.id = (
    select m.season_id from public.matches m where m.id = p_match_id
  ) for update;

  select m.season_id, w.squad_size_limit, m.match_type, m.kickoff_at, m.status
    into v_season_id, v_limit, v_match_type, v_kickoff, v_status
  from public.matches m
  join public.match_sport_workflows w on w.match_id = m.id
  where m.id = p_match_id for update of w;
  if not found then
    raise exception 'Sport workflow not found' using errcode = 'PT404';
  end if;

  -- L'effectif est déjà verrouillé à T-15 : ne rien réécrire pour ce match.
  if v_status = 'a_venir'
     and v_kickoff is not null
     and now() < private.match_prediction_closes_at(v_kickoff) then
    -- Une liste toute neuve est triée selon les trois critères ; ensuite,
    -- pas de retri ici : l'ordre choisi par l'administrateur est conservé.
    -- La liste n'est retriée que lorsque des +1 changent (coup d'envoi,
    -- annulation) ou lorsque l'administrateur clique sur « Recalculer ».
    perform private.ensure_sport_waitlist(v_season_id, v_actor);

    -- Un choix manuel de l'admin est conservé (comme avant la refonte, il
    -- peut pré-placer un joueur absent ou sans réponse). Il disparaît sur
    -- demande explicite, pour un joueur inéligible, ou quand un joueur
    -- présent se désiste (voir clear_manual_override_on_availability).
    update public.match_sport_participants p
       set convocation_manual_override = false,
           updated_at = now()
     where p.match_id = p_match_id
       and p.season_player_id is not null
       and p.convocation_manual_override
       and (
         p_reset_overrides
         or not p.is_eligible
         or p.convocation_status not in ('convoked', 'not_convoked')
       );

    select greatest(0, v_limit - count(*)::integer) into v_auto_slots
    from public.match_sport_participants p
    join public.season_players sp on sp.id = p.season_player_id
    where p.match_id = p_match_id
      and p.convocation_manual_override
      and p.convocation_status = 'convoked'
      and not sp.is_coach;

    -- Match « entre nous » : inchangé, tous les présents sont convoqués.
    -- Mode « par choix » : tous les présents sont convoqués et
    -- l'administrateur place lui-même en attente ceux qui sont en trop.
    if v_match_type = 'entre_nous' or v_mode = 2 then
      v_auto_slots := 2147483647;
    end if;

    -- Un seul passage fixe l'état de TOUS les membres du match :
    -- le rang ne concerne que les joueurs présents, éligibles et non forcés.
    with ranked as (
      select p.id, row_number() over (
        order by
          -- Ordre d'arrivée : le premier à s'être dit présent passe d'abord.
          case when v_mode = 1
                      and private.club_rule('waitlist_priority_enabled') = 1
                 then e.manual_waitlist_count end desc nulls last,
          case when v_mode = 1 then p.availability_updated_at end asc nulls last,
          e.position desc, p.id
      ) as priority
      from public.match_sport_participants p
      join public.sport_waitlist_entries e
        on e.season_player_id = p.season_player_id
       and e.season_id = v_season_id
      where p.match_id = p_match_id
        and p.is_eligible
        and p.availability_status = 'available'
        and not p.convocation_manual_override
    ), decision as (
      select p.id,
        private.match_waitlist_position(p_match_id, p.season_player_id, e.position) as position,
        sp.is_coach, r.priority,
        p.convocation_manual_override and not sp.is_coach as manual,
        case
          when sp.is_coach and p.availability_status = 'available'
            then 'convoked'::public.sport_convocation_status
          when sp.is_coach
            then 'not_applicable'::public.sport_convocation_status
          when p.convocation_manual_override
            then p.convocation_status
          when r.priority <= v_auto_slots
            then 'convoked'::public.sport_convocation_status
          when r.priority > v_auto_slots
            then 'not_convoked'::public.sport_convocation_status
          else 'not_applicable'::public.sport_convocation_status
        end as status
      from public.match_sport_participants p
      join public.season_players sp on sp.id = p.season_player_id
      left join public.sport_waitlist_entries e
        on e.season_player_id = p.season_player_id
       and e.season_id = v_season_id
      left join ranked r on r.id = p.id
      where p.match_id = p_match_id
    )
    update public.match_sport_participants p
       set convocation_status = d.status,
           convocation_manual_override = d.manual,
           -- Compatibilité avec le Live : un joueur qui figurait en attente
           -- dans la dernière composition publiée rejoint le banc s'il est
           -- ensuite convoqué. Cette trace ne modifie jamais sa priorité.
           promoted_after_withdrawal_at = case
             when d.status = 'convoked'
              and exists (
                select 1
                from public.match_composition_publications pub
                where pub.match_id = p_match_id
                  and pub.version = (
                    select max(latest.version)
                    from public.match_composition_publications latest
                    where latest.match_id = p_match_id
                  )
                  and (pub.snapshot -> 'entries') @> jsonb_build_array(
                    jsonb_build_object(
                      'participant_id', p.id::text,
                      'convocation_status', 'not_convoked'
                    )
                  )
              ) then coalesce(p.promoted_after_withdrawal_at, now())
             else null
           end,
           promoted_from_participant_id = null,
           waitlist_position_snapshot =
             case when d.is_coach then null else d.position end,
           waitlist_recommended_not_convoked =
             not d.manual and coalesce(d.priority > v_auto_slots, false),
           -- Un tour d'attente ne compte que pour un joueur présent.
           waitlist_turn_should_consume = d.status = 'not_convoked'
             and p.availability_status = 'available',
           waitlist_turn_state = case
             when d.is_coach then 'not_applicable'::public.sport_waitlist_turn_state
             when p.waitlist_turn_state = 'consumed'
               then 'consumed'::public.sport_waitlist_turn_state
             when d.status = 'not_convoked'
              and p.availability_status = 'available'
               then 'pending'::public.sport_waitlist_turn_state
             when d.status = 'convoked'
               then 'waived'::public.sport_waitlist_turn_state
             else 'not_applicable'::public.sport_waitlist_turn_state
           end,
           waitlist_turn_updated_at = now(),
           updated_at = now()
      from decision d
     where p.id = d.id;

    update public.match_sport_workflows
       set convocation_generated_at = now(),
           updated_by = coalesce(v_actor, updated_by),
           updated_at = now()
    where match_id = p_match_id;
  end if;

  select count(*)::integer,
         count(*) filter (where p.convocation_status = 'convoked')::integer,
         count(*) filter (where p.convocation_status = 'not_convoked')::integer
    into v_available, v_convoked, v_waiting
  from public.match_sport_participants p
  join public.season_players sp on sp.id = p.season_player_id
  where p.match_id = p_match_id
    and p.is_eligible
    and p.availability_status = 'available'
    and not sp.is_coach;

  return jsonb_build_object(
    'match_id', p_match_id,
    'squad_size_limit', v_limit,
    'available_count', v_available,
    'convoked_count', v_convoked,
    'not_convoked_count', v_waiting,
    'over_limit_count', greatest(0, v_convoked - v_limit)
  );
end;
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
          availability_comment_private = left(btrim(v_row.reason), 500),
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
          'private_comment', left(btrim(v_row.reason), 500),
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
