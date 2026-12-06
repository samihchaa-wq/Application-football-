-- Audit de logique du 06/12/2026 : LG1, LG9, LG10.
--
-- LG1 : un match peut être annulé tant que son Live n'a pas démarré (avant
--   comme après l'heure du coup d'envoi). Le verrou des pronostics /
--   ouverture du Live continue de bloquer la MODIFICATION de la fiche.
-- LG10 : un match annulé n'occupe plus la date (un seul match par jour et
--   par club, hors matchs annulés).
-- LG9 : la minute d'un but va jusqu'à 130 (durée maximale 120 min + 10 min
--   d'arrêts) au lieu de 90.
begin;

create or replace function private.match_live_started(p_match_id uuid)
returns boolean
language sql stable security definer
set search_path to ''
as $$
  select exists (
    select 1 from public.match_live_sessions s
    where s.match_id = p_match_id and s.started_at is not null
  );
$$;
revoke all on function private.match_live_started(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.cancel_match(p_match_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_status text;
  v_kickoff_at timestamptz;
begin
  if not public.is_match_staff() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;
  if p_match_id is null then
    raise exception 'Match id is required' using errcode = '22023';
  end if;

  select
    m.status,
    coalesce(
      m.kickoff_at,
      ((m.match_date + m.match_time) at time zone 'Europe/Paris')
    )
  into v_status, v_kickoff_at
  from public.matches m
  where m.id = p_match_id
  for update;

  if not found then
    raise exception 'Match not found' using errcode = 'PT404';
  end if;
  if v_status <> 'a_venir' then
    raise exception 'Seul un match à venir peut être annulé.' using errcode = '22023';
  end if;
  if v_kickoff_at is null then
    raise exception 'Horaire du match introuvable : annulation refusée.' using errcode = '22023';
  end if;
  if private.match_live_started(p_match_id) then
    raise exception 'Le Live a démarré : le match ne peut plus être annulé.'
      using errcode = '22023';
  end if;

  update public.matches
  set status = 'annule',
      updated_at = now()
  where id = p_match_id
    and status = 'a_venir';

  return true;
end;
$function$;

CREATE OR REPLACE FUNCTION private.guard_match_lifecycle_write()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_lock_at timestamptz;
  v_identity_changed boolean := false;
  v_full_match_delete boolean := coalesce(
    current_setting('as_grinta.allow_match_delete', true),
    'off'
  ) = 'on';
begin
  v_lock_at := case
    when old.kickoff_at is null then null
    else private.match_prediction_closes_at(old.kickoff_at)
  end;

  if tg_op = 'DELETE' then
    if not v_full_match_delete then
      if old.status in ('termine', 'archive') then
        raise exception 'Un match passé ne peut pas être supprimé.' using errcode = '22023';
      end if;
      if v_lock_at is not null and now() >= v_lock_at then
        raise exception 'Le match est verrouillé depuis l’ouverture du Live.' using errcode = '22023';
      end if;
    end if;
    return old;
  end if;

  v_identity_changed :=
    new.season_id is distinct from old.season_id
    or new.opponent_id is distinct from old.opponent_id
    or new.match_date is distinct from old.match_date
    or new.match_time is distinct from old.match_time
    or new.kickoff_at is distinct from old.kickoff_at
    or new.location is distinct from old.location
    or new.planned_duration_minutes is distinct from old.planned_duration_minutes
    or new.address is distinct from old.address
    or new.match_type is distinct from old.match_type
    or new.jersey_note is distinct from old.jersey_note;

  if old.status in ('termine', 'archive') and v_identity_changed then
    raise exception 'Un match passé se corrige via le compte rendu, pas via la fiche match.' using errcode = '22023';
  end if;

  if old.status = 'a_venir' and v_lock_at is not null and now() >= v_lock_at and v_identity_changed then
    raise exception 'Le match est verrouillé depuis l’ouverture du Live.' using errcode = '22023';
  end if;

  if old.status = 'a_venir' and new.status = 'annule'
     and private.match_live_started(old.id) then
    raise exception 'Un match ne peut plus être annulé une fois le Live démarré.' using errcode = '22023';
  end if;

  if old.status in ('termine', 'archive') and new.status = 'annule' then
    raise exception 'Un match passé ne peut pas être annulé.' using errcode = '22023';
  end if;

  if old.status = 'a_venir'
     and new.status = 'termine'
     and old.match_type is distinct from 'entre_nous' then
    if old.kickoff_at is null
       or (
         now() < old.kickoff_at
           + make_interval(mins => coalesce(old.planned_duration_minutes, 90) + 15)
         and not exists (
           select 1
           from public.match_live_sessions live_session
           where live_session.match_id = old.id
             and live_session.state = 'finished'
         )
       ) then
      raise exception 'Le match ne peut pas être validé avant sa fin.' using errcode = '22023';
    end if;
  end if;

  return new;
end;
$function$;


drop index if exists public.matches_match_date_uidx;
create unique index matches_match_date_uidx
  on public.matches (club_id, match_date)
  where status <> 'annule';

alter table public.match_sport_goal_actions
  drop constraint match_sport_goal_actions_minute_check;
alter table public.match_sport_goal_actions
  add constraint match_sport_goal_actions_minute_check
  check (minute is null or (minute >= 0 and minute <= 130));

CREATE OR REPLACE FUNCTION private.match_live_report_goal_actions_json(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', null,
        'ordinal', projected.ordinal,
        'minute', projected.minute,
        'team_side', projected.team_side,
        'scorer_participant_id', projected.scorer_participant_id,
        'scorer_name', projected.scorer_name,
        'assist_participant_id', projected.assist_participant_id,
        'assist_kind', projected.assist_kind,
        'assist_name', projected.assist_name,
        'is_own_goal', projected.is_own_goal,
        'source', 'live',
        'source_live_event_id', projected.source_live_event_id
      ) order by projected.ordinal
    ),
    '[]'::jsonb
  )
  from (
    select
      (row_number() over (
        order by event.half, event.minute, event.created_at, event.id
      ) - 1)::integer as ordinal,
      least(greatest(event.minute, 0), 130)::smallint as minute,
      case when event.event_type = 'goal_them'
        then 'opponent' else 'as_grinta' end as team_side,
      case
        when event.event_type <> 'goal_us'
          or coalesce(event.is_opponent_own_goal, false) then null
        else event.scorer_participant_id
      end as scorer_participant_id,
      case
        when event.event_type <> 'goal_us'
          or coalesce(event.is_opponent_own_goal, false) then null
        when scorer_guest.id is not null then
          btrim(scorer_guest.first_name) || ' (Invité)'
        else coalesce(
          nullif(btrim(scorer_profile.surnom), ''),
          nullif(btrim(scorer_profile.first_name), ''),
          nullif(btrim(scorer_player.first_name), '')
        )
      end as scorer_name,
      case
        when event.event_type <> 'goal_us'
          or coalesce(event.is_opponent_own_goal, false)
          or event.scorer_participant_id is null then null
        else event.assist_participant_id
      end as assist_participant_id,
      case
        when event.event_type <> 'goal_us'
          or coalesce(event.is_opponent_own_goal, false) then 'none'
        when event.scorer_participant_id is null then 'unknown'
        when event.assist_participant_id is not null then 'player'
        -- Le Live ne distingue pas « aucune passe » de « passe oubliée ».
        else 'unknown'
      end as assist_kind,
      case
        when event.event_type <> 'goal_us'
          or coalesce(event.is_opponent_own_goal, false)
          or event.scorer_participant_id is null then null
        when assist_guest.id is not null then
          btrim(assist_guest.first_name) || ' (Invité)'
        else coalesce(
          nullif(btrim(assist_profile.surnom), ''),
          nullif(btrim(assist_profile.first_name), ''),
          nullif(btrim(assist_player.first_name), '')
        )
      end as assist_name,
      event.event_type = 'goal_us'
        and coalesce(event.is_opponent_own_goal, false) as is_own_goal,
      event.id as source_live_event_id
    from public.match_live_events event
    left join public.match_sport_participants scorer_p
      on scorer_p.id = event.scorer_participant_id
     and scorer_p.match_id = event.match_id
    left join public.season_players scorer_player
      on scorer_player.id = scorer_p.season_player_id
    left join public.profiles scorer_profile
      on scorer_profile.id = scorer_player.profile_id
    left join public.guest_players scorer_guest
      on scorer_guest.id = scorer_p.guest_player_id
    left join public.match_sport_participants assist_p
      on assist_p.id = event.assist_participant_id
     and assist_p.match_id = event.match_id
    left join public.season_players assist_player
      on assist_player.id = assist_p.season_player_id
    left join public.profiles assist_profile
      on assist_profile.id = assist_player.profile_id
    left join public.guest_players assist_guest
      on assist_guest.id = assist_p.guest_player_id
    where event.match_id = p_match_id
      and event.event_type in ('goal_us', 'goal_them')
  ) projected;
$function$;

CREATE OR REPLACE FUNCTION private.profile_match_exploits(p_profile_id uuid)
 RETURNS TABLE(rule text, match_id uuid, kickoff_at timestamp with time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with played as (
    -- Mêmes matchs que « matchs joués » dans les badges à barème : un match
    -- terminé où la personne a une ligne de statistiques, de présence ou
    -- d'homme du match.
    select m.id as match_id, sp.id as season_player_id
    from public.season_players sp
    join public.matches m
      on m.season_id = sp.season_id
     and m.status in ('termine', 'archive')
    where sp.profile_id = p_profile_id
      and (
        exists (
          select 1 from public.match_player_stats st
          where st.match_id = m.id and st.season_player_id = sp.id
        )
        or exists (
          select 1 from public.match_attendance att
          where att.match_id = m.id and att.season_player_id = sp.id
        )
        or exists (
          select 1 from public.match_man_of_match mv
          where mv.match_id = m.id and mv.season_player_id = sp.id
        )
      )
  ),
  complete_matches as (
    -- Matchs contre un adversaire dont les buts saisis correspondent
    -- exactement au score final.
    select m.id as match_id, m.score_as_grinta, m.score_adverse,
      coalesce(m.planned_duration_minutes, 90) as planned_duration_minutes
    from public.matches m
    where m.id in (select played.match_id from played)
      and m.match_type is distinct from 'entre_nous'
      and (
        select count(*) from public.match_sport_goal_actions ga
        where ga.match_id = m.id and ga.team_side = 'as_grinta'
      ) = m.score_as_grinta
      and (
        select count(*) from public.match_sport_goal_actions ga
        where ga.match_id = m.id and ga.team_side = 'opponent'
      ) = m.score_adverse
  ),
  scored_matches as (
    -- Matchs complets gagnés.
    select complete_matches.match_id, complete_matches.score_as_grinta,
      complete_matches.score_adverse, complete_matches.planned_duration_minutes
    from complete_matches
    where complete_matches.score_as_grinta > complete_matches.score_adverse
  ),
  timeline as (
    -- Écart en défaveur d'AS Grinta après chaque but, dans l'ordre des
    -- minutes (l'ordre du compte rendu départage une même minute).
    select ga.match_id, ga.minute,
      sum(case when ga.team_side = 'opponent' then 1 else -1 end) over (
        partition by ga.match_id
        order by ga.minute, ga.ordinal
        rows between unbounded preceding and current row
      ) as deficit
    from public.match_sport_goal_actions ga
    where ga.match_id in (select scored_matches.match_id from scored_matches)
  ),
  remontadas as (
    select timeline.match_id
    from timeline
    group by timeline.match_id
    having count(*) filter (where timeline.minute is null) = 0
       and max(timeline.deficit) >= 2
  ),
  grinta_goals as (
    select ga.match_id, ga.minute, ga.scorer_participant_id,
      row_number() over (
        partition by ga.match_id order by ga.minute, ga.ordinal
      ) as goal_rank,
      count(*) filter (where ga.minute is null) over (
        partition by ga.match_id
      ) as unknown_minutes
    from public.match_sport_goal_actions ga
    where ga.team_side = 'as_grinta'
      and ga.match_id in (select scored_matches.match_id from scored_matches)
  ),
  ordered_goals as (
    -- Tous les buts des matchs complets, dans l'ordre chronologique.
    select ga.match_id, ga.team_side, ga.scorer_participant_id,
      row_number() over (
        partition by ga.match_id order by ga.minute, ga.ordinal
      ) as goal_rank,
      count(*) over (partition by ga.match_id) as total_goals,
      count(*) filter (where ga.minute is null) over (
        partition by ga.match_id
      ) as unknown_minutes
    from public.match_sport_goal_actions ga
    where ga.match_id in (select complete_matches.match_id from complete_matches)
  ),
  team_sequence as (
    -- Matchs terminés d'AS Grinta hors matchs entre nous, numérotés dans
    -- l'ordre où ils ont été joués, toutes saisons confondues.
    select m.id as match_id,
      row_number() over (
        order by m.match_date, m.kickoff_at, m.id
      ) as seq
    from public.matches m
    where m.status in ('termine', 'archive')
      and m.match_type is distinct from 'entre_nous'
  ),
  scoring_seq as (
    select distinct team_sequence.seq, team_sequence.match_id
    from played
    join public.match_player_stats st
      on st.match_id = played.match_id
     and st.season_player_id = played.season_player_id
    join team_sequence on team_sequence.match_id = played.match_id
    where st.goals >= 1
  ),
  motm_seq as (
    select distinct team_sequence.seq, team_sequence.match_id
    from played
    join public.match_man_of_match mv
      on mv.match_id = played.match_id
     and mv.season_player_id = played.season_player_id
    join team_sequence on team_sequence.match_id = played.match_id
  ),
  half_goals as (
    -- Buts d'AS Grinta attribués à un joueur, avec leur mi-temps : celle que
    -- le Live a notée quand le but en vient et que sa minute n'a pas été
    -- corrigée depuis, sinon celle que donne la minute (jusqu'à la moitié du
    -- temps de jeu prévu : première mi-temps). Un but sans minute n'a pas de
    -- mi-temps connue et ne compte pas.
    select ga.match_id, ga.scorer_participant_id,
      coalesce(
        case
          when ga.minute = least(greatest(live_event.minute, 0), 130)
          then live_event.half
        end,
        case
          when ga.minute is null then null
          when ga.minute * 2 <= coalesce(m.planned_duration_minutes, 90) then 1
          else 2
        end
      ) as half
    from public.match_sport_goal_actions ga
    join public.matches m on m.id = ga.match_id
    left join public.match_live_events live_event
      on live_event.id = ga.source_live_event_id
    where ga.team_side = 'as_grinta'
      and not ga.is_own_goal
      and ga.scorer_participant_id is not null
      and ga.match_id in (select played.match_id from played)
  ),
  exploits as (
    select 'goal_and_assist'::text as rule, played.match_id
    from played
    join public.match_player_stats st
      on st.match_id = played.match_id
     and st.season_player_id = played.season_player_id
    where st.goals >= 1
      and st.assists >= 1

    union

    select 'remontada', played.match_id
    from played
    join remontadas on remontadas.match_id = played.match_id

    union

    select 'clutch', goal.match_id
    from grinta_goals goal
    join scored_matches sm on sm.match_id = goal.match_id
    join public.match_sport_participants participant
      on participant.id = goal.scorer_participant_id
    join played
      on played.match_id = goal.match_id
     and played.season_player_id = participant.season_player_id
    where goal.unknown_minutes = 0
      and goal.goal_rank = sm.score_adverse + 1
      and goal.minute >= sm.planned_duration_minutes - 5

    union

    -- Une-deux : il sert un coéquipier sur un but, ce coéquipier le sert
    -- sur un autre.
    select 'one_two', given.match_id
    from played
    join public.match_sport_participants me
      on me.match_id = played.match_id
     and me.season_player_id = played.season_player_id
    join public.match_sport_goal_actions given
      on given.match_id = played.match_id
     and given.assist_participant_id = me.id
    join public.match_sport_goal_actions received
      on received.match_id = given.match_id
     and received.scorer_participant_id = me.id
     and received.assist_participant_id = given.scorer_participant_id

    union

    -- La boucle est bouclée : premier et dernier buts du match.
    select 'first_and_last_goal', first_goal.match_id
    from ordered_goals first_goal
    join ordered_goals last_goal
      on last_goal.match_id = first_goal.match_id
     and last_goal.goal_rank = last_goal.total_goals
    join public.match_sport_participants participant
      on participant.id = first_goal.scorer_participant_id
    join played
      on played.match_id = first_goal.match_id
     and played.season_player_id = participant.season_player_id
    where first_goal.goal_rank = 1
      and first_goal.total_goals >= 2
      and first_goal.unknown_minutes = 0
      and first_goal.team_side = 'as_grinta'
      and last_goal.team_side = 'as_grinta'
      and last_goal.scorer_participant_id = first_goal.scorer_participant_id

    union

    -- Prêcher dans le désert : triplé et défaite.
    select 'hat_trick_in_defeat', played.match_id
    from played
    join public.match_player_stats st
      on st.match_id = played.match_id
     and st.season_player_id = played.season_player_id
    join public.matches m on m.id = played.match_id
    where st.goals >= 3
      and m.match_type is distinct from 'entre_nous'
      and m.score_as_grinta < m.score_adverse

    union

    -- Minimum syndical : victoire 1-0 et c'est lui qui a marqué.
    select 'lone_winning_goal', played.match_id
    from played
    join public.match_player_stats st
      on st.match_id = played.match_id
     and st.season_player_id = played.season_player_id
    join public.matches m on m.id = played.match_id
    where st.goals >= 1
      and m.match_type is distinct from 'entre_nous'
      and m.score_as_grinta = 1
      and m.score_adverse = 0

    union

    -- Rira bien qui rira le dernier : mené 0-1, seul but encaissé, victoire.
    select 'comeback_after_first_goal', played.match_id
    from played
    join scored_matches sm on sm.match_id = played.match_id
    join ordered_goals first_goal
      on first_goal.match_id = played.match_id
     and first_goal.goal_rank = 1
    where sm.score_adverse = 1
      and first_goal.team_side = 'opponent'
      and first_goal.unknown_minutes = 0

    union

    -- Jamais 2 sans 3 : il marque trois matchs de suite.
    select 'three_match_scoring_streak', streak3.match_id
    from scoring_seq streak1
    join scoring_seq streak2 on streak2.seq = streak1.seq + 1
    join scoring_seq streak3 on streak3.seq = streak1.seq + 2

    union

    -- Doublé HDM : homme du match deux matchs de suite.
    select 'back_to_back_motm', motm2.match_id
    from motm_seq motm1
    join motm_seq motm2 on motm2.seq = motm1.seq + 1

    union

    -- Triplé Chrono : trois buts ou plus dans la même mi-temps.
    select 'hat_trick_in_half', half_goal.match_id
    from half_goals half_goal
    join public.match_sport_participants participant
      on participant.id = half_goal.scorer_participant_id
    join played
      on played.match_id = half_goal.match_id
     and played.season_player_id = participant.season_player_id
    where half_goal.half is not null
    group by half_goal.match_id, half_goal.scorer_participant_id,
      half_goal.half
    having count(*) >= 3
  )
  select exploits.rule, exploits.match_id, m.kickoff_at
  from exploits
  join public.matches m on m.id = exploits.match_id;
$function$;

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
