-- Récap de l'année : cinq écarts avec la règle « tous les matchs, archive
-- comprise, sauf les matchs entre nous ; recalculé tout seul si un match
-- change ».
--
-- 1. Il ne s'ouvrait que si un match avait été joué dans l'application : un
--    club arrivé en décembre avec ses matchs d'automne n'avait aucun récap.
-- 2. Il ne se recalculait que lorsque la fiche d'un match était modifiée :
--    un match passé ajouté ou retiré, l'Homme du match élu le lendemain, ou un
--    joueur relié à son compte après coup n'y entraient jamais.
-- 3. Le pourcentage de présence comptait les matchs entre nous.
-- 4. « Toujours à la recherche du premier » s'affichait à un joueur qui avait
--    marqué les années précédentes, dans l'archive.
-- 5. Le délai de réponse partait toujours de J-6 à midi, même quand le club
--    règle une autre ouverture, ou quand le match est créé la veille : six
--    jours de retard pour une réponse donnée dans l'heure.
--
-- La cérémonie suit la même règle : un joueur relié à ses matchs après
-- l'ouverture du vote ne pouvait pas voter.

create or replace function private.year_wrapped_open_year()
 returns table(year integer, opens_at timestamptz)
 language sql
 stable security definer
 set search_path to ''
as $function$
  with candidates as (
    select y as year
    from generate_series(
      extract(year from now() at time zone 'Europe/Paris')::integer - 1,
      extract(year from now() at time zone 'Europe/Paris')::integer
    ) as y
    where y >= 2026
  ),
  finished as (
    select
      extract(year from match.kickoff_at at time zone 'Europe/Paris')::integer
        as year,
      coalesce(match.result_validated_at, match.updated_at) as known_at
    from public.matches match
    where match.status in ('termine', 'archive')
      and match.match_type <> 'entre_nous'
    union all
    select extract(year from history.match_date)::integer, null::timestamptz
    from public.historical_match_scores history
    where coalesce(history.match_type, '') <> 'entre_nous'
  )
  select candidates.year, least(max(finished.known_at), now())
  from candidates
  join finished on finished.year = candidates.year
  where coalesce(private.club_rule('year_wrapped_open_now'), 0) = 1
  group by candidates.year
  order by candidates.year desc
  limit 1;
$function$;

-- Empreinte de tout ce que le récap raconte. Elle change dès qu'un match, un
-- Homme du match, un badge ou l'identité d'un joueur change.
alter table public.year_wrapped add column source_key text;

create function private.year_wrapped_source_key(p_year integer)
 returns text
 language sql
 stable security definer
 set search_path to ''
as $function$
  with app as (
    select match.id, match.updated_at
    from public.matches match
    where match.kickoff_at >= make_timestamptz(p_year, 1, 1, 0, 0, 0, 'Europe/Paris')
      and match.kickoff_at < make_timestamptz(p_year + 1, 1, 1, 0, 0, 0, 'Europe/Paris')
      and match.status in ('termine', 'archive')
  ),
  past as (
    select history.*
    from public.historical_match_scores history
    where history.match_date >= make_date(p_year, 1, 1)
      and history.match_date < make_date(p_year + 1, 1, 1)
  )
  select md5(concat_ws(
    '|',
    (select string_agg(
       concat_ws(':', app.id, extract(epoch from app.updated_at)), ',' order by app.id)
     from app),
    (select string_agg(
       concat_ws(':', motm.match_id, motm.season_player_id), ','
       order by motm.match_id, motm.season_player_id)
     from public.match_man_of_match motm
     join app on app.id = motm.match_id),
    (select string_agg(to_jsonb(past)::text, ',' order by past.id) from past),
    (select string_agg(
       (to_jsonb(played) - 'created_at')::text, ','
       order by played.match_id, played.player_id)
     from public.historical_match_players played
     join past on past.id = played.match_id),
    (select string_agg(
       concat_ws(':', account.id, account.player_id, account.first_name,
         account.last_name, account.surnom, account.photo_url,
         account.is_test_account), ',' order by account.id)
     from public.profiles account),
    (select string_agg(to_jsonb(squad)::text, ',' order by squad.id)
     from public.season_players squad),
    (select concat_ws(':', count(*), extract(epoch from max(award.awarded_at)))
     from public.profile_badges award
     where award.awarded_at >= make_timestamptz(p_year, 1, 1, 0, 0, 0, 'Europe/Paris')
       and award.awarded_at < make_timestamptz(p_year + 1, 1, 1, 0, 0, 0, 'Europe/Paris'))
  ));
