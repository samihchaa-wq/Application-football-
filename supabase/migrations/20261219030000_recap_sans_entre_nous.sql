-- Récap de l'année : les matchs « entre nous » ne comptent pas (ni leurs votes
-- Homme du match), qu'ils viennent de l'application ou de l'archive.

create or replace function private.build_year_wrapped(p_year integer)
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_rows integer := 0;
  v_min_ranked constant integer := 8;
  v_start timestamptz := make_timestamptz(p_year, 1, 1, 0, 0, 0, 'Europe/Paris');
  v_end timestamptz := make_timestamptz(p_year + 1, 1, 1, 0, 0, 0, 'Europe/Paris');
begin
  if p_year < 2026 then
    return 0;
  end if;

  delete from public.year_wrapped where year = p_year;

  with season_matches as (
    select
      match.id,
      match.kickoff_at,
      match.score_as_grinta,
      match.score_adverse
    from public.matches match
    where match.kickoff_at >= v_start
      and match.kickoff_at < v_end
      and match.status in ('termine', 'archive')
    and match.match_type <> 'entre_nous'
    union all
    -- Les matchs de l'archive du club (avant l'application), sauf les matchs
    -- entre nous et ceux déjà présents dans l'application le même jour.
    select
      history.id,
      ((history.match_date + coalesce(history.match_time, time '12:00'))
        at time zone 'Europe/Paris'),
      history.score_as_grinta::integer,
      history.score_adverse::integer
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
      )
  ),
  sp_map as (
    select season_player.id as sp_id, season_player.profile_id,
           season_player.first_name, season_player.last_name,
           season_player.joined_at, season_player.photo_url
    from public.season_players season_player
    join public.profiles profile on profile.id = season_player.profile_id
    where coalesce(profile.is_test_account, false) = false
    union all
    -- Identité d'archive : un joueur de l'archive se rattache à son compte par
    -- son identité canonique (player_id).
    select
      account.player_id,
      account.id,
      coalesce(nullif(btrim(account.surnom), ''), account.first_name, ''),
      account.last_name,
      timestamptz 'epoch',
      account.photo_url
    from public.profiles account
    where account.player_id is not null
      and coalesce(account.is_test_account, false) = false
  ),
  roster as (
    select distinct sp_map.profile_id from sp_map
  ),
  -- Même définition de « présent » que l'écran Statistiques.
  presence as (
    select
      sp_map.profile_id,
      season_matches.score_as_grinta,
      season_matches.score_adverse
    from season_matches
    join (
      select match_id, season_player_id from public.match_attendance
      union
      select match_id, season_player_id from public.match_player_stats
      union
      select match_id, season_player_id from public.match_man_of_match
      union
      select history_player.match_id, history_player.player_id
      from public.historical_match_players history_player
      where history_player.is_present
    ) present on present.match_id = season_matches.id
    join sp_map on sp_map.sp_id = present.season_player_id
  ),
  results as (
    select
      presence.profile_id,
      count(*)::integer as matches_played,
      count(*) filter (
        where presence.score_as_grinta > presence.score_adverse
      )::integer as wins,
      count(*) filter (
        where presence.score_as_grinta = presence.score_adverse
      )::integer as draws,
      count(*) filter (
        where presence.score_as_grinta < presence.score_adverse
      )::integer as losses,
      count(*) filter (where presence.score_adverse = 0)::integer
        as clean_matches
    from presence
    group by presence.profile_id
  ),
  scored as (
    select goal_rows.profile_id, coalesce(sum(goal_rows.goals), 0)::integer as goals
    from (
      select sp_map.profile_id, stat.goals
      from public.match_player_stats stat
      join season_matches on season_matches.id = stat.match_id
      join sp_map on sp_map.sp_id = stat.season_player_id
      union all
      select sp_map.profile_id, history_player.goals
      from public.historical_match_players history_player
      join season_matches on season_matches.id = history_player.match_id
      join sp_map on sp_map.sp_id = history_player.player_id
    ) goal_rows
    group by goal_rows.profile_id
  ),
  elected as (
    select
      motm_rows.profile_id,
      count(distinct motm_rows.match_id)::integer as motm
    from (
      select sp_map.profile_id, vote.match_id
      from public.match_man_of_match vote
      join season_matches on season_matches.id = vote.match_id
      join sp_map on sp_map.sp_id = vote.season_player_id
      union all
      select sp_map.profile_id, history_player.match_id
      from public.historical_match_players history_player
      join season_matches on season_matches.id = history_player.match_id
      join sp_map on sp_map.sp_id = history_player.player_id
      where history_player.is_motm
    ) motm_rows
    group by motm_rows.profile_id
  ),
  -- Les 22 emplacements de la feuille de match, regroupés dans le même
  -- vocabulaire de postes que l'archive du club.
  slots(family, sx, sy) as (
    values
      ('Gardien',           0.50, 0.85),
      ('Arrière latéral',   0.10, 0.65),
      ('Arrière latéral',   0.90, 0.65),
      ('Défenseur central', 0.32, 0.70),
      ('Défenseur central', 0.50, 0.72),
      ('Défenseur central', 0.68, 0.70),
      ('Milieu défensif',   0.30, 0.50),
      ('Milieu défensif',   0.50, 0.53),
      ('Milieu défensif',   0.70, 0.50),
      ('Milieu',            0.10, 0.38),
      ('Milieu',            0.34, 0.38),
      ('Milieu',            0.50, 0.40),
      ('Milieu',            0.66, 0.38),
      ('Milieu',            0.90, 0.38),
      ('Milieu offensif',   0.32, 0.25),
      ('Milieu offensif',   0.50, 0.27),
      ('Milieu offensif',   0.68, 0.25),
      ('Ailier',            0.12, 0.22),
      ('Ailier',            0.88, 0.22),
      ('Attaquant',         0.35, 0.10),
      ('Attaquant',         0.50, 0.08),
      ('Attaquant',         0.65, 0.10)
  ),
  field_entries as (
    select sp_map.profile_id, entry.x, entry.y
    from public.match_composition_entries entry
    join season_matches on season_matches.id = entry.match_id
    join public.match_sport_participants participant
      on participant.id = entry.participant_id
    join sp_map on sp_map.sp_id = participant.season_player_id
    where entry.zone = 'field'::public.sport_composition_zone
      and entry.x is not null
      and entry.y is not null
    union all
    select
      sp_map.profile_id,
      round(least(greatest(history_player.x_pct, 0), 100) / 100.0, 6)::double precision,
      round(least(greatest(history_player.y_pct, 0), 100) / 100.0, 6)::double precision
    from public.historical_match_players history_player
    join season_matches on season_matches.id = history_player.match_id
    join sp_map on sp_map.sp_id = history_player.player_id
    where history_player.is_starter
      and history_player.x_pct is not null
      and history_player.y_pct is not null
  ),
  placed as (
    select field_entries.profile_id, nearest.family
    from field_entries
    cross join lateral (
      select slots.family
      from slots
      order by
        (slots.sx - field_entries.x) ^ 2
        + (slots.sy - field_entries.y) ^ 2
      limit 1
    ) nearest
  ),
  position_counts as (
    select profile_id, family, count(*)::integer as played
    from placed
    group by profile_id, family
  ),
  versatility as (
    select profile_id, count(*)::integer as versatility
    from position_counts
    group by profile_id
  ),
  -- Part de titularisations à chaque poste, du plus joué au moins joué.
  -- Les parts totalisent exactement cent : chacune est arrondie à l'entier
  -- inférieur, puis les unités restantes vont aux postes dont la décimale
  -- supprimée est la plus grande.
  position_totals as (
    select profile_id, sum(played)::numeric as total
    from position_counts
    group by profile_id
  ),
  position_exact as (
    select
      position_counts.profile_id,
      position_counts.family,
      position_counts.played,
      floor(100.0 * position_counts.played / position_totals.total)::integer
        as floor_share,
      100.0 * position_counts.played / position_totals.total
        - floor(100.0 * position_counts.played / position_totals.total)
        as remainder
    from position_counts
    join position_totals
      on position_totals.profile_id = position_counts.profile_id
  ),
  position_adjusted as (
    select
      position_exact.profile_id,
      position_exact.family,
      position_exact.played,
      position_exact.floor_share
        + case
            when row_number() over (
              partition by position_exact.profile_id
              order by
                position_exact.remainder desc,
                position_exact.played desc,
                position_exact.family
            ) <= 100 - sum(position_exact.floor_share) over (
              partition by position_exact.profile_id
            )
            then 1
            else 0
          end as share
    from position_exact
  ),
  position_shares as (
    select
      position_adjusted.profile_id,
      jsonb_agg(
        jsonb_build_object(
          'position', position_adjusted.family,
          'share', position_adjusted.share
        )
        order by position_adjusted.played desc, position_adjusted.family
      ) as shares
    from position_adjusted
    group by position_adjusted.profile_id
  ),
  favourite_position as (
    select distinct on (profile_id) profile_id, family
    from position_counts
    order by profile_id, played desc, family
  ),
  -- Réactivité : délai entre l'ouverture des disponibilités, J-6 à midi
  -- heure de Paris, et la réponse du joueur.
  responses as (
    select
      sp_map.profile_id,
      extract(epoch from (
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
    join sp_map on sp_map.sp_id = participant.season_player_id
    where participant.availability_updated_at is not null
      and participant.availability_status in (
        'available'::public.sport_availability_status,
        'absent'::public.sport_availability_status
      )
  ),
  response_stats as (
    select
      profile_id,
      count(*)::integer as answered,
      avg(greatest(hours, 0))::numeric(8,2) as avg_response_hours
    from responses
    group by profile_id
  ),
  season_window as (
    select v_start as debut, v_end as fin
  ),
  pres_m as (
    select distinct season_matches.id as match_id, sp_map.profile_id
    from season_matches
    join (
      select match_id, season_player_id from public.match_attendance
      union
      select match_id, season_player_id from public.match_player_stats
      union
      select match_id, season_player_id from public.match_man_of_match
      union
      select history_player.match_id, history_player.player_id
      from public.historical_match_players history_player
      where history_player.is_present
    ) present on present.match_id = season_matches.id
    join sp_map on sp_map.sp_id = present.season_player_id
  ),
  passes as (
    select
      sp_map.profile_id,
      coalesce(sum(stat.assists), 0)::integer as assists
    from public.match_player_stats stat
    join season_matches on season_matches.id = stat.match_id
    join sp_map on sp_map.sp_id = stat.season_player_id
    group by sp_map.profile_id
  ),
  pred_stats as (
    select
      pred.profile_id,
      count(*)::integer as played,
      count(*) filter (
        where sign(pred.predicted_score_as_grinta - pred.predicted_score_adverse)
            = sign(season_matches.score_as_grinta - season_matches.score_adverse)
      )::integer as good,
      count(*) filter (
        where pred.predicted_score_as_grinta = season_matches.score_as_grinta
          and pred.predicted_score_adverse = season_matches.score_adverse
      )::integer as exact
    from public.match_predictions pred
    join season_matches on season_matches.id = pred.match_id
    where pred.is_filled
    group by pred.profile_id
  ),
  match_order as (
    select season_matches.id,
           row_number() over (order by season_matches.kickoff_at, season_matches.id) as n
    from season_matches
  ),
  streak_runs as (
    select run.profile_id, count(*)::integer as len
    from (
      select
        pres_m.profile_id,
        match_order.n
          - row_number() over (partition by pres_m.profile_id order by match_order.n) as grp
      from pres_m
      join match_order on match_order.id = pres_m.match_id
    ) run
    group by run.profile_id, run.grp
  ),
  streak as (
    select profile_id, max(len)::integer as longest
    from streak_runs
    group by profile_id
  ),
  duo_pairs as (
    select
      a.profile_id,
      b.profile_id as mate_id,
      count(*)::integer as together,
      count(*) filter (
        where season_matches.score_as_grinta > season_matches.score_adverse
      )::integer as won
    from pres_m a
    join pres_m b on b.match_id = a.match_id and b.profile_id <> a.profile_id
    join season_matches on season_matches.id = a.match_id
    group by a.profile_id, b.profile_id
    having count(*) >= 3
  ),
  duo_best as (
    select distinct on (profile_id) profile_id, mate_id, together, won
    from duo_pairs
    order by profile_id, won desc, together desc, mate_id
  ),
  mate_names as (
    select distinct on (sp_map.profile_id)
      sp_map.profile_id,
      sp_map.first_name
        || case when coalesce(btrim(sp_map.last_name), '') = '' then ''
                else ' ' || upper(left(btrim(sp_map.last_name), 1)) || '.' end as name,
      sp_map.photo_url as photo
    from sp_map
    order by sp_map.profile_id, sp_map.joined_at desc
  ),
  earned_badges as (
    select
      roster.profile_id,
      jsonb_agg(
        jsonb_build_object(
          'code', badge.code,
          'name', badge.name,
          'emoji', badge.emoji
        )
        order by award.awarded_at, badge.sort_order, badge.code
      ) as liste,
      count(*)::integer as total
    from roster
    join public.profile_badges award
      on award.profile_id = roster.profile_id
    join public.badges badge on badge.id = award.badge_id
    cross join season_window
    where award.awarded_at >= season_window.debut
      and (season_window.fin is null or award.awarded_at < season_window.fin)
    group by roster.profile_id
  ),
  base as (
    select
      roster.profile_id,
      coalesce(results.matches_played, 0) as matches_played,
      coalesce(results.wins, 0) as wins,
      coalesce(results.draws, 0) as draws,
      coalesce(results.losses, 0) as losses,
      coalesce(results.clean_matches, 0) as clean_matches,
      coalesce(scored.goals, 0) as goals,
      coalesce(elected.motm, 0) as motm,
      coalesce(versatility.versatility, 0) as versatility,
      favourite_position.family as top_position,
      coalesce(position_shares.shares, '[]'::jsonb) as position_shares,
      coalesce(earned_badges.liste, '[]'::jsonb) as badges,
      coalesce(earned_badges.total, 0) as badge_count,
      coalesce(passes.assists, 0) as assists,
      coalesce(pred_stats.played, 0) as pred_played,
      coalesce(pred_stats.good, 0) as pred_good,
      coalesce(pred_stats.exact, 0) as pred_exact,
      coalesce(streak.longest, 0) as longest_streak,
      duo_mate.name as duo_name,
      duo_mate.photo as duo_photo,
      duo_best.together as duo_matches,
      duo_best.won as duo_wins,
      coalesce(response_stats.answered, 0) as answered,
      response_stats.avg_response_hours
    from roster
    left join results
      on results.profile_id = roster.profile_id
    left join scored
      on scored.profile_id = roster.profile_id
    left join elected
      on elected.profile_id = roster.profile_id
    left join versatility
      on versatility.profile_id = roster.profile_id
    left join favourite_position
      on favourite_position.profile_id = roster.profile_id
    left join position_shares
      on position_shares.profile_id = roster.profile_id
    left join earned_badges
      on earned_badges.profile_id = roster.profile_id
    left join response_stats
      on response_stats.profile_id = roster.profile_id
    left join passes on passes.profile_id = roster.profile_id
    left join pred_stats on pred_stats.profile_id = roster.profile_id
    left join streak on streak.profile_id = roster.profile_id
    left join duo_best on duo_best.profile_id = roster.profile_id
    left join mate_names duo_mate on duo_mate.profile_id = duo_best.mate_id
  ),
  -- Un joueur sans aucun match joué n'a pas de bilan.
  pool as (
    select
      base.*,
      round(100.0 * base.wins / base.matches_played, 2) as win_pct,
      (base.matches_played >= v_min_ranked) as ranks_on_average,
      (base.answered >= v_min_ranked) as ranks_on_response
    from base
    where base.matches_played > 0
  ),
  ranked as (
    select
      pool.*,
      count(*) over ()::integer as roster_size,
      rank() over (order by pool.matches_played desc)::integer
        as matches_played_rank,
      rank() over (order by pool.goals desc)::integer as goals_rank,
      rank() over (order by pool.motm desc)::integer as motm_rank,
      rank() over (order by pool.clean_matches desc)::integer
        as clean_matches_rank,
      rank() over (order by pool.versatility desc)::integer
        as versatility_rank,
      rank() over (order by pool.assists desc)::integer as assists_rank,
      rank() over (order by pool.longest_streak desc)::integer as streak_rank,
      rank() over (
        partition by pool.ranks_on_average order by pool.win_pct desc
      )::integer as win_pct_rank_raw,
      count(*) over (partition by pool.ranks_on_average)::integer
        as win_pct_pool_raw,
      rank() over (
        partition by pool.ranks_on_response
        order by pool.avg_response_hours asc
      )::integer as avg_response_rank_raw,
      count(*) over (partition by pool.ranks_on_response)::integer
        as avg_response_pool_raw
    from pool
  )
  insert into public.year_wrapped (
    year, profile_id, computed_at, roster_size,
    matches_played, matches_played_rank,
    wins, draws, losses,
    win_pct, win_pct_rank, win_pct_pool,
    avg_response_hours, avg_response_rank, avg_response_pool,
    goals, goals_rank,
    motm, motm_rank,
    clean_matches, clean_matches_rank,
    versatility, versatility_rank,
    top_position,
    position_shares,
    badges,
    badge_count,
    assists, assists_rank,
    pred_played, pred_good, pred_exact,
    longest_streak, streak_rank,
    duo_name, duo_photo, duo_matches, duo_wins
  )
  select
    p_year,
    ranked.profile_id,
    now(),
    ranked.roster_size,
    ranked.matches_played,
    ranked.matches_played_rank,
    ranked.wins,
    ranked.draws,
    ranked.losses,
    ranked.win_pct,
    case when ranked.ranks_on_average then ranked.win_pct_rank_raw end,
    case when ranked.ranks_on_average then ranked.win_pct_pool_raw end,
    ranked.avg_response_hours,
    case when ranked.ranks_on_response
      then ranked.avg_response_rank_raw end,
    case when ranked.ranks_on_response
      then ranked.avg_response_pool_raw end,
    ranked.goals,
    ranked.goals_rank,
    ranked.motm,
    ranked.motm_rank,
    ranked.clean_matches,
    ranked.clean_matches_rank,
    ranked.versatility,
    ranked.versatility_rank,
    ranked.top_position,
    ranked.position_shares,
    ranked.badges,
    ranked.badge_count,
    ranked.assists, ranked.assists_rank,
    ranked.pred_played, ranked.pred_good, ranked.pred_exact,
    ranked.longest_streak, ranked.streak_rank,
    ranked.duo_name, ranked.duo_photo, ranked.duo_matches, ranked.duo_wins
  from ranked;

  get diagnostics v_rows = row_count;

  -- Pour qui chacun a le plus voté. Les bulletins eux-mêmes ne bougent pas.
  delete from public.year_wrapped_vote where year = p_year;
  insert into public.year_wrapped_vote (year, profile_id, voted_name, voted_photo, voted_count)
  select p_year, tally.voter, tally.name, tally.photo, tally.votes
  from (
    select distinct on (counted.voter)
      counted.voter, counted.name, counted.photo, counted.votes
    from (
      select
        vote.voter_profile_id as voter,
        candidate.profile_id as candidate,
        (array_agg(
          candidate.first_name
            || case when coalesce(btrim(candidate.last_name), '') = '' then ''
                    else ' ' || upper(left(btrim(candidate.last_name), 1)) || '.' end
          order by candidate.joined_at desc))[1] as name,
        (array_agg(candidate.photo_url order by candidate.joined_at desc))[1] as photo,
        count(distinct vote.match_id)::integer as votes
      from public.match_sport_motm_votes vote
      join public.matches match
        on match.id = vote.match_id
       and match.kickoff_at >= v_start
       and match.kickoff_at < v_end
       and match.status in ('termine', 'archive')
    and match.match_type <> 'entre_nous'
      join public.match_sport_participants participant
        on participant.id = vote.candidate_participant_id
      join public.season_players candidate
        on candidate.id = participant.season_player_id
       and candidate.profile_id is not null
      group by vote.voter_profile_id, candidate.profile_id
    ) counted
    order by counted.voter, counted.votes desc, counted.candidate
  ) tally
  where exists (
    select 1 from public.year_wrapped wrapped
    where wrapped.year = p_year and wrapped.profile_id = tally.voter
  );

  -- Qui a le plus voté pour chacun.
  insert into public.year_wrapped_vote (year, profile_id, fan_name, fan_photo, fan_count)
  select p_year, fan.candidate, fan.name, fan.photo, fan.votes
  from (
    select distinct on (counted.candidate)
      counted.candidate, counted.name, counted.photo, counted.votes
    from (
      select
        candidate.profile_id as candidate,
        voter.profile_id as voter,
        (array_agg(
          voter.first_name
            || case when coalesce(btrim(voter.last_name), '') = '' then ''
                    else ' ' || upper(left(btrim(voter.last_name), 1)) || '.' end
          order by voter.joined_at desc))[1] as name,
        (array_agg(voter.photo_url order by voter.joined_at desc))[1] as photo,
        count(distinct vote.match_id)::integer as votes
      from public.match_sport_motm_votes vote
      join public.matches match
        on match.id = vote.match_id
       and match.kickoff_at >= v_start
       and match.kickoff_at < v_end
       and match.status in ('termine', 'archive')
    and match.match_type <> 'entre_nous'
      join public.match_sport_participants participant
        on participant.id = vote.candidate_participant_id
      join public.season_players candidate
        on candidate.id = participant.season_player_id
       and candidate.profile_id is not null
      join public.season_players voter
        on voter.profile_id = vote.voter_profile_id
      group by candidate.profile_id, voter.profile_id
    ) counted
    order by counted.candidate, counted.votes desc, counted.voter
  ) fan
  where exists (
    select 1 from public.year_wrapped wrapped
    where wrapped.year = p_year and wrapped.profile_id = fan.candidate
  )
  on conflict (club_id, year, profile_id) do update
    set fan_name = excluded.fan_name, fan_photo = excluded.fan_photo,
        fan_count = excluded.fan_count;

  return v_rows;
end;
$function$;

create or replace function private.build_year_wrapped_xi(p_year integer)
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_start timestamptz := make_timestamptz(p_year, 1, 1, 0, 0, 0, 'Europe/Paris');
  v_end timestamptz := make_timestamptz(p_year + 1, 1, 1, 0, 0, 0, 'Europe/Paris');
  v_formation jsonb;
  v_keeper uuid;
  v_min integer;
  v_found integer;
  v_label text;
  v_total integer;
  v_slot integer := 0;
  v_rows integer := 0;
  v_rec record;
begin
  if p_year < 2026 then
    return 0;
  end if;

  delete from public.year_wrapped_xi where year = p_year;

  create temporary table if not exists pg_temp.xi_matches (
    id uuid, kickoff_at timestamptz, score_as_grinta integer, score_adverse integer
  ) on commit drop;
  truncate pg_temp.xi_matches;
  create temporary table if not exists pg_temp.xi_placed (
    match_id uuid, player_key uuid, family text
  ) on commit drop;
  truncate pg_temp.xi_placed;
  create temporary table if not exists pg_temp.xi_candidates (
    player_key uuid, family text, player_name text, photo text, at_pos integer,
    wins integer, win_pct numeric, goals integer, tier integer, fam_n integer
  ) on commit drop;
  truncate pg_temp.xi_candidates;
  create temporary table if not exists pg_temp.xi_assign (
    player_key uuid, family text
  ) on commit drop;
  truncate pg_temp.xi_assign;

  -- Tous les matchs de l'année : ceux de l'application, plus ceux de l'archive
  -- du club (sauf matchs entre nous et jours déjà présents dans l'application).
  insert into pg_temp.xi_matches
  select match.id, match.kickoff_at, match.score_as_grinta, match.score_adverse
  from public.matches match
  where match.kickoff_at >= v_start
    and match.kickoff_at < v_end
    and match.status in ('termine', 'archive')
    and match.match_type <> 'entre_nous'
  union all
  select history.id,
         ((history.match_date + coalesce(history.match_time, time '12:00'))
           at time zone 'Europe/Paris'),
         history.score_as_grinta::integer,
         history.score_adverse::integer
  from public.historical_match_scores history
  where ((history.match_date + coalesce(history.match_time, time '12:00'))
          at time zone 'Europe/Paris') >= v_start
    and ((history.match_date + coalesce(history.match_time, time '12:00'))
          at time zone 'Europe/Paris') < v_end
    and coalesce(history.match_type, '') <> 'entre_nous'
    and not exists (
      select 1 from public.matches app_match
      where app_match.status in ('termine', 'archive')
        and (app_match.kickoff_at at time zone 'Europe/Paris')::date
          = history.match_date
    );

  -- Chaque titulaire placé sur le terrain, rattaché à la famille de poste du
  -- point du schéma le plus proche (coordonnées 0..1 ; l'archive les stocke en %).
  with slots(family, sx, sy) as (
    values
      ('Gardien',           0.50, 0.85),
      ('Arrière latéral',   0.10, 0.65),
      ('Arrière latéral',   0.90, 0.65),
      ('Défenseur central', 0.32, 0.70),
      ('Défenseur central', 0.50, 0.72),
      ('Défenseur central', 0.68, 0.70),
      ('Milieu défensif',   0.30, 0.50),
      ('Milieu défensif',   0.50, 0.53),
      ('Milieu défensif',   0.70, 0.50),
      ('Milieu',            0.10, 0.38),
      ('Milieu',            0.34, 0.38),
      ('Milieu',            0.50, 0.40),
      ('Milieu',            0.66, 0.38),
      ('Milieu',            0.90, 0.38),
      ('Milieu offensif',   0.32, 0.25),
      ('Milieu offensif',   0.50, 0.27),
      ('Milieu offensif',   0.68, 0.25),
      ('Ailier',            0.12, 0.22),
      ('Ailier',            0.88, 0.22),
      ('Attaquant',         0.35, 0.10),
      ('Attaquant',         0.50, 0.08),
      ('Attaquant',         0.65, 0.10)
  ),
  raw as (
    select entry.match_id,
           season_player.player_id as player_key,
           entry.x::double precision as x,
           entry.y::double precision as y
    from public.match_composition_entries entry
    join pg_temp.xi_matches xm on xm.id = entry.match_id
    join public.match_sport_participants participant
      on participant.id = entry.participant_id
    join public.season_players season_player
      on season_player.id = participant.season_player_id
    left join public.profiles account on account.id = season_player.profile_id
    where entry.zone = 'field'::public.sport_composition_zone
      and entry.x is not null
      and entry.y is not null
      and coalesce(account.is_test_account, false) = false
    union all
    select history_player.match_id,
           history_player.player_id,
           (least(greatest(history_player.x_pct, 0), 100) / 100)::double precision,
           (least(greatest(history_player.y_pct, 0), 100) / 100)::double precision
    from public.historical_match_players history_player
    join pg_temp.xi_matches xm on xm.id = history_player.match_id
    where history_player.is_starter
      and history_player.x_pct is not null
      and history_player.y_pct is not null
  )
  insert into pg_temp.xi_placed
  select distinct raw.match_id, raw.player_key, nearest.family
  from raw
  cross join lateral (
    select slots.family
    from slots
    order by (slots.sx - raw.x) ^ 2 + (slots.sy - raw.y) ^ 2
    limit 1
  ) nearest;

  -- Les 11 meilleurs taux de victoire de l'année. Éligible : au moins un tiers
  -- des matchs de l'année (avec compo) ; seuil élargi par paliers seulement si
  -- on n'a pas onze joueurs. Le meilleur gardien est retenu d'office, puis les
  -- dix meilleurs taux parmi les autres. Chacun est rangé à son poste habituel
  -- (celui où il a le plus joué) ; le dispositif en découle : « 5-2-3 », etc.
  select count(distinct match_id)::integer into v_total from pg_temp.xi_placed;

  with fam as (
    select placed.player_key, placed.family,
           count(distinct placed.match_id)::integer as n,
           case placed.family
             when 'Gardien' then 'gk'
             when 'Arrière latéral' then 'def'
             when 'Défenseur central' then 'def'
             when 'Ailier' then 'att'
             when 'Attaquant' then 'att'
             else 'mid'
           end as line
    from pg_temp.xi_placed placed
    group by placed.player_key, placed.family
  ),
  line_n as (
    select player_key, line, sum(n)::integer as n
    from fam
    group by player_key, line
  ),
  main_line as (
    select distinct on (player_key) player_key, line
    from line_n
    order by player_key, n desc, line
  ),
  main_family as (
    select distinct on (fam.player_key) fam.player_key, fam.family
    from fam
    join main_line on main_line.player_key = fam.player_key
                  and main_line.line = fam.line
    order by fam.player_key, fam.n desc, fam.family
  ),
  totals as (
    select
      placed.player_key,
      count(distinct placed.match_id)::integer as n,
      count(distinct placed.match_id) filter (
        where xm.score_as_grinta > xm.score_adverse
      )::integer as wins
    from pg_temp.xi_placed placed
    join pg_temp.xi_matches xm on xm.id = placed.match_id
    group by placed.player_key
  ),
  goals as (
    select scored.player_key, sum(scored.goals)::integer as goals
    from (
      select season_player.player_id as player_key, stat.goals
      from public.match_player_stats stat
      join pg_temp.xi_matches xm on xm.id = stat.match_id
      join public.season_players season_player
        on season_player.id = stat.season_player_id
      union all
      select history_player.player_id, history_player.goals
      from public.historical_match_players history_player
      join pg_temp.xi_matches xm on xm.id = history_player.match_id
    ) scored
    group by scored.player_key
  ),
  -- Nom et photo : le compte du joueur s'il en a un, sinon le nom d'archive.
  names as (
    select distinct on (candidate.player_key)
      candidate.player_key,
      candidate.name,
      candidate.photo
    from (
      select
        account.player_id as player_key,
        coalesce(nullif(btrim(account.surnom), ''), account.first_name)
          || case when coalesce(btrim(account.last_name), '') = '' then ''
                  else ' ' || upper(left(btrim(account.last_name), 1)) || '.' end as name,
        account.photo_url as photo,
        0 as rank
      from public.profiles account
      where account.player_id is not null
      union all
      select
        season_player.player_id,
        season_player.first_name
          || case when coalesce(btrim(season_player.last_name), '') = '' then ''
                  else ' ' || upper(left(btrim(season_player.last_name), 1)) || '.' end,
        season_player.photo_url,
        1
      from public.season_players season_player
      union all
      select history_player.player_id, history_player.source_name, null, 2
      from public.historical_match_players history_player
    ) candidate
    where candidate.name is not null
    order by candidate.player_key, candidate.rank
  )
  insert into pg_temp.xi_candidates
  select
    totals.player_key,
    main_family.family,
    names.name,
    coalesce(names.photo, (
      select season_player.photo_url
      from public.season_players season_player
      where season_player.player_id = totals.player_key
        and season_player.photo_url is not null
      order by season_player.joined_at desc
      limit 1
    )),
    totals.n,
    totals.wins,
    round(100.0 * totals.wins / totals.n, 2),
    coalesce(goals.goals, 0),
    0,
    coalesce((
      select fam.n from fam
      where fam.player_key = totals.player_key and fam.family = 'Gardien'
    ), 0)
  from totals
  join main_family on main_family.player_key = totals.player_key
  join names on names.player_key = totals.player_key
  left join goals on goals.player_key = totals.player_key;

  for v_tier in 0..2 loop
    truncate pg_temp.xi_assign;
    v_min := case v_tier
      when 0 then ceil(v_total / 3.0)
      when 1 then ceil(v_total / 6.0)
      else 1 end;

    -- Le meilleur gardien : meilleur taux parmi ceux qui ont joué au but.
    select c.player_key into v_keeper
    from pg_temp.xi_candidates c
    where c.at_pos >= v_min and c.fam_n >= 2
    order by c.win_pct desc, c.at_pos desc, c.goals desc, c.player_key
    limit 1;
    if v_keeper is null then
      select c.player_key into v_keeper
      from pg_temp.xi_candidates c
      where c.at_pos >= v_min and c.fam_n >= 1
      order by c.win_pct desc, c.at_pos desc, c.goals desc, c.player_key
      limit 1;
    end if;
    if v_keeper is null then
      continue;
    end if;

    insert into pg_temp.xi_assign values (v_keeper, 'Gardien');
    insert into pg_temp.xi_assign
    select c.player_key, c.family
    from pg_temp.xi_candidates c
    where c.at_pos >= v_min and c.player_key <> v_keeper
    order by c.win_pct desc, c.at_pos desc, c.goals desc, c.player_key
    limit 10;

    if (select count(*) from pg_temp.xi_assign) = 11 then
      v_found := v_tier;
      exit;
    end if;
  end loop;

  if (select count(*) from pg_temp.xi_assign) < 11 then
    return 0;
  end if;

  -- Le dispositif découle des onze : le nombre de joueurs par poste.
  select jsonb_object_agg(family, n)
  into v_formation
  from (
    select family, count(*)::integer as n
    from pg_temp.xi_assign
    group by family
  ) counted;

  -- Le dispositif s'écrit défenseurs-milieux-attaquants : « 5-2-3 ».
  select
    coalesce(sum(f.value::integer) filter (
      where f.key in ('Arrière latéral', 'Défenseur central')), 0)
    || '-' ||
    coalesce(sum(f.value::integer) filter (
      where f.key in ('Milieu défensif', 'Milieu', 'Milieu offensif')), 0)
    || '-' ||
    coalesce(sum(f.value::integer) filter (
      where f.key in ('Ailier', 'Attaquant')), 0)
  into v_label
  from jsonb_each(v_formation) f;

  for v_rec in
    select assign.family as slot_family, c.player_key, c.player_name, c.photo,
           c.at_pos, c.wins, c.win_pct
    from pg_temp.xi_assign assign
    join pg_temp.xi_candidates c on c.player_key = assign.player_key
    order by assign.family, c.win_pct desc, c.player_key
  loop
    v_slot := v_slot + 1;
    insert into public.year_wrapped_xi (
      year, slot, family, player_key, player_name, photo,
      matches_at_pos, wins_at_pos, win_pct, qualified, formation
    ) values (
      p_year, v_slot, v_rec.slot_family, v_rec.player_key, v_rec.player_name,
      v_rec.photo, v_rec.at_pos, v_rec.wins, v_rec.win_pct, v_found = 0, v_label
    );
    v_rows := v_rows + 1;
  end loop;

  return v_rows;
end;
$function$;

revoke all on function private.build_year_wrapped(integer) from public;
alter function private.build_year_wrapped(integer) owner to club_scope;
grant execute on function private.build_year_wrapped(integer) to club_scope;
revoke all on function private.build_year_wrapped_xi(integer) from public;
alter function private.build_year_wrapped_xi(integer) owner to club_scope;
grant execute on function private.build_year_wrapped_xi(integer) to club_scope;
