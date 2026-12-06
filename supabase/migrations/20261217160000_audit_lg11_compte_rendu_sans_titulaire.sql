-- Audit de logique du 06/12/2026 : LG11.
-- Le compte rendu (saisie manuelle ou après le Live) ne peut plus être validé
-- sans aucun titulaire : les statistiques de l'équipe (matchs joués) et des
-- joueurs divergeaient. Les buts sans buteur restent permis (avertissement),
-- comme dans le Live.
begin;

CREATE OR REPLACE FUNCTION private.submit_match_sport_report(p_match_id uuid, p_score_as_grinta integer, p_score_adverse integer, p_lineup jsonb, p_goal_actions jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select private.uid());
  v_reason text := nullif(btrim(p_reason), '');
  v_is_admin boolean;
  v_formation_code text;
  v_field_count integer;
  v_present_count integer;
  v_us_goals integer;
  v_them_goals integer;
  v_clean_sheet_participant uuid;
  v_participants jsonb;
  v_facts_changed boolean;
  v_composition_changed boolean;
  v_current_version integer;
  v_next_version integer;
  v_squad_limit integer;
  v_snapshot jsonb;
  v_finalize_result jsonb;
begin
  perform private.require_sports_management_enabled();

  v_is_admin := private.is_admin();
  if not v_is_admin and not private.is_match_coach_or_admin(p_match_id) then
    raise exception 'Action réservée au coach ou à l’administrateur.' using errcode = '42501';
  end if;
  -- Un coach non administrateur ne valide que le compte rendu du match qu'il
  -- vient de suivre en direct, comme aujourd'hui à l'export du Live.
  if not v_is_admin and not exists (
    select 1
    from public.match_live_sessions session
    where session.match_id = p_match_id
      and session.state = 'finished'
  ) then
    raise exception 'Termine le Live avant de valider le compte rendu.' using errcode = '22023';
  end if;

  if v_reason is not null and char_length(v_reason) > 500 then
    raise exception 'La raison ne peut pas dépasser 500 caractères.' using errcode = '22023';
  end if;
  if p_score_as_grinta is null or p_score_as_grinta not between 0 and 99
     or p_score_adverse is null or p_score_adverse not between 0 and 99 then
    raise exception 'Le score doit être compris entre 0 et 99.' using errcode = '22023';
  end if;
  if p_lineup is null or jsonb_typeof(p_lineup) <> 'object'
     or jsonb_typeof(p_lineup -> 'entries') <> 'array' then
    raise exception 'La composition est mal formée. Recharge l’écran.' using errcode = '22023';
  end if;
  if p_goal_actions is null or jsonb_typeof(p_goal_actions) <> 'array' then
    raise exception 'La liste des buts est mal formée. Recharge l’écran.' using errcode = '22023';
  end if;
  if jsonb_array_length(p_goal_actions) > 198 then
    raise exception 'Trop de buts dans le compte rendu.' using errcode = '22023';
  end if;

  v_formation_code := nullif(btrim(p_lineup ->> 'formation_code'), '');
  if v_formation_code is not null and char_length(v_formation_code) > 32 then
    raise exception 'Le dispositif ne peut pas dépasser 32 caractères.' using errcode = '22023';
  end if;

  -- ---------------------------------------------------------------- effectif
  create temporary table if not exists pg_temp.sport_report_lineup (
    participant_id uuid primary key,
    zone public.sport_composition_zone not null,
    x numeric(7,6),
    y numeric(7,6),
    slot_label text,
    sort_order integer not null
  ) on commit drop;
  truncate table pg_temp.sport_report_lineup;

  begin
    insert into pg_temp.sport_report_lineup(
      participant_id, zone, x, y, slot_label, sort_order
    )
    select
      (item ->> 'participant_id')::uuid,
      case item ->> 'zone'
        when 'field' then 'field'::public.sport_composition_zone
        when 'bench' then 'bench'::public.sport_composition_zone
        else 'not_selected'::public.sport_composition_zone
      end,
      case when item ->> 'zone' = 'field'
        then round((item ->> 'x')::numeric, 6) else null end,
      case when item ->> 'zone' = 'field'
        then round((item ->> 'y')::numeric, 6) else null end,
      left(nullif(btrim(item ->> 'slot_label'), ''), 16),
      greatest(coalesce((item ->> 'sort_order')::integer, 0), 0)
    from jsonb_array_elements(p_lineup -> 'entries') item;
  exception
    when unique_violation then
      raise exception 'Un joueur ne peut apparaître qu’une seule fois.' using errcode = '22023';
    when invalid_text_representation or numeric_value_out_of_range then
      raise exception 'Une ligne de la composition est invalide. Recharge l’écran.' using errcode = '22023';
  end;

  if exists (
    select 1
    from pg_temp.sport_report_lineup entry
    left join public.match_sport_participants participant
      on participant.id = entry.participant_id
     and participant.match_id = p_match_id
     and (
       participant.is_eligible
       or participant.final_presence_status <> 'pending'
     )
    where participant.id is null
  ) then
    raise exception 'Le compte rendu contient un joueur inconnu. Recharge l’écran.' using errcode = '22023';
  end if;

  if exists (
    select 1 from pg_temp.sport_report_lineup entry
    where entry.zone = 'field'
      and (
        entry.x is null or entry.y is null
        or entry.x < 0 or entry.x > 1
        or entry.y < 0 or entry.y > 1
      )
  ) then
    raise exception 'Chaque titulaire doit avoir une place sur le terrain.' using errcode = '22023';
  end if;

  select
    count(*) filter (where zone = 'field'),
    count(*) filter (where zone in ('field', 'bench'))
  into v_field_count, v_present_count
  from pg_temp.sport_report_lineup;

  if v_field_count > 11 then
    raise exception 'Un match ne peut pas avoir plus de 11 titulaires.' using errcode = '22023';
  end if;
  if v_present_count = 0 then
    raise exception 'Il faut au moins un joueur présent.' using errcode = '22023';
  end if;
  -- LG11 : un compte rendu sans titulaire fausse les statistiques de
  -- l'équipe et des joueurs (matchs joués différents). Refusé, que le compte
  -- rendu vienne du Live ou de la saisie manuelle.
  if v_field_count = 0 then
    raise exception 'Place au moins un titulaire sur le terrain avant de valider le compte rendu.'
      using errcode = '22023';
  end if;

  -- ---------------------------------------------------------- faits du match
  create temporary table if not exists pg_temp.sport_report_goals (
    ordinal integer primary key,
    minute smallint,
    team_side text not null,
    scorer_participant_id uuid,
    assist_participant_id uuid,
    assist_kind text not null,
    is_own_goal boolean not null,
    source text not null,
    source_live_event_id uuid
  ) on commit drop;
  truncate table pg_temp.sport_report_goals;

  begin
    insert into pg_temp.sport_report_goals(
      ordinal, minute, team_side, scorer_participant_id, assist_participant_id,
      assist_kind, is_own_goal, source, source_live_event_id
    )
    select
      (position - 1)::integer,
      nullif(item ->> 'minute', '')::smallint,
      case item ->> 'team_side'
        when 'opponent' then 'opponent'
        else 'as_grinta'
      end,
      nullif(item ->> 'scorer_participant_id', '')::uuid,
      nullif(item ->> 'assist_participant_id', '')::uuid,
      case
        when nullif(item ->> 'assist_participant_id', '') is not null then 'player'
        when item ->> 'assist_kind' = 'none' then 'none'
        else 'unknown'
      end,
      coalesce((item ->> 'is_own_goal')::boolean, false),
      case item ->> 'source'
        when 'live' then 'live'
        when 'legacy' then 'legacy'
        else 'manual'
      end,
      nullif(item ->> 'source_live_event_id', '')::uuid
    from jsonb_array_elements(p_goal_actions) with ordinality as t(item, position);
  exception
    when invalid_text_representation or numeric_value_out_of_range then
      raise exception 'Un but du compte rendu est invalide. Recharge l’écran.' using errcode = '22023';
  end;

  -- Ni un but adverse ni un CSC ne peut porter une passe décisive.
  update pg_temp.sport_report_goals
  set assist_kind = 'none'
  where team_side = 'opponent' or is_own_goal;

  if exists (
    select 1 from pg_temp.sport_report_goals goal
    where goal.minute is not null and (goal.minute < 0 or goal.minute > 130)
  ) then
    raise exception 'La minute d’un but doit être comprise entre 0 et 130.' using errcode = '22023';
  end if;

  if exists (
    select 1 from pg_temp.sport_report_goals goal
    where goal.team_side = 'opponent'
      and (goal.scorer_participant_id is not null or goal.assist_participant_id is not null)
  ) then
    raise exception 'Un but adverse ne peut pas être attribué à un joueur de ton équipe.'
      using errcode = '22023';
  end if;

  if exists (
    select 1 from pg_temp.sport_report_goals goal
    where goal.is_own_goal
      and (goal.scorer_participant_id is not null or goal.assist_participant_id is not null)
  ) then
    raise exception 'Un but contre son camp ne peut pas être attribué à un joueur.' using errcode = '22023';
  end if;

  if exists (
    select 1 from pg_temp.sport_report_goals goal
    where goal.assist_participant_id is not null
      and (
        goal.scorer_participant_id is null
        or goal.assist_participant_id = goal.scorer_participant_id
      )
  ) then
    raise exception 'Le passeur doit être différent du buteur.' using errcode = '22023';
  end if;

  if exists (
    select 1 from pg_temp.sport_report_goals goal
    where (
        goal.scorer_participant_id is not null
        and not exists (
          select 1 from pg_temp.sport_report_lineup entry
          where entry.participant_id = goal.scorer_participant_id
            and entry.zone in ('field', 'bench')
        )
      )
      or (
        goal.assist_participant_id is not null
        and not exists (
          select 1 from pg_temp.sport_report_lineup entry
          where entry.participant_id = goal.assist_participant_id
            and entry.zone in ('field', 'bench')
        )
      )
  ) then
    raise exception 'Le buteur ou le passeur doit faire partie de l’effectif du match.' using errcode = '22023';
  end if;

  select
    count(*) filter (where team_side = 'as_grinta'),
    count(*) filter (where team_side = 'opponent')
  into v_us_goals, v_them_goals
  from pg_temp.sport_report_goals;

  -- Le score est la conséquence exacte des faits enregistrés.
  if v_us_goals <> p_score_as_grinta or v_them_goals <> p_score_adverse then
    raise exception 'Le score doit correspondre exactement aux buts saisis.' using errcode = '22023';
  end if;

  -- ------------------------------------------------------- clean sheet auto
  -- Aucune saisie manuelle : la cage inviolée se déduit du score adverse et du
  -- gardien réellement aligné. Le titulaire prime sur le remplaçant.
  if p_score_adverse = 0 then
    select entry.participant_id
    into v_clean_sheet_participant
    from pg_temp.sport_report_lineup entry
    join public.match_sport_participants participant on participant.id = entry.participant_id
    left join public.season_players player on player.id = participant.season_player_id
    left join public.guest_players guest on guest.id = participant.guest_player_id
    where entry.zone in ('field', 'bench')
      and coalesce(player.is_goalkeeper, guest.is_goalkeeper, false)
    order by
      case when entry.zone = 'field' then 0 else 1 end,
      entry.sort_order,
      entry.participant_id
    limit 1;
  end if;

  -- ------------------------------------- compteurs dérivés des faits du match
  select coalesce(jsonb_agg(jsonb_build_object(
    'participant_id', participant.id,
    'present', coalesce(entry.zone in ('field', 'bench'), false),
    'final_selection_status', case
      when entry.zone = 'field' then 'starter'
      when entry.zone = 'bench' then 'substitute'
      else 'not_selected'
    end,
    'goals', coalesce(scored.total, 0),
    'assists', coalesce(assisted.total, 0),
    'clean_sheet', v_clean_sheet_participant is not null
      and participant.id = v_clean_sheet_participant
  )), '[]'::jsonb)
  into v_participants
  from public.match_sport_participants participant
  left join pg_temp.sport_report_lineup entry on entry.participant_id = participant.id
  left join lateral (
    select count(*)::integer as total
    from pg_temp.sport_report_goals goal
    where goal.scorer_participant_id = participant.id
  ) scored on true
  left join lateral (
    select count(*)::integer as total
    from pg_temp.sport_report_goals goal
    where goal.assist_participant_id = participant.id
  ) assisted on true
  where participant.match_id = p_match_id
    and (
      participant.is_eligible
      or participant.final_presence_status <> 'pending'
    );

  -- ------------------------------------------------ écriture des faits du match
  select
    exists (
      select ordinal, minute, team_side, scorer_participant_id,
             assist_participant_id, assist_kind, is_own_goal
      from pg_temp.sport_report_goals
      except
      select ordinal, minute, team_side, scorer_participant_id,
             assist_participant_id, assist_kind, is_own_goal
      from public.match_sport_goal_actions
      where match_id = p_match_id
    )
    or exists (
      select ordinal, minute, team_side, scorer_participant_id,
             assist_participant_id, assist_kind, is_own_goal
      from public.match_sport_goal_actions
      where match_id = p_match_id
      except
      select ordinal, minute, team_side, scorer_participant_id,
             assist_participant_id, assist_kind, is_own_goal
      from pg_temp.sport_report_goals
    )
  into v_facts_changed;

  delete from public.match_sport_goal_actions where match_id = p_match_id;
  insert into public.match_sport_goal_actions(
    match_id, ordinal, minute, team_side, scorer_participant_id,
    assist_participant_id, assist_kind, is_own_goal, source,
    source_live_event_id, created_by, updated_by
  )
  select
    p_match_id, goal.ordinal, goal.minute, goal.team_side,
    goal.scorer_participant_id, goal.assist_participant_id, goal.assist_kind,
    goal.is_own_goal, goal.source, goal.source_live_event_id, v_actor, v_actor
  from pg_temp.sport_report_goals goal;

  perform set_config(
    'as_grinta.sport_report_facts_changed',
    case when v_facts_changed then 'on' else 'off' end,
    true
  );
  if not v_is_admin then
    perform set_config('as_grinta.allow_coach_live_finalize', 'on', true);
  end if;

  v_finalize_result := private.finalize_match_sport_postgame(
    p_match_id,
    p_score_as_grinta,
    p_score_adverse,
    v_participants,
    v_reason
  );

  -- ------------------------------------------- composition réellement alignée
  select
    exists (
      select 1
      from pg_temp.sport_report_lineup entry
      full outer join public.match_composition_entries existing
        on existing.match_id = p_match_id
       and existing.participant_id = entry.participant_id
      where entry.participant_id is null
         or existing.participant_id is null
         or existing.zone is distinct from entry.zone
         or existing.x is distinct from entry.x
         or existing.y is distinct from entry.y
    )
    or exists (
      select 1
      from public.match_compositions composition
      where composition.match_id = p_match_id
        and composition.formation_code is distinct from v_formation_code
    )
  into v_composition_changed;

  if v_composition_changed then
    select composition.version, workflow.squad_size_limit
    into v_current_version, v_squad_limit
    from public.match_compositions composition
    join public.match_sport_workflows workflow
      on workflow.match_id = composition.match_id
    where composition.match_id = p_match_id
    for update of composition, workflow;

    if found then
      perform set_config('as_grinta.allow_postmatch_composition_write', 'on', true);

      insert into public.match_composition_entries(
        match_id, participant_id, zone, x, y, slot_label, sort_order
      )
      select p_match_id, entry.participant_id, entry.zone, entry.x, entry.y,
             entry.slot_label, entry.sort_order
      from pg_temp.sport_report_lineup entry
      on conflict (match_id, participant_id) do update
      set zone = excluded.zone,
          x = excluded.x,
          y = excluded.y,
          slot_label = excluded.slot_label,
          sort_order = excluded.sort_order;

      -- Un participant absent du compte rendu n'est plus dans l'effectif.
      update public.match_composition_entries existing
      set zone = 'not_selected'::public.sport_composition_zone,
          x = null,
          y = null,
          slot_label = null
      where existing.match_id = p_match_id
        and existing.zone <> 'not_selected'
        and not exists (
          select 1 from pg_temp.sport_report_lineup entry
          where entry.participant_id = existing.participant_id
        );

      update public.match_sport_participants participant
      set selection_status = case entry.zone
            when 'field' then 'starter'::public.sport_selection_status
            when 'bench' then 'substitute'::public.sport_selection_status
            else 'not_selected'::public.sport_selection_status
          end,
          selection_updated_at = now(),
          selection_updated_by = v_actor,
          updated_at = now()
      from public.match_composition_entries entry
      where participant.match_id = p_match_id
        and entry.match_id = p_match_id
        and entry.participant_id = participant.id;

      v_next_version := v_current_version + 1;

      update public.match_compositions
      set formation_code = coalesce(v_formation_code, formation_code),
          status = 'published',
          version = v_next_version,
          has_unpublished_changes = false,
          squad_size_exception_approved = v_present_count > v_squad_limit,
          published_at = now(),
          published_by = v_actor,
          last_modified_at = now(),
          last_modified_by = v_actor
      where match_id = p_match_id;

      update public.match_sport_workflows
      set composition_state = 'published',
          composition_version = v_next_version,
          updated_by = v_actor,
          updated_at = now()
      where match_id = p_match_id;

      update public.match_sport_finalizations
      set composition_version = v_next_version,
          updated_at = now()
      where match_id = p_match_id;

      v_snapshot := private.composition_snapshot(p_match_id)
        || jsonb_build_object(
          'published_at', now(),
          'publication_kind', 'postmatch'
        );

      insert into public.match_composition_publications(
        match_id, version, formation_code, snapshot, publication_kind, published_by
      )
      select p_match_id, v_next_version, composition.formation_code, v_snapshot,
             'postmatch', v_actor
      from public.match_compositions composition
      where composition.match_id = p_match_id;

      insert into private.sport_admin_audit_log(
        match_id, action, actor_profile_id, reason, metadata
      ) values (
        p_match_id,
        'publish_match_report_composition',
        v_actor,
        v_reason,
        jsonb_build_object(
          'composition_version', v_next_version,
          'field_count', v_field_count,
          'present_count', v_present_count,
          'source', 'match_report'
        )
      );
    end if;
  end if;

  if v_facts_changed then
    insert into private.sport_admin_audit_log(
      match_id, action, actor_profile_id, reason, metadata
    ) values (
      p_match_id,
      'update_match_goal_actions',
      v_actor,
      v_reason,
      jsonb_build_object(
        'as_grinta_goals', v_us_goals,
        'opponent_goals', v_them_goals,
        'attributed_scorers', (
          select count(*) from pg_temp.sport_report_goals
          where scorer_participant_id is not null
        ),
        'attributed_assists', (
          select count(*) from pg_temp.sport_report_goals
          where assist_participant_id is not null
        )
      )
    );
  end if;

  -- Le suivi en direct est consommé : sa chronologie reste lisible, mais le
  -- compte rendu est désormais la référence.
  update public.match_live_sessions session
  set exported = true,
      exported_at = coalesce(session.exported_at, now()),
      score_as_grinta = p_score_as_grinta,
      score_adverse = p_score_adverse,
      updated_by = v_actor,
      updated_at = now()
  where session.match_id = p_match_id
    and session.state = 'finished';

  return private.get_match_sport_report(p_match_id)
    || jsonb_build_object(
      'validation_kind', coalesce(v_finalize_result ->> 'validation_kind', 'initial')
    );
end;
$function$;

commit;
