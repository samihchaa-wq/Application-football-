-- Décisions de Samih du 10/12/2026 : bilan de saison, badges de pronostics,
-- archivage d'une saison.
--
-- 1. Le bilan de saison reste visible 30 jours après l'ouverture de la saison
--    suivante, puis sort du bouton (ZV1). Avant : il disparaissait dès
--    qu'une saison était ouverte.
-- 2. « L'Analyste » et « Le Cerveau » deviennent atteignables (ZV3) :
--    - L'Analyste : le plus de scores exacts trouvés sur la saison, au moins 2 ;
--    - Le Cerveau : le meilleur taux de bons résultats pronostiqués, au moins
--      5 pronostics joués. Les égalités partagent le titre.
-- 3. Archivage : les matchs jamais validés (à venir) sont annulés tout seuls
--    au lieu de bloquer l'archivage (donc la saison suivante). Une saison
--    archivée est déjà en lecture seule pour ses matchs ; les licences et
--    dépenses de licence le deviennent aussi (ZV10).
--
-- Les fonctions sont reprises de leur dernière définition ; le propriétaire
-- (club_scope) est conservé.

-- ---------------------------------------------------------------------------
-- 1. Bilan visible 30 jours après l'ouverture de la saison suivante
-- ---------------------------------------------------------------------------

create or replace function private.season_wrapped_current_season()
 returns table(season_id uuid, season_name text)
 language sql
 stable security definer
 set search_path to ''
as $function$
  select season.id, season.name
  from public.seasons season
  where season.status = 'archived'
    and season.name >= '2026-2027'
    and not exists (
      select 1
      from public.seasons other
      where other.status = 'open'
        and other.created_at <= now() - interval '30 days'
    )
  order by season.name desc
  limit 1;
$function$;

-- ---------------------------------------------------------------------------
-- 2. Titres de fin de saison : L'Analyste et Le Cerveau
-- ---------------------------------------------------------------------------

do $acl$
begin
  create temporary table _pbm_acl on commit drop as
  select p.oid::regprocedure::text as sig, a.grantee::regrole::text as role_name
  from pg_proc p
  cross join lateral aclexplode(p.proacl) a
  where p.oid in (
      'private.profile_badge_metrics(uuid)'::regprocedure,
      'public.profile_badge_metrics(uuid)'::regprocedure
    )
    and a.grantee <> 0
    and a.grantee <> p.proowner;
end;
$acl$;

drop function public.profile_badge_metrics(uuid);
drop function private.profile_badge_metrics(uuid);

