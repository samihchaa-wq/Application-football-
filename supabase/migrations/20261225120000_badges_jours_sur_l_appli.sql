-- Quatre badges pour les joueurs fidèles : 10, 20, 50 et 100 jours où ils ont
-- ouvert l'appli. À chaque palier, leur avatar apprend de nouveaux gestes sur
-- l'accueil du nouveau design (mêmes paliers que get_match_avatars).
--
-- Un club resté sur l'ancien design n'a pas d'avatars : il ne les a pas. Ils
-- arrivent quand on allume son interrupteur, avec les jours déjà comptés, et
-- repartent si on l'éteint. Rien ne se perd : ils se recalculent depuis
-- private.profile_daily_visits.

-- ---------------------------------------------------------------------------
-- 1. Le nombre de jours, à côté des autres chiffres des badges
-- ---------------------------------------------------------------------------
-- Dernière définition (20261223110000), plus « app_days ». Une colonne de plus
-- change le type de la réponse : il faut supprimer puis recréer.

drop function public.profile_badge_metrics(uuid);
drop function private.profile_badge_metrics(uuid);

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
  -- Jours où il a ouvert l'appli, un par jour au plus.
  visites as (
    select count(*)::int as app_days
    from private.profile_daily_visits visit
    where visit.profile_id = p_profile_id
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

CREATE OR REPLACE FUNCTION public.profile_badge_metrics(p_profile_id uuid)
 RETURNS TABLE(matches_played_season integer, wins_season integer, goals_season integer, clean_sheets_season integer, matches_played integer, wins integer, goals integer, doubles integer, max_match_goals integer, mvp integer, clean_sheets integer, pred_good_result integer, pred_exact_score integer, bet_against_grinta integer, seasons_complete integer, title_most_present integer, title_top_scorer integer, title_mvp_king integer, title_best_winrate integer, title_best_pred_match integer, assists_season integer, assists integer, max_match_assists integer, title_top_assists integer, title_best_pred_player integer, title_best_pred_overall integer, app_days integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if p_profile_id is null then
    return;
  end if;

  if p_profile_id is distinct from (select private.uid())
     and not public.is_match_staff() then
    raise exception 'Forbidden' using errcode = '42501';
  end if;

  return query select * from private.profile_badge_metrics(p_profile_id);
end;
$function$;

alter function public.profile_badge_metrics(uuid) owner to club_scope;
revoke all on function public.profile_badge_metrics(uuid) from public, anon, authenticated;
grant execute on function public.profile_badge_metrics(uuid) to service_role;

-- ---------------------------------------------------------------------------
-- 2. Un nouveau jour compté peut donner un badge
-- ---------------------------------------------------------------------------

-- Le calcul complet des badges ne part que si un palier vient d'être atteint :
-- quatre fois dans la vie d'un membre, pas à chaque ouverture.
create function private.award_app_day_badges(p_profile_id uuid) returns void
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

create function private.trg_app_day_badges_on_visit() returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  perform private.award_app_day_badges(new.profile_id);
  return null;
end;
$$;
alter function private.trg_app_day_badges_on_visit() owner to club_scope;
revoke all on function private.trg_app_day_badges_on_visit() from public, anon, authenticated;

create trigger trg_app_day_badges_on_visit
after insert on private.profile_daily_visits
for each row execute function private.trg_app_day_badges_on_visit();

-- ---------------------------------------------------------------------------
-- 3. L'interrupteur du nouveau design les apporte et les retire
-- ---------------------------------------------------------------------------

create function private.trg_app_day_badges_on_design() returns trigger
language plpgsql security definer
set search_path to ''
as $$
declare
  v_previous_club text := coalesce(current_setting('app.club_id', true), '');
  v_profile_id uuid;
begin
  perform set_config('app.club_id', new.id::text, true);

  if new.nouveau_design then
    insert into public.badges (
      club_id, code, name, description, emoji, family, auto, metric, threshold,
      sort_order, kind, category, color, has_star
    )
    select
      new.id, 'app_days__' || badge.days, badge.name,
      format('Ouvrir l’appli %s jours différents. Ton avatar %s.', badge.days, badge.gestures),
      '🤹', 'joueur', true, 'app_days', badge.days,
      badge.sort_order, 'tier', 'joueur_all_time', badge.color, badge.days = 100
    from (values
      (10, 90, 'Apprenti jongleur', 'ne fait plus tomber le ballon', '#4FA9E8'),
      (20, 91, 'Jongleur', 'jongle aussi de la tête et de la cuisse', '#1E3A8A'),
      (50, 92, 'Technicien', 'jongle aussi du talon et de l’épaule', '#7C3AED'),
      (100, 93, 'Magicien du ballon', 'apprend le contrôle de la nuque et le tour du monde', '#1C1C24')
    ) as badge(days, sort_order, name, gestures, color)
    on conflict (club_id, code) do nothing;

    for v_profile_id in
      select distinct visit.profile_id
      from private.profile_daily_visits visit
      where visit.club_id = new.id
    loop
      perform private.award_app_day_badges(v_profile_id);
    end loop;
    -- Sans notification : tout le club la recevrait le même jour.
    delete from private.badge_unlock_push_queue queue
    using public.badges badge
    where badge.id = queue.badge_id
      and badge.club_id = new.id
      and badge.metric = 'app_days';
  else
    delete from public.badges where club_id = new.id and metric = 'app_days';
  end if;

  perform set_config('app.club_id', v_previous_club, true);
  return null;
end;
$$;
alter function private.trg_app_day_badges_on_design() owner to club_scope;
revoke all on function private.trg_app_day_badges_on_design() from public, anon, authenticated;

create trigger trg_app_day_badges_on_design
after update of nouveau_design on public.clubs
for each row when (old.nouveau_design is distinct from new.nouveau_design)
execute function private.trg_app_day_badges_on_design();

-- Un club créé avec le nouveau design les a dès le départ.
create trigger trg_app_day_badges_on_new_club
after insert on public.clubs
for each row when (new.nouveau_design)
execute function private.trg_app_day_badges_on_design();

-- ---------------------------------------------------------------------------
-- 4. Leur nombre de jours ne se règle pas
-- ---------------------------------------------------------------------------
-- Les gestes de l'avatar suivent 10, 20, 50 et 100 : un club qui changerait un
-- badge annoncerait des gestes que l'avatar ne fait pas encore. Même liste que
-- BadgeDef.hasAdjustableThreshold dans l'appli.

CREATE OR REPLACE FUNCTION public.staff_update_badge_threshold(p_badge_code text, p_threshold integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_badge record;
  v_lower integer;
  v_higher integer;
  v_description text;
begin
  if not (select private.can_manage_badges()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  if p_threshold is null or p_threshold < 1 or p_threshold > 10000 then
    raise exception 'Le seuil doit être compris entre 1 et 10 000.'
      using errcode = '22023';
  end if;

  -- La règle de cloisonnement ne laisse voir que les badges du club courant.
  select badge.id, badge.code, badge.metric, badge.threshold, badge.description
  into v_badge
  from public.badges badge
  where badge.code = p_badge_code
    and badge.club_id = (select private.current_club_id())
    and badge.auto
    and badge.kind = 'tier'
    and badge.metric is not null
    and badge.threshold is not null
  for update;

  if not found
     or v_badge.metric in ('max_match_goals', 'max_match_assists',
                           'seasons_complete', 'bet_against_grinta', 'app_days')
     or v_badge.metric like 'title\_%' then
    raise exception 'Ce badge n’a pas de seuil réglable.' using errcode = '22023';
  end if;

  if p_threshold = v_badge.threshold then
    return jsonb_build_object('code', v_badge.code, 'threshold', v_badge.threshold);
  end if;

  select max(other.threshold) into v_lower
  from public.badges other
  where other.club_id = (select private.current_club_id())
    and other.kind = 'tier' and other.metric = v_badge.metric
    and other.id <> v_badge.id and other.threshold < v_badge.threshold;
  select min(other.threshold) into v_higher
  from public.badges other
  where other.club_id = (select private.current_club_id())
    and other.kind = 'tier' and other.metric = v_badge.metric
    and other.id <> v_badge.id and other.threshold > v_badge.threshold;

  if (v_lower is not null and p_threshold <= v_lower)
     or (v_higher is not null and p_threshold >= v_higher) then
    raise exception 'Le seuil doit rester entre les paliers voisins (% et %).',
      coalesce(v_lower::text, '1'), coalesce(v_higher::text, '10 000')
      using errcode = '22023';
  end if;

  -- La description suit le nouveau nombre quand elle citait l'ancien.
  v_description := v_badge.description;
  if v_description ~ ('(^|[^0-9])' || v_badge.threshold || '([^0-9]|$)') then
    v_description := regexp_replace(
      v_description,
      '(^|[^0-9])' || v_badge.threshold || '([^0-9]|$)',
      '\1' || p_threshold || '\2'
    );
  end if;

  update public.badges
  set threshold = p_threshold,
      description = v_description
  where id = v_badge.id;

  -- Décerne le badge à ceux qui atteignent désormais le seuil (club courant).
  perform public.recalculate_all_badges();

  return jsonb_build_object('code', v_badge.code, 'threshold', p_threshold);
end;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Le nombre exact de jours reste à celui qui les a passés
-- ---------------------------------------------------------------------------
-- Comme get_match_avatars : personne ne doit pouvoir suivre, jour après jour,
-- qui a ouvert l'appli.

-- À côté d'un nom, tout le club lit le palier du badge, pas le nombre.
CREATE OR REPLACE FUNCTION private.featured_badge_display_values(p_profile_id uuid)
 RETURNS TABLE(metric text, display_value integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select
    dm.metric,
    case when dm.metric = 'app_days' then worn.threshold else dm.display_value end
  from private.profile_badge_display_metrics(p_profile_id) dm
  join (
    select b.metric, max(b.threshold) as threshold
    from public.profile_badges pb
    join public.badges b on b.id = pb.badge_id
    where pb.profile_id = p_profile_id
      and pb.featured
      and b.metric is not null
    group by b.metric
  ) worn on worn.metric = dm.metric;
$function$;

-- Un responsable lit les chiffres d'un autre membre, sauf celui-là.
CREATE OR REPLACE FUNCTION public.profile_badge_display_metrics(p_profile_id uuid)
 RETURNS TABLE(metric text, current_value integer, display_value integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if p_profile_id is null then
    return;
  end if;

  if p_profile_id is distinct from (select private.uid()) then
    if not public.is_match_staff() then
      raise exception 'Forbidden' using errcode = '42501';
    end if;
    -- Le joueur demandé doit être du même club que l'administrateur.
    if not exists (
      select 1 from public.profiles p
      where p.id = p_profile_id
        and p.club_id = (select private.current_club_id())
    ) then
      raise exception 'Forbidden' using errcode = '42501';
    end if;
  end if;

  return query
  select dm.metric, dm.current_value, dm.display_value
  from private.profile_badge_display_metrics(p_profile_id) dm
  where dm.metric <> 'app_days'
     or p_profile_id = (select private.uid());
end;
$function$;
