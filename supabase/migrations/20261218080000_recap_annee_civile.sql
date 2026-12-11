-- Récap de l'année civile (décision de Samih du 11/12/2026).
--
-- Le bilan n'est plus calculé par saison mais par année civile : du 1er janvier
-- (heure de Paris) jusqu'au dernier match de l'année. Il remplace le bilan de
-- saison dans l'appli (mêmes appels côté application, mêmes chiffres).
--
-- Ouverture : dès que le compte rendu du dernier match de l'année est validé,
-- c'est-à-dire quand l'année compte au moins un match terminé et plus aucun
-- match « à venir ». Sinon, au plus tard le 1er janvier suivant. Il reste
-- visible 30 jours après son ouverture.
--
-- L'ancienne table season_wrapped et ses fonctions restent en place (données
-- copiées d'AS Grinta intactes) ; l'appli ne les lit plus.

create table public.year_wrapped (
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  year integer not null,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  computed_at timestamptz not null default now(),
  roster_size integer not null,
  matches_played integer not null,
  matches_played_rank integer,
  wins integer not null,
  draws integer not null,
  losses integer not null,
  win_pct numeric(5,2),
  win_pct_rank integer,
  win_pct_pool integer,
  avg_response_hours numeric(8,2),
  avg_response_rank integer,
  avg_response_pool integer,
  goals integer not null,
  goals_rank integer,
  motm integer not null,
  motm_rank integer,
  clean_matches integer not null,
  clean_matches_rank integer,
  versatility integer not null,
  versatility_rank integer,
  top_position text,
  position_shares jsonb not null default '[]'::jsonb,
  badges jsonb not null default '[]'::jsonb,
  badge_count integer not null default 0,
  assists integer not null default 0,
  assists_rank integer,
  pred_played integer not null default 0,
  pred_good integer not null default 0,
  pred_exact integer not null default 0,
  longest_streak integer not null default 0,
  streak_rank integer,
  duo_name text,
  duo_photo text,
  duo_matches integer,
  duo_wins integer,
  primary key (club_id, year, profile_id)
);

-- Pour qui chacun a le plus voté (homme du match) et qui a le plus voté pour
-- lui. Table à part, lisible par le seul joueur concerné (jamais par les
-- admins) : chacun ne voit que ses propres chiffres.
create table public.year_wrapped_vote (
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  year integer not null,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  voted_name text,
  voted_photo text,
  voted_count integer,
  fan_name text,
  fan_photo text,
  fan_count integer,
  primary key (club_id, year, profile_id)
);
create index year_wrapped_vote_club_id_idx on public.year_wrapped_vote (club_id);
create index year_wrapped_vote_profile_id_idx on public.year_wrapped_vote (profile_id);
alter table public.year_wrapped_vote enable row level security;
revoke all on public.year_wrapped_vote from public, anon;
grant select on public.year_wrapped_vote to authenticated;
grant all on public.year_wrapped_vote to service_role;
grant select, insert, update, delete on public.year_wrapped_vote to club_scope;
create policy club_isolation on public.year_wrapped_vote
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on public.year_wrapped_vote
  for all to club_scope using (true) with check (true);
create policy active_authenticated_profile_only on public.year_wrapped_vote
  as restrictive for all to authenticated
  using ((select private.is_active_profile()))
  with check ((select private.is_active_profile()));
create policy year_wrapped_vote_read on public.year_wrapped_vote
  for select to authenticated
  using (
    (select private.is_active_profile())
    and profile_id = (select auth.uid())
  );
create index year_wrapped_club_id_idx on public.year_wrapped (club_id);
create index year_wrapped_profile_id_idx on public.year_wrapped (profile_id);

alter table public.year_wrapped enable row level security;
revoke all on public.year_wrapped from public, anon;
grant select on public.year_wrapped to authenticated;
grant all on public.year_wrapped to service_role;
grant select, insert, update, delete on public.year_wrapped to club_scope;

create policy club_isolation on public.year_wrapped
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on public.year_wrapped
  for all to club_scope using (true) with check (true);
create policy active_authenticated_profile_only on public.year_wrapped
  as restrictive for all to authenticated
  using ((select private.is_active_profile()))
  with check ((select private.is_active_profile()));
create policy year_wrapped_read on public.year_wrapped
  for select to authenticated
  using (
    (select private.is_active_profile())
    and (
      profile_id = (select auth.uid())
      or (select public.is_admin())
    )
  );

-- ---------------------------------------------------------------------------
-- Quelle année est ouverte, et depuis quand
-- ---------------------------------------------------------------------------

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
  stats as (
    select
      c.year,
      make_timestamptz(c.year + 1, 1, 1, 0, 0, 0, 'Europe/Paris') as next_jan,
      count(m.id) filter (where m.status in ('termine', 'archive')) as done,
      count(m.id) filter (where m.status = 'a_venir') as pending,
      max(coalesce(m.result_validated_at, m.updated_at))
        filter (where m.status in ('termine', 'archive')) as last_validated
    from candidates c
    left join public.matches m
      on m.kickoff_at >= make_timestamptz(c.year, 1, 1, 0, 0, 0, 'Europe/Paris')
     and m.kickoff_at < make_timestamptz(c.year + 1, 1, 1, 0, 0, 0, 'Europe/Paris')
    group by c.year
  ),
  forced as (
    select coalesce(private.club_rule('year_wrapped_open_now'), 0) = 1 as on_now
  ),
  windows as (
    select
      stats.year,
      stats.done,
      forced.on_now
        and stats.year = extract(year from now() at time zone 'Europe/Paris')::integer
        as is_forced,
      case
        when stats.done > 0 and stats.pending = 0
          then least(stats.last_validated, stats.next_jan)
        else stats.next_jan
      end as opens_at
    from stats
    cross join forced
  )
  select
    windows.year,
    case when windows.is_forced then least(windows.opens_at, now())
         else windows.opens_at end
  from windows
  where windows.done > 0
    and (
      windows.is_forced
      or (now() >= windows.opens_at
          and now() < windows.opens_at + interval '30 days')
    )
  order by windows.year desc
  limit 1;
