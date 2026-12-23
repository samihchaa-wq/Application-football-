-- Corriger un résultat ne donne plus de badge qui ne correspond à rien.
--
-- Avant : l'enregistrement d'un compte rendu écrit les présents, puis les
-- buteurs, puis le score, et chaque écriture recalculait les badges. Pendant
-- une correction, le nouveau buteur était donc jugé avec l'ancien score. Un
-- match corrigé de 1-0 en 3-2 donnait « Minimum syndical » (seul but d'une
-- victoire 1-0) à ses nouveaux buteurs ; un joueur ajouté à un match passé de
-- la victoire à la défaite gagnait une victoire de trop pour « 10 victoires ».
-- Ces badges restent à vie et envoient une notification.
--
-- Maintenant : aucun calcul pendant l'écriture, un seul à la fin, avec le
-- compte rendu complet. Le repère est propre à la transaction : une erreur
-- l'annule avec le reste.

CREATE OR REPLACE FUNCTION public.recalculate_profile_badges(p_profile_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v jsonb;
  b record;
  val integer;
  earned boolean;
  v_after jsonb;
begin
  if p_profile_id is null then
    return;
  end if;

  -- Un compte rendu est en cours d'écriture : buteurs, présents et score
  -- changent l'un après l'autre. Le calcul se fait une fois, à la fin.
  if current_setting('app.badges_en_attente', true) = 'on' then
    return;
  end if;

  select to_jsonb(t)
  into v
  from private.profile_badge_metrics(p_profile_id) t;

  if v is null then
    return;
  end if;

  for b in
    select id, code, name, metric, threshold
    from public.badges
    where auto
      and kind = 'tier'
      and metric is not null
      and threshold is not null
  loop
    val := coalesce((v ->> b.metric)::int, 0);

    if b.metric in ('max_match_goals', 'max_match_assists') then
      -- Exploit dans un match : il faut un match dont le total atteint ce
      -- seuil sans atteindre un palier supérieur du même barème.
      select exists (
        select 1
        from public.season_players sp
        join public.matches m
          on m.season_id = sp.season_id
         and m.status in ('termine', 'archive')
        join public.match_player_stats st
          on st.season_player_id = sp.id
         and st.match_id = m.id
        cross join lateral (
          select case b.metric
            when 'max_match_goals' then coalesce(st.goals, 0)
            else coalesce(st.assists, 0)
          end as n
        ) x
        where sp.profile_id = p_profile_id
          and x.n >= b.threshold
          and not exists (
            select 1
            from public.badges higher
            where higher.kind = 'tier'
              and higher.metric = b.metric
              and higher.threshold > b.threshold
              and higher.threshold <= x.n
          )
      )
      into earned;
    else
      earned := val >= b.threshold;
    end if;

    if earned then
      v_after := null;

      insert into public.profile_badges(profile_id, badge_id, source)
      values (p_profile_id, b.id, 'auto')
      on conflict (profile_id, badge_id) do nothing
      returning jsonb_build_object(
        'profile_id', profile_id,
        'badge_id', badge_id,
        'source', source,
        'awarded_by', awarded_by,
        'awarded_at', awarded_at
      ) into v_after;

      if v_after is not null then
        insert into private.profile_badge_audit_log (
          event_type, profile_id, badge_id, badge_code, badge_name,
          actor_profile_id, occurred_at, source, metadata,
          state_before, state_after
        )
        values (
          'award', p_profile_id, b.id, b.code, b.name,
          null, now(), 'auto',
          jsonb_build_object(
            'reason', 'metric_threshold_met',
            'metric', b.metric,
            'threshold', b.threshold,
            'value', val
          ),
          null, v_after
        );
      end if;
    elsif b.metric in ('max_match_goals', 'max_match_assists') then
      -- Seuls les badges d'exploit dans un match se retirent. Les paliers
      -- (matchs, buts, séries…) ne bougent jamais.
      perform private.revoke_unearned_auto_badge(
        p_profile_id, b.id, b.code, b.name,
        jsonb_build_object(
          'reason', 'match_exploit_no_longer_met',
          'metric', b.metric,
          'threshold', b.threshold
        )
      );
    end if;
  end loop;

  for b in
    select distinct on (badge.id)
      badge.id, badge.code, badge.name, badge.auto_rule, exploit.match_id
    from private.profile_match_exploits(p_profile_id) exploit
    join public.badges badge on badge.auto_rule = exploit.rule
    order by badge.id, exploit.kickoff_at, exploit.match_id
  loop
    v_after := null;

    insert into public.profile_badges(profile_id, badge_id, source)
    values (p_profile_id, b.id, 'auto')
    on conflict (profile_id, badge_id) do nothing
    returning jsonb_build_object(
      'profile_id', profile_id,
      'badge_id', badge_id,
      'source', source,
      'awarded_by', awarded_by,
      'awarded_at', awarded_at
    ) into v_after;

    if v_after is not null then
      insert into private.profile_badge_audit_log (
        event_type, profile_id, badge_id, badge_code, badge_name,
        actor_profile_id, occurred_at, source, metadata,
        state_before, state_after
      )
      values (
        'award', p_profile_id, b.id, b.code, b.name,
        null, now(), 'auto',
        jsonb_build_object(
          'reason', 'match_exploit',
          'rule', b.auto_rule,
          'match_id', b.match_id
        ),
        null, v_after
      );
    end if;
  end loop;
end;
$function$;

CREATE OR REPLACE FUNCTION private.finalize_match_sport_postgame(p_match_id uuid, p_score_as_grinta integer, p_score_adverse integer, p_participants jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select private.uid());
  v_reason text := nullif(btrim(p_reason), '');
  v_match_status text;
  v_kickoff_at timestamptz;
  v_existing_version integer := 0;
  v_composition_version integer := 0;
  v_expected integer;
  v_received integer;
  v_present_count integer;
  v_starter_count integer;
  v_goal_total integer;
  v_assist_total integer;
  v_clean_sheet_count integer;
  v_permanent_present uuid[];
  v_permanent_scorers jsonb;
  v_permanent_clean_sheet uuid;
  v_snapshot jsonb;
  v_kind text;
  v_facts_changed boolean := coalesce(
    current_setting('as_grinta.sport_report_facts_changed', true), 'off'
  ) = 'on';
begin
  perform private.require_sports_management_enabled();
  if not private.is_admin()
     and not (
       current_setting('as_grinta.allow_coach_live_finalize', true) = 'on'
       and private.is_match_coach_or_admin(p_match_id)
     ) then
    raise exception 'Action réservée à l’administrateur ou au coach du Live.'
      using errcode = '42501';
  end if;
  if p_score_as_grinta is null or p_score_as_grinta not between 0 and 99
     or p_score_adverse is null or p_score_adverse not between 0 and 99 then
    raise exception 'Le score doit être compris entre 0 et 99.' using errcode = '22023';
  end if;
  if p_participants is null or jsonb_typeof(p_participants) <> 'array' then
    raise exception 'La liste des joueurs est mal formée. Recharge l’écran.' using errcode = '22023';
  end if;
  if v_reason is not null and char_length(v_reason) > 500 then
    raise exception 'La raison ne peut pas dépasser 500 caractères.' using errcode = '22023';
  end if;

  select match.status, match.kickoff_at, workflow.composition_version
  into v_match_status, v_kickoff_at, v_composition_version
  from public.matches match
  join public.match_sport_workflows workflow on workflow.match_id = match.id
  where match.id = p_match_id
  for update of match, workflow;

  if not found then
    raise exception 'Le suivi sportif de ce match est introuvable.' using errcode = 'PT404';
  end if;

  select finalization.version
  into v_existing_version
  from public.match_sport_finalizations finalization
  where finalization.match_id = p_match_id
  for update;

  if not found then
    v_existing_version := 0;
  end if;

  if v_match_status not in ('a_venir', 'termine') then
    raise exception 'Seul un match à venir ou terminé peut être validé.' using errcode = '22023';
  end if;
  if now() < v_kickoff_at and not exists (
    select 1
    from public.match_live_sessions live_session
    where live_session.match_id = p_match_id
      and live_session.state = 'finished'
  ) then
    raise exception 'Démarre puis termine le match dans le Live avant de le valider.' using errcode = '22023';
  end if;

  create temporary table if not exists pg_temp.sport_final_input (
    participant_id uuid primary key,
    present boolean not null,
    final_selection_status public.sport_selection_status not null,
    goals integer not null,
    assists integer not null,
    clean_sheet boolean not null
  ) on commit drop;
  truncate table pg_temp.sport_final_input;

  begin
    insert into pg_temp.sport_final_input(
      participant_id, present, final_selection_status, goals, assists, clean_sheet
    )
    select
      (item ->> 'participant_id')::uuid,
      coalesce((item ->> 'present')::boolean, false),
      (item ->> 'final_selection_status')::public.sport_selection_status,
      coalesce((item ->> 'goals')::integer, 0),
      coalesce((item ->> 'assists')::integer, 0),
      coalesce((item ->> 'clean_sheet')::boolean, false)
    from jsonb_array_elements(p_participants) item;
  exception
    when unique_violation then
      raise exception 'Un joueur ne peut apparaître qu’une seule fois.' using errcode = '22023';
    when invalid_text_representation or numeric_value_out_of_range or check_violation then
      raise exception 'Une ligne du compte rendu est invalide. Recharge l’écran.' using errcode = '22023';
  end;

  select count(*) into v_received from pg_temp.sport_final_input;
  select count(*) into v_expected
  from public.match_sport_participants participant
  where participant.match_id = p_match_id
    and (participant.is_eligible or participant.final_presence_status <> 'pending');
  if v_received <> v_expected then
    raise exception 'Chaque joueur du match doit apparaître une seule fois. Recharge l’écran.' using errcode = '22023';
  end if;
  if exists (
    select 1
    from pg_temp.sport_final_input input
    left join public.match_sport_participants participant
      on participant.id = input.participant_id
     and participant.match_id = p_match_id
     and (participant.is_eligible or participant.final_presence_status <> 'pending')
    where participant.id is null
  ) then
    raise exception 'Le compte rendu contient un joueur inconnu. Recharge l’écran.' using errcode = '22023';
  end if;

  if exists (
    select 1 from pg_temp.sport_final_input input
    where input.goals < 0 or input.goals > 99
      or input.assists < 0 or input.assists > 99
      or input.final_selection_status = 'undecided'
      or (
        not input.present and (
          input.final_selection_status <> 'not_selected'
          or input.goals <> 0
          or input.assists <> 0
          or input.clean_sheet
        )
      )
      or (input.goals > 0 and not input.present)
      or (input.assists > 0 and not input.present)
  ) then
    raise exception 'Les présences, rôles et statistiques ne sont pas cohérents.' using errcode = '22023';
  end if;

  select
    count(*) filter (where present),
    count(*) filter (where present and final_selection_status = 'starter'),
    coalesce(sum(goals), 0),
    coalesce(sum(assists), 0),
    count(*) filter (where clean_sheet)
  into v_present_count, v_starter_count, v_goal_total, v_assist_total, v_clean_sheet_count
  from pg_temp.sport_final_input;

  if v_present_count = 0 then
    raise exception 'Il faut au moins un joueur présent.' using errcode = '22023';
  end if;
  if v_starter_count > 11 then
    raise exception 'Un match ne peut pas avoir plus de 11 titulaires.' using errcode = '22023';
  end if;
  if v_goal_total > p_score_as_grinta then
    raise exception 'Il y a plus de buts attribués que de buts marqués par ton équipe.' using errcode = '22023';
  end if;
  -- Un but ne peut porter qu'une passe décisive : le total des passes ne peut
  -- donc jamais dépasser le nombre de buts marqués par AS Grinta.
  if v_assist_total > p_score_as_grinta then
    raise exception 'Il y a plus de passes décisives que de buts marqués par ton équipe.' using errcode = '22023';
  end if;
  if v_clean_sheet_count > 1 then
    raise exception 'Un seul gardien peut recevoir le clean sheet.' using errcode = '22023';
  end if;
  if v_clean_sheet_count = 1 and p_score_adverse <> 0 then
    raise exception 'Un clean sheet est impossible si l’adversaire a marqué.' using errcode = '22023';
  end if;
  if exists (
    select 1
    from pg_temp.sport_final_input input
    join public.match_sport_participants participant on participant.id = input.participant_id
    left join public.season_players player on player.id = participant.season_player_id
    left join public.guest_players guest on guest.id = participant.guest_player_id
    where input.clean_sheet
      and (
        not input.present
        or not coalesce(player.is_goalkeeper, guest.is_goalkeeper, false)
      )
  ) then
    raise exception 'Le clean sheet doit revenir à un gardien présent.' using errcode = '22023';
  end if;

  -- AS_GRINTA_FINALIZATION_RETRY_IDEMPOTENCY_V1
  -- Un paquet rejoué après perte de l'accusé réseau ne doit pas fabriquer une
  -- correction : même score, même composition, mêmes participants et même motif
  -- => on renvoie l'état courant sans aucune écriture supplémentaire.
  -- Une correction qui ne touche que les faits du match (minute, passeur) ne
  -- passe jamais par ce raccourci : `v_facts_changed` le neutralise.
  if not v_facts_changed
     and v_existing_version > 0
     and exists (
       select 1
       from public.match_sport_finalizations finalization
       where finalization.match_id = p_match_id
         and finalization.version = v_existing_version
         and finalization.score_as_grinta = p_score_as_grinta
         and finalization.score_adverse = p_score_adverse
         and finalization.composition_version = v_composition_version
     )
     and not exists (
       select 1
       from pg_temp.sport_final_input input
       join public.match_sport_participants participant
         on participant.id = input.participant_id
       where participant.match_id = p_match_id
         and (
           participant.final_presence_status is distinct from case
             when input.present then 'present'::public.sport_final_presence_status
             else 'actual_absent'::public.sport_final_presence_status
           end
           or participant.final_selection_status is distinct from input.final_selection_status
           or participant.final_goals is distinct from input.goals
           or participant.final_assists is distinct from input.assists
           or participant.final_clean_sheet is distinct from input.clean_sheet
         )
     )
     and (
       select audit.reason
       from private.sport_admin_audit_log audit
       where audit.match_id = p_match_id
         and audit.action in ('validate_final_attendance', 'correct_final_attendance')
       order by audit.id desc
       limit 1
     ) is not distinct from v_reason
  then
    return private.match_sport_finalization_snapshot(p_match_id)
      || jsonb_build_object('validation_kind', 'unchanged');
  end if;


  select coalesce(array_agg(participant.season_player_id), '{}'::uuid[])
  into v_permanent_present
  from pg_temp.sport_final_input input
  join public.match_sport_participants participant on participant.id = input.participant_id
  where input.present and participant.season_player_id is not null;

  select coalesce(jsonb_agg(jsonb_build_object(
    'season_player_id', participant.season_player_id,
    'goals', input.goals
  )), '[]'::jsonb)
  into v_permanent_scorers
  from pg_temp.sport_final_input input
  join public.match_sport_participants participant on participant.id = input.participant_id
  where input.goals > 0 and participant.season_player_id is not null;

  select participant.season_player_id into v_permanent_clean_sheet
  from pg_temp.sport_final_input input
  join public.match_sport_participants participant on participant.id = input.participant_id
  where input.clean_sheet and participant.season_player_id is not null
  limit 1;

  -- Aucun badge tant que tout n'est pas écrit (voir la fin de la fonction).
  perform set_config('app.badges_en_attente', 'on', true);

  perform public.staff_set_match_attendance(p_match_id, v_permanent_present);
  perform public.staff_set_match_mvp(p_match_id, '{}'::uuid[]);
  perform public.finalize_match_postgame(
    p_match_id,
    p_score_adverse,
    v_permanent_scorers,
    v_permanent_clean_sheet,
    p_score_as_grinta
  );

  -- `finalize_match_postgame` reconstruit intégralement les lignes de buts et
  -- de clean sheet du match ; les passes décisives sont reposées juste après,
  -- sur les mêmes lignes, en créant celles des passeurs qui n'ont ni marqué ni
  -- gardé leur cage inviolée.
  insert into public.match_player_stats(
    match_id, season_player_id, goals, clean_sheet, assists
  )
  select p_match_id, participant.season_player_id, 0, false, input.assists
  from pg_temp.sport_final_input input
  join public.match_sport_participants participant on participant.id = input.participant_id
  where input.assists > 0
    and participant.season_player_id is not null
  on conflict (match_id, season_player_id) do update
  set assists = excluded.assists,
      updated_at = now();

  create temporary table if not exists pg_temp.old_sport_final (
    participant_id uuid primary key,
    presence_status public.sport_final_presence_status not null,
    selection_status public.sport_selection_status not null,
    goals integer not null,
    assists integer not null,
    clean_sheet boolean not null
  ) on commit drop;
  truncate table pg_temp.old_sport_final;
  insert into pg_temp.old_sport_final
  select participant.id, participant.final_presence_status,
    participant.final_selection_status, participant.final_goals,
    participant.final_assists, participant.final_clean_sheet
  from public.match_sport_participants participant
  where participant.match_id = p_match_id;

  update public.match_sport_participants participant
  set final_presence_status = case
        when input.present then 'present'::public.sport_final_presence_status
        else 'actual_absent'::public.sport_final_presence_status
      end,
      final_selection_status = input.final_selection_status,
      final_goals = input.goals,
      final_assists = input.assists,
      final_clean_sheet = input.clean_sheet,
      final_presence_confirmed_at = now(),
      final_presence_confirmed_by = v_actor,
      updated_at = now()
  from pg_temp.sport_final_input input
  where participant.id = input.participant_id
    and participant.match_id = p_match_id;

  insert into public.match_sport_participant_events(
    participant_id, match_id, event_type, old_value, new_value,
    actor_profile_id, actor_kind
  )
  select participant.id, p_match_id, 'final_presence_validated',
    jsonb_build_object(
      'presence_status', old.presence_status,
      'selection_status', old.selection_status,
      'goals', old.goals,
      'assists', old.assists,
      'clean_sheet', old.clean_sheet
    ),
    jsonb_build_object(
      'presence_status', participant.final_presence_status,
      'selection_status', participant.final_selection_status,
      'goals', participant.final_goals,
      'assists', participant.final_assists,
      'clean_sheet', participant.final_clean_sheet
    ),
    v_actor, 'staff'
  from public.match_sport_participants participant
  join pg_temp.old_sport_final old on old.participant_id = participant.id
  where participant.match_id = p_match_id
    and (
      old.presence_status is distinct from participant.final_presence_status
      or old.selection_status is distinct from participant.final_selection_status
      or old.goals is distinct from participant.final_goals
      or old.assists is distinct from participant.final_assists
      or old.clean_sheet is distinct from participant.final_clean_sheet
    );

  update public.match_sport_workflows
  set availability_state = 'closed',
      composition_state = 'closed',
      presence_state = 'confirmed',
      vote_state = 'draft',
      updated_by = v_actor,
      updated_at = now()
  where match_id = p_match_id;

  v_kind := case when v_existing_version = 0 then 'initial' else 'correction' end;

  insert into public.match_sport_finalizations(
    match_id, version, score_as_grinta, score_adverse,
    composition_version, validated_by, corrected_at, corrected_by
  ) values (
    p_match_id, 1, p_score_as_grinta, p_score_adverse,
    v_composition_version, v_actor, null, null
  )
  on conflict (match_id) do update
  set version = match_sport_finalizations.version + 1,
      score_as_grinta = excluded.score_as_grinta,
      score_adverse = excluded.score_adverse,
      composition_version = excluded.composition_version,
      corrected_at = now(),
      corrected_by = v_actor,
      updated_at = now();

  v_snapshot := private.match_sport_finalization_snapshot(p_match_id)
    || jsonb_build_object('validation_kind', v_kind);

  insert into public.match_sport_finalization_versions(
    match_id, version, snapshot, validation_kind, created_by
  )
  select finalization.match_id, finalization.version, v_snapshot, v_kind, v_actor
  from public.match_sport_finalizations finalization
  where finalization.match_id = p_match_id;

  insert into private.sport_admin_audit_log(
    match_id, action, actor_profile_id, reason, metadata
  ) values (
    p_match_id,
    case when v_kind = 'initial' then 'validate_final_attendance' else 'correct_final_attendance' end,
    v_actor,
    v_reason,
    jsonb_build_object(
      'version', v_existing_version + 1,
      'score_as_grinta', p_score_as_grinta,
      'score_adverse', p_score_adverse,
      'present_count', v_present_count,
      'starter_count', v_starter_count,
      'guest_present_count', (
        select count(*)
        from pg_temp.sport_final_input input
        join public.match_sport_participants participant on participant.id = input.participant_id
        where input.present and participant.guest_player_id is not null
      ),
      'attributed_goals', v_goal_total,
      'attributed_assists', v_assist_total
    )
  );

  -- Présents, buts, passes et score sont tous ceux du nouveau compte rendu :
  -- les badges se calculent maintenant, une seule fois par joueur.
  perform set_config('app.badges_en_attente', 'off', true);
  if (
    select count(*) from public.profiles profile
    where profile.club_id = private.current_club_id()
  ) <= 60 then
    perform private.recalculate_club_badges(private.current_club_id());
  else
    insert into private.badge_recalc_pending (club_id)
    values (private.current_club_id())
    on conflict (club_id) do nothing;
  end if;

  return v_snapshot;
end;
$function$;
