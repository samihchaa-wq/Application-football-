-- Récap : le pourcentage de présence compte les matchs joués au même moment
-- que les matchs du club (le total archivé du récap peut être plus ancien).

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
  v_presence integer;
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

  -- Matchs du club joués dans l'année : sert au pourcentage de présence.
  select count(*)::integer into v_club_matches
  from public.matches match
  where match.kickoff_at >= v_start
    and match.kickoff_at < v_end
    and match.status in ('termine', 'archive');

  -- Matchs de cette année où le joueur était présent, comptés aujourd'hui
  -- (même définition de « présent » que le récap) : le numérateur et le
  -- dénominateur du pourcentage viennent ainsi de la même lecture.
  select count(distinct match.id)::integer into v_presence
  from public.matches match
  join (
    select match_id, season_player_id from public.match_attendance
    union
    select match_id, season_player_id from public.match_player_stats
    union
    select match_id, season_player_id from public.match_man_of_match
  ) present on present.match_id = match.id
  join public.season_players season_player
    on season_player.id = present.season_player_id
  where season_player.profile_id = private.uid()
    and match.kickoff_at >= v_start
    and match.kickoff_at < v_end
    and match.status in ('termine', 'archive');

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
    'presence_matches', v_presence,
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