$function$;

alter function private.year_wrapped_source_key(integer) owner to club_scope;
revoke execute on function private.year_wrapped_source_key(integer)
  from public, anon, authenticated;

-- Recalcule seulement si l'empreinte a changé.
create function private.refresh_year_wrapped(p_year integer)
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_key text := private.year_wrapped_source_key(p_year);
  v_done integer;
begin
  if exists (
    select 1 from public.year_wrapped wrapped
    where wrapped.year = p_year and wrapped.source_key = v_key
  ) then
    return 0;
  end if;
  v_done := private.build_year_wrapped(p_year);
  perform private.build_year_wrapped_xi(p_year);
  update public.year_wrapped set source_key = v_key where year = p_year;
  return v_done;
end;
$function$;

alter function private.refresh_year_wrapped(integer) owner to club_scope;
revoke execute on function private.refresh_year_wrapped(integer)
  from public, anon, authenticated;

-- Le délai part du moment où le joueur a vraiment pu répondre : l'ouverture
-- réelle du match, ou son arrivée dans l'effectif si elle est plus tardive.
do $$
declare
  v_def text := pg_get_functiondef('private.build_year_wrapped(integer)'::regprocedure);
  v_new text;
begin
  v_new := replace(v_def, $old$
        participant.availability_updated_at
        - (
          (
            ((season_matches.kickoff_at at time zone 'Europe/Paris')::date
              - 6)
            + time '12:00'
          ) at time zone 'Europe/Paris'
        )
      )) / 3600.0 as hours
    from public.match_sport_participants participant
    join season_matches on season_matches.id = participant.match_id
$old$, $new$
        participant.availability_updated_at
        - greatest(
          coalesce(
            workflow.availability_opened_at,
            private.match_features_open_at(season_matches.kickoff_at)
          ),
          participant.created_at
        )
      )) / 3600.0 as hours
    from public.match_sport_participants participant
    join season_matches on season_matches.id = participant.match_id
    left join public.match_sport_workflows workflow
      on workflow.match_id = participant.match_id
$new$);
  v_new := replace(v_new, $old$
  -- Réactivité : délai entre l'ouverture des disponibilités, J-6 à midi
  -- heure de Paris, et la réponse du joueur.
$old$, $new$
  -- Réactivité : délai entre l'ouverture réelle des disponibilités et la
  -- réponse du joueur.
$new$);
  if v_new = v_def
     or position('workflow.availability_opened_at' in v_new) = 0
     or position('J-6' in v_new) > 0 then
    raise exception 'build_year_wrapped : délai de réponse introuvable';
  end if;
  execute v_new;
end;
$$;

CREATE OR REPLACE FUNCTION private.process_year_wrapped()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_year integer;
  v_done integer := 0;
begin
  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    -- Récap fermé : la cérémonie, elle, suit son propre interrupteur.
    perform private.process_year_ceremony(private.year_ceremony_year());
    return 0;
  end if;

  v_done := private.refresh_year_wrapped(v_year);

  perform private.notify_year_wrapped_ready(v_year);
  perform private.process_year_ceremony(private.year_ceremony_year());
  return v_done;
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_my_season_wrapped()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_year integer;
  v_result jsonb;
  v_start timestamptz;
  v_end timestamptz;
  v_club_matches integer;
  v_goals_before integer;
  v_app_matches integer;
  v_lineups integer;