$function$;

-- ---------------------------------------------------------------------------
-- Calcul du récap d'une année
-- ---------------------------------------------------------------------------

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
  ),
  sp_map as (
    select season_player.id as sp_id, season_player.profile_id,
           season_player.first_name, season_player.last_name,
           season_player.joined_at, season_player.photo_url
    from public.season_players season_player
    join public.profiles profile on profile.id = season_player.profile_id
    where coalesce(profile.is_test_account, false) = false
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
    select
      sp_map.profile_id,
      coalesce(sum(stat.goals), 0)::integer as goals
    from public.match_player_stats stat
    join season_matches on season_matches.id = stat.match_id
    join sp_map on sp_map.sp_id = stat.season_player_id
    group by sp_map.profile_id
  ),
  elected as (
    select
      sp_map.profile_id,
      count(distinct vote.match_id)::integer as motm
    from public.match_man_of_match vote
    join season_matches on season_matches.id = vote.match_id
    join sp_map on sp_map.sp_id = vote.season_player_id
    group by sp_map.profile_id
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

-- ---------------------------------------------------------------------------
-- Travail de fond : calcul (ou recalcul) du récap quand il est ouvert
-- ---------------------------------------------------------------------------

create or replace function private.process_year_wrapped()
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
  v_last timestamptz;
begin
  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    return 0;
  end if;

  select max(m.updated_at) into v_last
  from public.matches m
  where m.kickoff_at >= make_timestamptz(v_year, 1, 1, 0, 0, 0, 'Europe/Paris')
    and m.kickoff_at < make_timestamptz(v_year + 1, 1, 1, 0, 0, 0, 'Europe/Paris')
    and m.status in ('termine', 'archive');

  if exists (
    select 1 from public.year_wrapped w
    where w.year = v_year and w.computed_at >= v_last
  ) then
    return 0;
  end if;

  return private.build_year_wrapped(v_year);
end;
$function$;

-- Le travail de fond existant (toutes les 5 minutes, club par club) calcule
-- aussi le récap de l'année.
create or replace function private.process_season_wrapped_jobs()
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_job record;
  v_done integer := 0;
begin
  for v_job in
    select season_id
    from private.season_wrapped_jobs
    where processed_at is null
      and attempts < 5
    order by requested_at
  loop
    begin
      perform private.build_season_wrapped(v_job.season_id);
      update private.season_wrapped_jobs
        set processed_at = now(),
            attempts = attempts + 1,
            last_error = null
      where season_id = v_job.season_id;
      v_done := v_done + 1;
    exception when others then
      update private.season_wrapped_jobs
        set attempts = attempts + 1,
            last_error = sqlerrm
      where season_id = v_job.season_id;
    end;
  end loop;

  begin
    perform private.process_year_wrapped();
  exception when others then
    raise warning 'process_year_wrapped: %', sqlerrm;
  end;

  return v_done;
end;
$function$;

-- ---------------------------------------------------------------------------
-- Ce que lit l'application (mêmes noms d'appel qu'avant)
-- ---------------------------------------------------------------------------

create or replace function public.get_season_wrapped_state()
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare
  v_year integer;
begin
  if not public.is_active_profile() then
    return jsonb_build_object('available', false);
  end if;

  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    return jsonb_build_object('available', false);
  end if;

  return jsonb_build_object(
    'available', exists (
      select 1
      from public.year_wrapped wrapped
      where wrapped.year = v_year
        and wrapped.profile_id = private.uid()
    ),
    'season_name', v_year::text
  );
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
begin
  if not public.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;

  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    return null;
  end if;

  select jsonb_build_object(
    'season_name', v_year::text,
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
    'fan_count', voted.fan_count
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

-- Droits et propriétaire (comme les autres fonctions du club).
revoke all on function private.year_wrapped_open_year() from public;
revoke all on function private.build_year_wrapped(integer) from public;
revoke all on function private.process_year_wrapped() from public;
alter function private.year_wrapped_open_year() owner to club_scope;
alter function private.build_year_wrapped(integer) owner to club_scope;
alter function private.process_year_wrapped() owner to club_scope;
grant execute on function private.year_wrapped_open_year() to club_scope;
grant execute on function private.build_year_wrapped(integer) to club_scope;
grant execute on function private.process_year_wrapped() to club_scope;

-- Quand le récap d'une année arrive, les appareils des joueurs se rafraîchissent
-- (même signal que pour l'ancien bilan de saison).
create trigger trg_shared_data_change
after insert or delete or update on public.year_wrapped
for each statement execute function private.signal_shared_data_change();