CREATE OR REPLACE FUNCTION private.profile_badge_metrics(p_profile_id uuid)
 RETURNS TABLE(matches_played_season integer, wins_season integer, goals_season integer, clean_sheets_season integer, matches_played integer, wins integer, goals integer, doubles integer, max_match_goals integer, mvp integer, clean_sheets integer, pred_good_result integer, pred_exact_score integer, bet_against_grinta integer, seasons_complete integer, title_most_present integer, title_top_scorer integer, title_mvp_king integer, title_best_winrate integer, title_best_pred_match integer, assists_season integer, assists integer, max_match_assists integer, title_top_assists integer, title_best_pred_player integer, title_best_pred_overall integer)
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
          and lower(btrim(h.player_name)) in (
            select distinct lower(
              btrim(concat_ws(' ', sp.first_name, nullif(sp.last_name, '')))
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
      -- Traître : avoir prédit la défaite de l'AS Grinta ET qu'elle ait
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
  )
  select
    player.matches_played_season,
    player.wins_season,
    player.goals_season,
    player.clean_sheets_season,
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
    aw.title_best_pred_overall
  from player, hist, pmax, mpred_a, aw;
$function$;

alter function private.profile_badge_metrics(uuid) owner to club_scope;
revoke all on function private.profile_badge_metrics(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.profile_badge_metrics(p_profile_id uuid)
 RETURNS TABLE(matches_played_season integer, wins_season integer, goals_season integer, clean_sheets_season integer, matches_played integer, wins integer, goals integer, doubles integer, max_match_goals integer, mvp integer, clean_sheets integer, pred_good_result integer, pred_exact_score integer, bet_against_grinta integer, seasons_complete integer, title_most_present integer, title_top_scorer integer, title_mvp_king integer, title_best_winrate integer, title_best_pred_match integer, assists_season integer, assists integer, max_match_assists integer, title_top_assists integer, title_best_pred_player integer, title_best_pred_overall integer)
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

do $acl$
declare
  v_row record;
begin
  for v_row in select sig, role_name from _pbm_acl loop
    execute format('grant execute on function %s to %I', v_row.sig, v_row.role_name);
  end loop;
end;
$acl$;

CREATE OR REPLACE FUNCTION public.award_season_titles(p_season_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into public.season_awards(season_id, profile_id, award_type)
  with eligible_profiles as (
    select profile.id
    from public.profiles profile
    where not profile.is_test_account
  ),
  tot as (
    select count(*)::int as c
    from public.matches
    where season_id = p_season_id
      and status in ('termine', 'archive')
  ),
  sp_prof as (
    select player.id, player.profile_id
    from public.season_players player
    join eligible_profiles eligible on eligible.id = player.profile_id
    where player.season_id = p_season_id
      and player.profile_id is not null
  ),
  present as (
    select distinct spp.profile_id, u.match_id
    from sp_prof spp
    join lateral (
      select ma.match_id from public.match_attendance ma
        where ma.season_player_id = spp.id
      union
      select s.match_id from public.match_player_stats s
        where s.season_player_id = spp.id
      union
      select v.match_id from public.match_man_of_match v
        where v.season_player_id = spp.id
    ) u on true
    join public.matches m
      on m.id = u.match_id
     and m.season_id = p_season_id
     and m.status in ('termine', 'archive')
  ),
  played as (
    select pr.profile_id,
           count(*)::int as n,
           count(*) filter (where m.score_as_grinta > m.score_adverse)::int as w
    from present pr
    join public.matches m on m.id = pr.match_id
    group by pr.profile_id
  ),
  goals as (
    select spp.profile_id, sum(s.goals)::int as g
    from sp_prof spp
    join public.match_player_stats s on s.season_player_id = spp.id
    join public.matches m
      on m.id = s.match_id
     and m.season_id = p_season_id
     and m.status in ('termine', 'archive')
    group by spp.profile_id
  ),
  assists as (
    select spp.profile_id, sum(s.assists)::int as a
    from sp_prof spp
    join public.match_player_stats s on s.season_player_id = spp.id
    join public.matches m
      on m.id = s.match_id
     and m.season_id = p_season_id
     and m.status in ('termine', 'archive')
    group by spp.profile_id
  ),
  mvp as (
    select spp.profile_id, count(*)::int as c
    from sp_prof spp
    join public.match_man_of_match v on v.season_player_id = spp.id
    join public.matches m
      on m.id = v.match_id
     and m.season_id = p_season_id
     and m.status in ('termine', 'archive')
    group by spp.profile_id
  ),
  pmatch_pts as (
    select vp.profile_id, sum(vp.points)::numeric as pts
    from public.v_match_prediction_points vp
    join eligible_profiles eligible on eligible.id = vp.profile_id
    join public.matches m on m.id = vp.match_id and m.season_id = p_season_id
    group by vp.profile_id
  ),
  pmatch_cnt as (
    select mp.profile_id, count(*) filter (where mp.is_filled) as cnt
    from public.match_predictions mp
    join eligible_profiles eligible on eligible.id = mp.profile_id
    join public.matches m
      on m.id = mp.match_id
     and m.season_id = p_season_id
     and m.status in ('termine', 'archive')
    group by mp.profile_id
  ),
  pred_stats as (
    select mp.profile_id,
           count(*) filter (where mp.is_filled)::int as cnt,
           count(*) filter (
             where mp.is_filled
               and sign(mp.predicted_score_as_grinta - mp.predicted_score_adverse)
                 = sign(m.score_as_grinta - m.score_adverse)
           )::int as bons,
           count(*) filter (
             where mp.is_filled
               and mp.predicted_score_as_grinta = m.score_as_grinta
               and mp.predicted_score_adverse = m.score_adverse
           )::int as exacts
    from public.match_predictions mp
    join eligible_profiles eligible on eligible.id = mp.profile_id
    join public.matches m
      on m.id = mp.match_id
     and m.season_id = p_season_id
     and m.status in ('termine', 'archive')
     and m.score_as_grinta is not null
     and m.score_adverse is not null
    group by mp.profile_id
  ),
  w_complete as (
    select p.profile_id, 'season_complete'::text as at
    from played p, tot
    where tot.c > 0 and p.n = tot.c
  ),
  w_present as (
    select profile_id, 'most_present'
    from (select profile_id, rank() over (order by n desc) rk from played where n > 0) z
    where rk = 1
  ),
  w_scorer as (
    select profile_id, 'top_scorer'
    from (select profile_id, rank() over (order by g desc) rk from goals where g > 0) z
    where rk = 1
  ),
  w_passer as (
    select profile_id, 'top_assists'
    from (select profile_id, rank() over (order by a desc) rk from assists where a > 0) z
    where rk = 1
  ),
  w_mvp as (
    select profile_id, 'mvp_king'
    from (select profile_id, rank() over (order by c desc) rk from mvp where c > 0) z
    where rk = 1
  ),
  w_winrate as (
    select profile_id, 'best_winrate'
    from (
      select profile_id, rank() over (order by (w::numeric / n) desc) rk
      from played where n >= 5
    ) z
    where rk = 1
  ),
  w_pred_match as (
    select profile_id, 'best_pred_match'
    from (
      select pm.profile_id, rank() over (order by pm.pts desc) rk
      from pmatch_pts pm
      join pmatch_cnt pc on pc.profile_id = pm.profile_id
      where pc.cnt >= 5 and pm.pts > 0
    ) z
    where rk = 1
  ),
  -- L'Analyste : le plus de scores exacts trouvés sur la saison (au moins 2).
  w_pred_player as (
    select profile_id, 'best_pred_player'
    from (
      select ps.profile_id, rank() over (order by ps.exacts desc) rk
      from pred_stats ps
      where ps.exacts >= 2
    ) z
    where rk = 1
  ),
  -- Le Cerveau : le meilleur taux de bons résultats pronostiqués (au moins
  -- 5 pronostics joués, au moins un bon résultat).
  w_pred_overall as (
    select profile_id, 'best_pred_overall'
    from (
      select ps.profile_id,
             rank() over (order by (ps.bons::numeric / ps.cnt) desc) rk
      from pred_stats ps
      where ps.cnt >= 5 and ps.bons > 0
    ) z
    where rk = 1
  )
  select p_season_id, allw.profile_id, allw.at
  from (
    select * from w_complete
    union all select * from w_present
    union all select * from w_scorer
    union all select * from w_passer
    union all select * from w_mvp
    union all select * from w_winrate
    union all select * from w_pred_match
    union all select * from w_pred_player
    union all select * from w_pred_overall
  ) allw
  where allw.profile_id is not null
  on conflict (season_id, profile_id, award_type) do nothing;

  perform public.recalculate_all_badges();
end;
$function$;

-- Textes du catalogue de chaque club. Le cloisonnement impose de se placer
-- dans le club avant d'écrire ; un échec ne bloque pas la migration.
do $textes$
declare
  v_club record;
begin
  for v_club in
    select distinct badge.club_id
    from public.badges badge
    where badge.code in ('title_best_pred_player__1', 'title_best_pred_overall__1')
  loop
    begin
      perform set_config('app.club_id', v_club.club_id::text, true);
      update public.badges
      set description = 'Terminer une saison avec le plus de scores exacts trouvés en pronostic (au moins 2).'
      where club_id = v_club.club_id and code = 'title_best_pred_player__1';
      update public.badges
      set description = 'Terminer une saison avec le meilleur taux de bons résultats pronostiqués (au moins 5 pronostics joués).'
      where club_id = v_club.club_id and code = 'title_best_pred_overall__1';
    exception when others then
      raise notice 'Texte des badges non mis à jour pour le club % : %', v_club.club_id, sqlerrm;
    end;
  end loop;
end;
$textes$;

do $catalogue$
begin
  if to_regclass('private.badge_templates') is not null then
    update private.badge_templates
    set description = 'Terminer une saison avec le plus de scores exacts trouvés en pronostic (au moins 2).'
    where code = 'title_best_pred_player__1';
    update private.badge_templates
    set description = 'Terminer une saison avec le meilleur taux de bons résultats pronostiqués (au moins 5 pronostics joués).'
    where code = 'title_best_pred_overall__1';
  end if;
end;
$catalogue$;

-- ---------------------------------------------------------------------------
-- 3. Archivage : les matchs jamais validés sont clôturés, pas bloquants
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION private.assert_season_can_archive(p_season_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if p_season_id is null then
    raise exception 'Season id is required' using errcode = '22023';
  end if;

  -- A concurrent finalization/correction must finish before the archive reads
  -- match state and awards titles. The season row is already locked by the
  -- caller; these row locks close the opposite race on existing matches.
  perform 1
  from public.matches match
  where match.season_id = p_season_id
  for update;

  -- Un match jamais validé ne bloque plus l'archivage : il est clôturé
  -- (annulé) automatiquement, pour ne pas empêcher la saison suivante.
  -- Le drapeau lève seulement l'interdiction d'annuler un match dont le Live
  -- a démarré (voir private.guard_match_lifecycle_write).
  if exists (
    select 1
    from public.matches match
    where match.season_id = p_season_id
      and match.status not in ('termine', 'archive', 'annule')
  ) then
    perform set_config('as_grinta.auto_close_season', 'on', true);
    update public.matches
    set status = 'annule',
        updated_at = now()
    where season_id = p_season_id
      and status not in ('termine', 'archive', 'annule');
    perform set_config('as_grinta.auto_close_season', 'off', true);
  end if;

  if exists (
    select 1
    from public.matches match
    where match.season_id = p_season_id
      and match.status = 'termine'
      and private.match_postgame_correction_closes_at(match.id) > now()
  ) then
    raise exception
      'Une saison ne peut pas être archivée pendant une fenêtre de correction de match.'
      using errcode = '22023';
  end if;
end;
$function$;

comment on function private.assert_season_can_archive(uuid) is
  'Verrouille l''archivage contre les modifications de match, annule les matchs jamais validés et refuse l''archivage pendant une fenêtre de correction.';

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
     and coalesce(current_setting('as_grinta.auto_close_season', true), 'off') <> 'on'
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

-- ---------------------------------------------------------------------------
-- 4. Saison archivée : licences et dépenses de licence en lecture seule
-- ---------------------------------------------------------------------------

create or replace function private.guard_licence_saison_archivee()
 returns trigger
 language plpgsql
 set search_path to ''
as $function$
declare
  v_season uuid;
begin
  if tg_table_name = 'club_license_expenses' then
    v_season := coalesce(new.season_id, old.season_id);
  elsif tg_table_name = 'season_player_expense_payments' then
    select expense.season_id into v_season
    from public.club_license_expenses expense
    where expense.id = coalesce(new.expense_id, old.expense_id);
  else
    select player.season_id into v_season
    from public.season_players player
    where player.id = coalesce(new.season_player_id, old.season_player_id);
  end if;

  if exists (
    select 1 from public.seasons season
    where season.id = v_season and season.status = 'archived'
  ) then
    raise exception 'Une saison archivée est en lecture seule.'
      using errcode = '22023';
  end if;

  return coalesce(new, old);
end;
$function$;

revoke all on function private.guard_licence_saison_archivee() from public, anon, authenticated;

drop trigger if exists club_license_expenses_saison_archivee on public.club_license_expenses;
create trigger club_license_expenses_saison_archivee
  before insert or update or delete on public.club_license_expenses
  for each row execute function private.guard_licence_saison_archivee();

drop trigger if exists season_player_expense_payments_saison_archivee on public.season_player_expense_payments;
create trigger season_player_expense_payments_saison_archivee
  before insert or update or delete on public.season_player_expense_payments
  for each row execute function private.guard_licence_saison_archivee();

drop trigger if exists season_player_licenses_saison_archivee on public.season_player_licenses;
create trigger season_player_licenses_saison_archivee
  before insert or update or delete on public.season_player_licenses
  for each row execute function private.guard_licence_saison_archivee();

-- ---------------------------------------------------------------------------
-- 5. Titres des saisons déjà archivées : les deux nouveaux titres sont
--    décernés une fois (les autres sont déjà là, rien n'est modifié).
--    Un échec ici ne doit pas bloquer la migration.
-- ---------------------------------------------------------------------------

do $backfill$
declare
  v_season record;
begin
  for v_season in
    select season.id, season.club_id
    from public.seasons season
    where season.status = 'archived'
      and season.name >= '2026-2027'
  loop
    begin
      perform set_config('app.club_id', v_season.club_id::text, true);
      perform public.award_season_titles(v_season.id);
    exception when others then
      raise notice 'Titres non recalculés pour la saison % : %', v_season.id, sqlerrm;
    end;
  end loop;
end;
$backfill$;