begin
  if not public.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;

  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    return null;
  end if;

  v_start := make_timestamptz(v_year, 1, 1, 0, 0, 0, 'Europe/Paris');
  v_end := make_timestamptz(v_year + 1, 1, 1, 0, 0, 0, 'Europe/Paris');

  -- Matchs du club dans l'année, archive comprise (comme le calcul du récap) :
  -- sert au pourcentage de présence. Hors matchs entre nous et hors matchs
  -- déjà présents dans l'application le même jour.
  select (
    (select count(*)
     from public.matches match
     where match.kickoff_at >= v_start
       and match.kickoff_at < v_end
       and match.status in ('termine', 'archive')
       and match.match_type <> 'entre_nous')
    +
    (select count(*)
     from public.historical_match_scores history
     where ((history.match_date + coalesce(history.match_time, time '12:00'))
             at time zone 'Europe/Paris') >= v_start
       and ((history.match_date + coalesce(history.match_time, time '12:00'))
             at time zone 'Europe/Paris') < v_end
       and coalesce(history.match_type, '') <> 'entre_nous'
       and not exists (
         select 1
         from public.matches app_match
         where app_match.status in ('termine', 'archive')
           and (app_match.kickoff_at at time zone 'Europe/Paris')::date
             = history.match_date
       ))
  )::integer into v_club_matches;

  -- Ce que le club connaît de son année : sans match suivi dans l'application,
  -- personne n'a pu répondre présent ; sans composition, personne n'a de poste.
  select count(*)::integer into v_app_matches
  from public.matches match
  where match.kickoff_at >= v_start
    and match.kickoff_at < v_end
    and match.status in ('termine', 'archive')
    and match.match_type <> 'entre_nous';

  select (
    (select count(distinct entry.match_id)
     from public.match_composition_entries entry
     join public.matches match on match.id = entry.match_id
     where match.kickoff_at >= v_start
       and match.kickoff_at < v_end
       and match.status in ('termine', 'archive')
       and match.match_type <> 'entre_nous'
       and entry.zone = 'field'::public.sport_composition_zone)
    +
    (select count(distinct history_player.match_id)
     from public.historical_match_players history_player
     join public.historical_match_scores history
       on history.id = history_player.match_id
     where history.match_date >= make_date(v_year, 1, 1)
       and history.match_date < make_date(v_year + 1, 1, 1)
       and coalesce(history.match_type, '') <> 'entre_nous'
       and history_player.is_starter)
  )::integer into v_lineups;

  -- Buts marqués avant l'année, archive comprise : un joueur à zéro cette
  -- année peut en avoir marqué les années précédentes.
  select (
    (select coalesce(sum(stat.goals), 0)
     from public.match_player_stats stat
     join public.matches match on match.id = stat.match_id
     join public.season_players season_player
       on season_player.id = stat.season_player_id
     where season_player.profile_id = private.uid()
       and match.kickoff_at < v_start
       and match.status in ('termine', 'archive')
       and match.match_type <> 'entre_nous')
    +
    (select coalesce(sum(history_player.goals), 0)
     from public.profiles me
     join public.historical_match_players history_player
       on history_player.player_id = me.player_id
     join public.historical_match_scores history
       on history.id = history_player.match_id
     where me.id = private.uid()
       and history.match_date < make_date(v_year, 1, 1)
       and coalesce(history.match_type, '') <> 'entre_nous'
       and not exists (
         select 1
         from public.matches app_match
         where app_match.status in ('termine', 'archive')
           and (app_match.kickoff_at at time zone 'Europe/Paris')::date
             = history.match_date
       ))
  )::integer into v_goals_before;

  select jsonb_build_object(
    'season_name', v_year::text,
    'club_matches', v_club_matches,
    'goals_before', v_goals_before,
    'app_matches', v_app_matches,
    'lineups', v_lineups,
    'roster_size', wrapped.roster_size,
    'computed_at', wrapped.computed_at,
    'matches_played', wrapped.matches_played,
    'matches_played_rank', wrapped.matches_played_rank,
    'wins', wrapped.wins,
    'draws', wrapped.draws,
    'losses', wrapped.losses,
    'win_pct', wrapped.win_pct,
    'win_pct_rank', wrapped.win_pct_rank,
    'win_pct_pool', wrapped.win_pct_pool,
    'avg_response_hours', wrapped.avg_response_hours,
    'avg_response_rank', wrapped.avg_response_rank,
    'avg_response_pool', wrapped.avg_response_pool,
    'goals', wrapped.goals,
    'goals_rank', wrapped.goals_rank,
    'motm', wrapped.motm,
    'motm_rank', wrapped.motm_rank,
    'clean_matches', wrapped.clean_matches,
    'clean_matches_rank', wrapped.clean_matches_rank,
    'versatility', wrapped.versatility,
    'versatility_rank', wrapped.versatility_rank,
    'top_position', wrapped.top_position,
    'position_shares', wrapped.position_shares,
    'badges', wrapped.badges,
    'badge_count', wrapped.badge_count,
    'assists', wrapped.assists,
    'assists_rank', wrapped.assists_rank,
    'pred_played', wrapped.pred_played,
    'pred_good', wrapped.pred_good,
    'pred_exact', wrapped.pred_exact,
    'longest_streak', wrapped.longest_streak,
    'streak_rank', wrapped.streak_rank,
    'duo_name', wrapped.duo_name,
    'duo_photo', wrapped.duo_photo,
    'duo_matches', wrapped.duo_matches,
    'duo_wins', wrapped.duo_wins,
    'voted_name', voted.voted_name,
    'voted_photo', voted.voted_photo,
    'voted_count', voted.voted_count,
    'fan_name', voted.fan_name,
    'fan_photo', voted.fan_photo,
    'fan_count', voted.fan_count,
    'vote_matches', (
      select count(distinct vote.match_id)::integer
      from public.match_sport_motm_votes vote
      join public.matches match on match.id = vote.match_id
      where match.kickoff_at >= v_start
        and match.kickoff_at < v_end
        and match.status in ('termine', 'archive')
        and match.match_type <> 'entre_nous'
    )
  )
  into v_result
  from public.year_wrapped wrapped
  left join public.year_wrapped_vote voted
    on voted.year = wrapped.year and voted.profile_id = wrapped.profile_id
  where wrapped.year = v_year
    and wrapped.profile_id = private.uid();

  return v_result;
