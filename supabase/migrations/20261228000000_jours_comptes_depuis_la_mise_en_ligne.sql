-- Le compteur « jours sur l'appli » part de zéro à la mise en ligne de la
-- refonte, pour tout le monde (Samih, 28/12/2026 : « c'est pas rétroactif »).
--
-- L'appli note les jours d'ouverture depuis le 25 novembre 2026, pour la moyenne
-- de visites du poste de contrôle. Ces jours-là restent pour cette moyenne et
-- pour « Télécharger mes données », mais ne donnent ni badge ni geste.

-- ---------------------------------------------------------------------------
-- 1. Les jours déjà notés ne comptent pas, les suivants comptent
-- ---------------------------------------------------------------------------

alter table private.profile_daily_visits
  add column counts_for_badges boolean not null default false;
alter table private.profile_daily_visits
  alter column counts_for_badges set default true;

-- Le jour de la mise en ligne est le premier qui compte, même pour qui avait
-- ouvert l'appli plus tôt dans la journée : sinon son compteur resterait à zéro
-- jusqu'au lendemain.
update private.profile_daily_visits
set counts_for_badges = true
where day = (now() at time zone 'Europe/Paris')::date;

comment on column private.profile_daily_visits.counts_for_badges is
  'Faux pour les jours notés avant la mise en ligne de la refonte : ils ne donnent ni badge « jours sur l''appli » ni geste d''avatar.';

-- ---------------------------------------------------------------------------
-- 2. Les badges : dernière définition (20261225120000), un seul filtre de plus
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION private.profile_badge_metrics(p_profile_id uuid)
 RETURNS TABLE(matches_played_season integer, wins_season integer, goals_season integer, clean_sheets_season integer, matches_played integer, wins integer, goals integer, doubles integer, max_match_goals integer, mvp integer, clean_sheets integer, pred_good_result integer, pred_exact_score integer, bet_against_grinta integer, seasons_complete integer, title_most_present integer, title_top_scorer integer, title_mvp_king integer, title_best_winrate integer, title_best_pred_match integer, assists_season integer, assists integer, max_match_assists integer, title_top_assists integer, title_best_pred_player integer, title_best_pred_overall integer, app_days integer)
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with pm as (
    select
      m.season_id,
      (m.score_as_grinta > m.score_adverse) as win,
      coalesce(st.goals, 0) as g,
      coalesce(st.assists, 0) as a,
      (m.score_adverse = 0) as cs,
      (mv.season_player_id is not null) as is_mvp
    from public.season_players sp
    join public.matches m
      on m.season_id = sp.season_id
     and m.status in ('termine', 'archive')
    left join public.match_player_stats st
      on st.season_player_id = sp.id
     and st.match_id = m.id
    left join public.match_attendance att
      on att.season_player_id = sp.id
     and att.match_id = m.id
    left join public.match_man_of_match mv
      on mv.season_player_id = sp.id
     and mv.match_id = m.id
    where sp.profile_id = p_profile_id
      and (
        st.match_id is not null
        or att.match_id is not null
        or mv.match_id is not null
      )
  ),
  ps as (
    select
      season_id,
      count(*) as mp,
      count(*) filter (where win) as w,
      sum(g) as gg,
      sum(a) as aa,
      count(*) filter (where cs) as csn,
      count(*) filter (where is_mvp) as mvpn,
      count(*) filter (where g = 2) as dbl
    from pm
    group by season_id
  ),
  player as (
    select
      coalesce(max(ps.mp) filter (where s.status = 'open'), 0)::int as matches_played_season,
      coalesce(max(ps.w) filter (where s.status = 'open'), 0)::int as wins_season,
      coalesce(max(ps.gg) filter (where s.status = 'open'), 0)::int as goals_season,
      coalesce(max(ps.aa) filter (where s.status = 'open'), 0)::int as assists_season,
      coalesce(max(ps.csn) filter (where s.status = 'open'), 0)::int as clean_sheets_season,
      coalesce(sum(ps.mp), 0)::int as matches_played,
      coalesce(sum(ps.w), 0)::int as wins,
      coalesce(sum(ps.gg), 0)::int as goals,
      coalesce(sum(ps.aa), 0)::int as assists,
      coalesce(sum(ps.dbl), 0)::int as doubles,
      coalesce(sum(ps.mvpn), 0)::int as mvp,
      coalesce(sum(ps.csn), 0)::int as clean_sheets
    from ps
    left join public.seasons s on s.id = ps.season_id
  ),
  -- Matchs passés de la saison ouverte : ils sont dans « Actuelle », donc
  -- aussi dans les badges de la saison (la carrière les a déjà via « hist »).
  past as (
    select
      coalesce(sum(total.matches_played), 0)::int as p_mp,
      coalesce(sum(total.wins), 0)::int as p_w,
      coalesce(sum(total.goals), 0)::int as p_g,
      coalesce(sum(total.team_clean_sheets), 0)::int as p_cs
    from public.season_players sp
    join public.seasons s on s.id = sp.season_id and s.status = 'open'
    join lateral private.archive_season_totals(s.id) total
      on total.season_player_id = sp.id
    where sp.profile_id = p_profile_id
  ),
  hist as (
    select
      coalesce(sum(h.matches_played), 0)::int as h_mp,
      coalesce(sum(h.wins), 0)::int as h_w,
      coalesce(sum(h.goals), 0)::int as h_g,
      coalesce(sum(h.team_clean_sheets), 0)::int as h_cs,
      coalesce(sum(h.hdm), 0)::int as h_mvp
    from public.historical_player_statistics h
    where h.scope = 'all_time'
      and (
        h.profile_id = p_profile_id
        or (
          h.profile_id is null
          and private.fold_name(h.player_name) in (
            select distinct private.fold_name(
              concat_ws(' ', sp.first_name, nullif(sp.last_name, ''))
            )
            from public.season_players sp
            where sp.profile_id = p_profile_id
              and coalesce(btrim(sp.first_name), '') <> ''
          )
        )
      )
  ),
  pmax as (
    select
      coalesce(max(g), 0)::int as max_match_goals,
      coalesce(max(a), 0)::int as max_match_assists
    from pm
  ),
  mpred as (
    select
      (
        mp.is_filled
        and sign((mp.predicted_score_as_grinta - mp.predicted_score_adverse)::numeric)
          = sign((m.score_as_grinta - m.score_adverse)::numeric)
      )::int as bon,
      (
        mp.is_filled
        and mp.predicted_score_as_grinta = m.score_as_grinta
        and mp.predicted_score_adverse = m.score_adverse
      )::int as ex,
      -- Traître : avoir prédit la défaite de son équipe ET qu'elle ait
      -- réellement perdu. Un match nul ou une victoire ne compte pas, ni un
      -- match sans score adverse (entre nous).
      coalesce(
        mp.is_filled
        and mp.predicted_score_as_grinta < mp.predicted_score_adverse
        and m.score_as_grinta < m.score_adverse,
        false
      )::int as against
    from public.match_predictions mp
    join public.matches m
      on m.id = mp.match_id
     and m.status in ('termine', 'archive')
    where mp.profile_id = p_profile_id
  ),
  mpred_a as (
    select
      coalesce(sum(bon), 0)::int as pred_good_result,
      coalesce(sum(ex), 0)::int as pred_exact_score,
      coalesce(sum(against), 0)::int as bet_against_grinta
    from mpred
  ),
  aw as (
    select
      count(*) filter (where award_type = 'season_complete')::int as seasons_complete,
      count(*) filter (where award_type = 'most_present')::int as title_most_present,
      count(*) filter (where award_type = 'top_scorer')::int as title_top_scorer,
      count(*) filter (where award_type = 'top_assists')::int as title_top_assists,
      count(*) filter (where award_type = 'mvp_king')::int as title_mvp_king,
      count(*) filter (where award_type = 'best_winrate')::int as title_best_winrate,
      count(*) filter (where award_type = 'best_pred_match')::int as title_best_pred_match,
      count(*) filter (where award_type = 'best_pred_player')::int as title_best_pred_player,
      count(*) filter (where award_type = 'best_pred_overall')::int as title_best_pred_overall
    from public.season_awards
    where profile_id = p_profile_id
  ),
  -- Jours où il a ouvert l'appli depuis la mise en ligne, un par jour au plus.
  visites as (
    select count(*)::int as app_days
    from private.profile_daily_visits visit
    where visit.profile_id = p_profile_id
      and visit.counts_for_badges
  )
  select
    (player.matches_played_season + past.p_mp)::int as matches_played_season,
    (player.wins_season + past.p_w)::int as wins_season,
    (player.goals_season + past.p_g)::int as goals_season,
    (player.clean_sheets_season + past.p_cs)::int as clean_sheets_season,
    (player.matches_played + hist.h_mp)::int as matches_played,
    (player.wins + hist.h_w)::int as wins,
    (player.goals + hist.h_g)::int as goals,
    player.doubles,
    pmax.max_match_goals,
    (player.mvp + hist.h_mvp)::int as mvp,
    (player.clean_sheets + hist.h_cs)::int as clean_sheets,
    mpred_a.pred_good_result,
    mpred_a.pred_exact_score,
    mpred_a.bet_against_grinta,
    aw.seasons_complete,
    aw.title_most_present,
    aw.title_top_scorer,
    aw.title_mvp_king,
    aw.title_best_winrate,
    aw.title_best_pred_match,
    player.assists_season,
    player.assists,
    pmax.max_match_assists,
    aw.title_top_assists,
    aw.title_best_pred_player,
    aw.title_best_pred_overall,
    visites.app_days
  from player, past, hist, pmax, mpred_a, aw, visites;
$function$;

alter function private.profile_badge_metrics(uuid) owner to club_scope;
revoke all on function private.profile_badge_metrics(uuid) from public, anon, authenticated;
grant execute on function private.profile_badge_metrics(uuid) to service_role;

create or replace function private.award_app_day_badges(p_profile_id uuid) returns void
language plpgsql security definer
set search_path to ''
as $$
begin
  if exists (
    select 1
    from public.badges badge
    where badge.metric = 'app_days'
      and badge.threshold <= (
        select count(*) from private.profile_daily_visits visit
        where visit.profile_id = p_profile_id
          and visit.counts_for_badges
      )
      and not exists (
        select 1 from public.profile_badges owned
        where owned.profile_id = p_profile_id and owned.badge_id = badge.id
      )
  ) then
    perform public.recalculate_profile_badges(p_profile_id);
  end if;
end;
$$;
alter function private.award_app_day_badges(uuid) owner to club_scope;
revoke all on function private.award_app_day_badges(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. Les gestes de l'avatar : dernière définition (20261225110000), même filtre
-- ---------------------------------------------------------------------------

create or replace function public.get_match_avatars(p_match_id uuid) returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
begin
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'participant_id', participant.id,
      'avatar', case when avatar.profile_id is not null then jsonb_build_object(
        'peau', avatar.skin,
        'coupe', avatar.haircut,
        'cheveux', avatar.hair_color,
        'barbe', avatar.beard
      ) end,
      'niveau', case
        when visits.days >= 100 then 4
        when visits.days >= 50 then 3
        when visits.days >= 20 then 2
        when visits.days >= 10 then 1
        else 0
      end
    ) order by participant.id), '[]'::jsonb)
    from public.match_sport_participants participant
    join public.season_players player
      on player.id = participant.season_player_id
    left join public.profile_avatars avatar
      on avatar.profile_id = player.profile_id
    cross join lateral (
      select count(*) as days from (
        select 1
        from private.profile_daily_visits visit
        where visit.profile_id = player.profile_id
          and visit.counts_for_badges
        limit 100
      ) capped
    ) visits
    where participant.match_id = p_match_id
      and player.profile_id is not null
  );
end;
$$;
alter function public.get_match_avatars(uuid) owner to club_scope;
revoke all on function public.get_match_avatars(uuid) from public, anon;
grant execute on function public.get_match_avatars(uuid) to authenticated;
