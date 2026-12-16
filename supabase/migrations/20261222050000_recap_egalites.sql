-- Récap : en cas d'égalité, tous les ex æquo sont gardés (poste le plus joué,
-- duo gagnant, Homme du match, premier supporter). Les noms sont joints par
-- « et » (photos séparées par « | » dans la colonne photo). Le récap indique
-- aussi sur combien de matchs les votes ont eu lieu (vote_matches, calculé
-- pour chaque club). Les récaps déjà calculés sont à recalculer.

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
  -- Égalité sur le poste le plus joué : tous les postes ex æquo.
  favourite_position as (
    select tied.profile_id,
           regexp_replace(string_agg(tied.family, ', ' order by tied.family),
                          ', ([^,]*)$', ' et \1') as family
    from position_counts tied
    where tied.played = (
      select max(best.played) from position_counts best
      where best.profile_id = tied.profile_id
    )
    group by tied.profile_id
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
  -- Égalité : tous les coéquipiers ex æquo (photos séparées par « | »).
  duo_best as (
    select pairs.profile_id,
           max(pairs.together)::integer as together,
           max(pairs.won)::integer as won,
           regexp_replace(string_agg(mate.name, ', ' order by mate.name),
                          ', ([^,]*)$', ' et \1') as name,
           string_agg(coalesce(mate.photo, ''), '|' order by mate.name) as photo
    from (
      select duo_pairs.*,
             rank() over (
               partition by duo_pairs.profile_id
               order by duo_pairs.won desc, duo_pairs.together desc
             ) as rk
      from duo_pairs
    ) pairs
    join mate_names mate on mate.profile_id = pairs.mate_id
    where pairs.rk = 1
    group by pairs.profile_id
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
      duo_best.name as duo_name,
      duo_best.photo as duo_photo,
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
  select p_year, tally.voter,
         regexp_replace(string_agg(tally.name, ', ' order by tally.name),
                        ', ([^,]*)$', ' et \1'),
         string_agg(coalesce(tally.photo, ''), '|' order by tally.name),
         max(tally.votes)::integer
  from (
    select counted.voter, counted.name, counted.photo, counted.votes,
           rank() over (partition by counted.voter order by counted.votes desc) as rk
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
  ) tally
  where tally.rk = 1
    and exists (
      select 1 from public.year_wrapped wrapped
      where wrapped.year = p_year and wrapped.profile_id = tally.voter
    )
  group by tally.voter;

  -- Qui a le plus voté pour chacun.
  insert into public.year_wrapped_vote (year, profile_id, fan_name, fan_photo, fan_count)
  select p_year, fan.candidate,
         regexp_replace(string_agg(fan.name, ', ' order by fan.name),
                        ', ([^,]*)$', ' et \1'),
         string_agg(coalesce(fan.photo, ''), '|' order by fan.name),
         max(fan.votes)::integer
  from (
    select counted.candidate, counted.name, counted.photo, counted.votes,
           rank() over (partition by counted.candidate order by counted.votes desc) as rk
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
  ) fan
  where fan.rk = 1
    and exists (
      select 1 from public.year_wrapped wrapped
      where wrapped.year = p_year and wrapped.profile_id = fan.candidate
    )
  group by fan.candidate
  on conflict (club_id, year, profile_id) do update
    set fan_name = excluded.fan_name, fan_photo = excluded.fan_photo,
        fan_count = excluded.fan_count;

  return v_rows;
end;
$function$;

create or replace function public.get_my_season_wrapped()
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare
  v_year integer;
  v_result jsonb;
  v_start timestamptz;
  v_end timestamptz;
  v_club_matches integer;
  v_goals_before integer;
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
       and match.status in ('termine', 'archive'))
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

  -- Buts marqués avant l'année : un joueur à zéro cette année peut en avoir
  -- marqué les années précédentes.
  select coalesce(sum(stat.goals), 0)::integer into v_goals_before
  from public.match_player_stats stat
  join public.matches match on match.id = stat.match_id
  join public.season_players season_player
    on season_player.id = stat.season_player_id
  where season_player.profile_id = private.uid()
    and match.kickoff_at < v_start
    and match.status in ('termine', 'archive');

  select jsonb_build_object(
    'season_name', v_year::text,
    'club_matches', v_club_matches,
    'goals_before', v_goals_before,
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