end;
$function$;

CREATE OR REPLACE FUNCTION private.process_year_ceremony(p_year integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_ids uuid[];
  v_phase text;
begin
  if p_year is null or private.year_ceremony_year() is distinct from p_year then
    return;
  end if;
  -- La cérémonie est indépendante du récap : mêmes chiffres, tenus à jour, pour
  -- qu'un joueur relié à ses matchs après l'ouverture puisse voter lui aussi.
  perform private.refresh_year_wrapped(p_year);
  if not exists (select 1 from public.year_wrapped w where w.year = p_year) then
    return;
  end if;

  insert into public.year_ceremony (year) values (p_year)
  on conflict (club_id, year) do nothing;

  select phase.phase into v_phase from private.year_ceremony_phase(p_year) phase;

  select coalesce(array_agg(cand.profile_id), '{}'::uuid[]) into v_ids
  from private.year_ceremony_candidates(p_year, 'revelation') cand;

  -- Ouverture du vote : une seule annonce.
  if v_phase = 'voting' and (
    select c.open_notified_at is null from public.year_ceremony c where c.year = p_year
  ) then
    update public.year_ceremony set open_notified_at = now() where year = p_year;
    perform private.year_ceremony_push(
      v_ids,
      'La cérémonie ' || p_year || ' est ouverte 🏆',
      'Vote pour les nominés de chaque catégorie !');
  end if;

  -- Résultats : une seule annonce.
  if v_phase = 'closed' and (
    select c.results_notified_at is null from public.year_ceremony c where c.year = p_year
  ) then
    update public.year_ceremony set results_notified_at = now() where year = p_year;
    perform private.year_ceremony_push(
      v_ids,
      'Les résultats de la cérémonie sont là 🏆',
      'Viens découvrir les gagnants !');
  end if;
end;
$function$;

CREATE OR REPLACE FUNCTION public.cast_year_ceremony_vote(p_category text, p_candidate uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_year integer;
  v_uid uuid := private.uid();
  v_phase text;
begin
  if not public.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  v_year := private.year_ceremony_year();
  select phase.phase into v_phase from private.year_ceremony_phase(v_year) phase;
  if v_phase is distinct from 'voting' then
    raise exception 'Le vote est terminé.' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.year_wrapped w
    where w.year = v_year and w.profile_id = v_uid
  ) and not exists (
    select 1 from public.season_players sp
    where sp.profile_id = v_uid and sp.is_coach and sp.is_active
  ) then
    raise exception 'Seuls les joueurs ayant joué en % peuvent voter.', v_year
      using errcode = '42501';
  end if;
  if p_candidate = v_uid then
    raise exception 'Tu ne peux pas voter pour toi.' using errcode = '22023';
  end if;
  if not exists (
    select 1 from private.year_ceremony_nominees(v_year, p_category) cand
    where cand.profile_id = p_candidate
  ) then
    raise exception 'Ce joueur n’est pas nominé dans cette catégorie.'
      using errcode = '22023';
  end if;

  insert into public.year_ceremony_votes (year, category, voter_profile_id, candidate_profile_id)
  values (v_year, p_category, v_uid, p_candidate)
  on conflict (club_id, year, category, voter_profile_id)
  do update set candidate_profile_id = excluded.candidate_profile_id,
                voted_at = now();
  return jsonb_build_object('ok', true);
end;
$function$;
