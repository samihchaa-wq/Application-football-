-- Les matchs passés comptent dans la saison de leur date.
--
-- Avant : un club arrivé en cours de saison pouvait ajouter ses matchs déjà
-- joués (à la main ou par fichier), mais ils ne comptaient que dans
-- « Toutes » et sur la fiche du joueur. « Actuelle », les badges et les
-- titres de la saison les ignoraient. De plus :
--   * « Équipe / Précédente » restait vide après l'import de la saison
--     dernière, alors que « Joueurs / Précédente » se remplissait ;
--   * un gardien inscrit après l'import apparaissait deux fois dans
--     « Toutes », et sa fiche restait vide ;
--   * pour un club dont l'application connaît d'anciennes saisons vides,
--     ajouter un seul match passé vidait « Précédente » ;
--   * le même geste effaçait les buts et hommes du match des anciens matchs
--     officiels sans score connu, et classait « gardien » un joueur de champ
--     qui avait dépanné une seule fois dans les buts ;
--   * un fichier tapé sans accents (« Theo ») ne se reliait pas au joueur
--     de l'effectif (« Théo ») : deux lignes pour une seule personne.
--
-- Un match n'est jamais compté deux fois : l'ajout et l'import refusent déjà
-- un match présent au calendrier de l'application. Aucune donnée n'est
-- réécrite ici ; sans match passé dans une saison suivie, rien ne change.

-- ---------------------------------------------------------------------------
-- 0. Un même nom, à la casse, aux accents, aux tirets et aux apostrophes près
-- ---------------------------------------------------------------------------
-- Même règle dans l'application : nameKey() de lib/core/utils/name_compare.dart.
create function private.fold_name(p_name text)
returns text
language sql
immutable
strict
parallel safe
set search_path to ''
as $function$
  select btrim(regexp_replace(
    translate(
      replace(replace(replace(
        regexp_replace(normalize(lower(p_name), NFD), '[\u0300-\u036f]', '', 'g'),
        'œ', 'oe'), 'æ', 'ae'), 'ß', 'ss'),
      'đħıłøŧ’', 'dhilot'''),
    '[\s\u00a0\u202f\u2010-\u2015-]+', ' ', 'g'));
$function$;

alter function private.fold_name(text) owner to club_scope;
revoke all on function private.fold_name(text) from public, anon;
-- Appelée par les vues de statistiques, avec les droits de la personne connectée.
grant execute on function private.fold_name(text) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 1. Les matchs passés d'une saison, reliés à son effectif
-- ---------------------------------------------------------------------------
create function private.archive_season_results(p_season_id uuid)
returns table (
  match_id uuid,
  match_date date,
  goals_for integer,
  goals_against integer
)
language sql
stable
security definer
set search_path to ''
as $function$
  select score.id, score.match_date,
    score.score_as_grinta::integer, score.score_adverse::integer
  from public.seasons season
  join public.historical_match_scores score
    on score.match_date between season.starts_on and season.ends_on
  where season.id = p_season_id
    -- Une personne connectée doit avoir un compte validé ; les calculs
    -- automatiques (titres, badges) n'ont pas d'utilisateur.
    and ((select private.uid()) is null or (select private.is_active_profile()));
$function$;

-- Même joueur : même identité ; à défaut, seul joueur de l'effectif à porter
-- ce nom (il s'est inscrit après l'import). Deux homonymes : on ne devine pas.
create function private.archive_season_totals(p_season_id uuid)
returns table (
  season_player_id uuid,
  matches_played integer,
  wins integer,
  draws integer,
  losses integer,
  goals integer,
  hdm integer,
  clean_sheets integer,
  team_clean_sheets integer
)
language sql
stable
security definer
set search_path to ''
as $function$
  with line as (
    select player.player_id,
      private.fold_name(player.source_name) as name_key,
      player.goals, player.is_motm,
      coalesce(player.is_goalkeeper, false) as in_goal,
      result.goals_for, result.goals_against
    from private.archive_season_results(p_season_id) result
    join public.historical_match_players player
      on player.match_id = result.match_id
  ),
  roster as (
    select sp.id, sp.player_id, sp.is_active, named.name_key,
      count(*) over (partition by named.name_key) as namesakes
    from public.season_players sp
    cross join lateral (
      select private.fold_name(
        concat_ws(' ', sp.first_name, nullif(sp.last_name, ''))
      ) as name_key
    ) named
    where sp.season_id = p_season_id
      and not sp.is_coach
  ),
  identity as (
    select distinct on (roster.player_id) roster.player_id, roster.id
    from roster
    order by roster.player_id, roster.is_active desc, roster.id
  )
  select coalesce(identity.id, namesake.id),
    count(*)::integer,
    count(*) filter (where line.goals_for > line.goals_against)::integer,
    count(*) filter (where line.goals_for = line.goals_against)::integer,
    count(*) filter (where line.goals_for < line.goals_against)::integer,
    coalesce(sum(line.goals), 0)::integer,
    count(*) filter (where line.is_motm)::integer,
    count(*) filter (where line.goals_against = 0 and line.in_goal)::integer,
    count(*) filter (where line.goals_against = 0)::integer
  from line
  left join identity on identity.player_id = line.player_id
  left join roster namesake
    on identity.id is null
   and namesake.name_key = line.name_key
   and namesake.namesakes = 1
  where coalesce(identity.id, namesake.id) is not null
    and ((select private.uid()) is null or (select private.is_active_profile()))
  group by coalesce(identity.id, namesake.id);
$function$;

alter function private.archive_season_results(uuid) owner to club_scope;
alter function private.archive_season_totals(uuid) owner to club_scope;
revoke all on function private.archive_season_results(uuid) from public, anon;
revoke all on function private.archive_season_totals(uuid) from public, anon;
-- Les vues de statistiques s'exécutent avec les droits de la personne
-- connectée ; le schéma « private » n'est pas exposé par l'API.
grant execute on function private.archive_season_results(uuid) to authenticated, service_role;
grant execute on function private.archive_season_totals(uuid) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2. Calcul des archives : « Précédente » = la saison que l'écran affiche,
--    et une ligne « Précédente » aussi pour l'équipe
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION private.rebuild_historical_statistics()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_before_app text;
  v_previous_season text;
  v_through_season text;
begin
  -- La saison précédant la première saison suivie dans l'application.
  select (min(substring(season.name from 1 for 4)::integer) - 1)
         || '-' || min(substring(season.name from 1 for 4)::integer)
    into v_before_app
  from public.seasons season;

  -- Celle que les écrans appellent « Précédente » : juste avant la saison
  -- ouverte ; entre deux saisons, la dernière clôturée.
  select coalesce(
    (select (substring(season.name from 1 for 4)::integer - 1)
            || '-' || substring(season.name from 1 for 4)
     from public.seasons season
     where season.status = 'open'
     order by season.name desc
     limit 1),
    (select max(season.name) from public.seasons season)
  ) into v_previous_season;

  delete from public.historical_player_statistics
  where club_id = (select private.current_club_id());

  -- Une ligne par joueur et par période : toutes les archives, puis la
  -- seule saison précédant l'application.
  with match_row as (
    select score.id, score.match_date,
      score.score_as_grinta as goals_for,
      score.score_adverse as goals_against,
      private.history_season_name(score.match_date) as season_name
    from public.historical_match_scores score
  ),
  scope_row as (
    select 'all_time'::text as scope, null::text as season_name
    union all
    select 'previous', v_previous_season where v_previous_season is not null
  ),
  -- Calculé une seule fois : relu pour chaque présence, il rendait un gros
  -- import (350 matchs, 125 joueurs) plus long que la limite de 8 secondes.
  identity as materialized (
    select player.id as player_id,
      coalesce(
        (select nullif(btrim(concat_ws(' ', sp.first_name, nullif(sp.last_name, ''))), '')
         from public.season_players sp
         where sp.player_id = player.id
         order by sp.joined_at desc limit 1),
        nullif(btrim(player.display_name), '')
      ) as full_name,
      (select sp.is_goalkeeper from public.season_players sp
       where sp.player_id = player.id
       order by sp.joined_at desc limit 1) as roster_goalkeeper,
      (select profile.id from public.profiles profile
       where profile.player_id = player.id
       order by profile.created_at limit 1) as profile_id
    from public.players player
  ),
  -- Matchs officiels dont le score est inconnu : leurs buts et hommes du
  -- match comptent, sans match joué, comme sur la fiche du joueur.
  unscored as (
    select scope.scope, contribution.player_id,
      sum(contribution.goals)::integer as goals,
      count(*) filter (where contribution.is_motm)::integer as hdm
    from public.historical_unscored_match_contributions contribution
    join scope_row scope
      on scope.season_name is null
      or scope.season_name = private.history_season_name(contribution.match_date)
    group by scope.scope, contribution.player_id
  ),
  per_player as (
    select scope.scope, scope.season_name, hmp.player_id,
      coalesce(max(identity.full_name), min(hmp.source_name)) as player_name,
      -- Hors effectif : gardien s'il était dans les buts plus d'une fois sur
      -- deux. Un joueur de champ dépanne parfois.
      coalesce(
        bool_or(identity.roster_goalkeeper),
        2 * count(*) filter (where hmp.is_goalkeeper)
          > count(*) filter (where hmp.is_goalkeeper is not null)
      ) as is_goalkeeper,
      max(identity.profile_id::text)::uuid as profile_id,
      count(*)::integer as matches_played,
      count(*) filter (where m.goals_for > m.goals_against)::integer as wins,
      count(*) filter (where m.goals_for = m.goals_against)::integer as draws,
      count(*) filter (where m.goals_for < m.goals_against)::integer as losses,
      (coalesce(sum(hmp.goals), 0) + coalesce(max(unscored.goals), 0))::integer as goals,
      (count(*) filter (where hmp.is_motm) + coalesce(max(unscored.hdm), 0))::integer as hdm,
      count(*) filter (where m.goals_against = 0 and coalesce(hmp.is_goalkeeper, false))::integer as keeper_clean_sheets,
      count(*) filter (where m.goals_against = 0)::integer as team_clean_sheets
    from public.historical_match_players hmp
    join match_row m on m.id = hmp.match_id
    join scope_row scope
      on scope.season_name is null or scope.season_name = m.season_name
    left join identity on identity.player_id = hmp.player_id
    left join unscored
      on unscored.scope = scope.scope and unscored.player_id = hmp.player_id
    group by scope.scope, scope.season_name, hmp.player_id
  ),
  named as (
    select per_player.*,
      -- Deux joueurs du même nom : le second est distingué, la ligne de
      -- statistiques exige un nom unique par période.
      case when row_number() over (
        partition by scope, private.fold_name(player_name) order by matches_played desc, player_id
      ) = 1 then player_name
      else player_name || ' (' || row_number() over (
        partition by scope, private.fold_name(player_name) order by matches_played desc, player_id
      ) || ')' end as unique_name
    from per_player
  )
  insert into public.historical_player_statistics (
    scope, season_name, display_rank, player_name, is_goalkeeper,
    matches_played, wins, draws, losses, goals, hdm, clean_sheets,
    team_clean_sheets, profile_id, player_id, source_label
  )
  select scope, season_name,
    rank() over (
      partition by scope, is_goalkeeper
      order by case when is_goalkeeper then keeper_clean_sheets else goals end desc
    )::integer,
    unique_name, is_goalkeeper,
    matches_played, wins, draws, losses, goals, hdm,
    case when is_goalkeeper then keeper_clean_sheets else 0 end,
    team_clean_sheets, profile_id, player_id, 'saisie_administrateur'
  from named;

  -- Bilan d'équipe des archives : sert de point de départ aux statistiques
  -- « Toutes saisons », complété ensuite par les saisons de l'application.
  delete from public.historical_team_statistics
  where club_id = (select private.current_club_id());

  select private.history_season_name(max(score.match_date))
    into v_through_season
  from public.historical_match_scores score;

  if v_through_season is null then
    return;
  end if;

  -- Le référentiel toutes saisons doit inclure aussi les matchs de
  -- l'application pendant une saison où l'on a importé des archives.
  -- La période de référence reste la veille de la première saison suivie.
  if v_before_app is not null
     and v_through_season > v_before_app then
    v_through_season := v_before_app;
  end if;

  -- Une ligne pour toutes les archives, une pour la seule saison précédente
  -- (seulement si on y a des matchs).
  with period(scope, through_season, season_name) as (
    select 'all_time'::text, v_through_season, null::text
    union all
    select 'previous', v_previous_season, v_previous_season
    where v_previous_season is not null
  ),
  ordered as (
    select period.scope, period.through_season, score.id, score.match_date,
      score.score_as_grinta as goals_for,
      score.score_adverse as goals_against,
      score.score_as_grinta - score.score_adverse as margin,
      case
        when score.score_as_grinta > score.score_adverse then 'V'
        when score.score_as_grinta = score.score_adverse then 'N'
        else 'D'
      end as result,
      row_number() over (
        partition by period.scope
        order by score.match_date, score.match_time nulls first, score.id
      ) as seq
    from period
    join public.historical_match_scores score
      on period.season_name is null
      or period.season_name = private.history_season_name(score.match_date)
  ),
  kinds as (
    select kind, ordered.*,
      case kind
        when 'win' then result = 'V'
        when 'unbeaten' then result in ('V', 'N')
        when 'loss' then result = 'D'
        else result in ('N', 'D')
      end as qualifies
    from ordered
    cross join (values ('win'), ('unbeaten'), ('loss'), ('winless')) as k(kind)
  ),
  islands as (
    select scope, kind, match_date,
      seq - row_number() over (partition by scope, kind order by seq) as island
    from kinds
    where qualifies
  ),
  streaks as (
    select scope, kind, count(*)::integer as streak_length,
      min(match_date) as start_date, max(match_date) as end_date,
      row_number() over (
        partition by scope, kind order by count(*) desc, max(match_date) desc
      ) as streak_rank
    from islands
    group by scope, kind, island
  ),
  best as (
    select scope, kind, streak_length, start_date, end_date
    from streaks where streak_rank = 1
  ),
  recent as (
    select scope, array_agg(result order by seq) as results
    from (
      select scope, result, seq,
        row_number() over (partition by scope order by seq desc) as recent_rank
      from ordered
    ) ranked
    where recent_rank <= 6
    group by scope
  ),
  margins as (
    select scope, jsonb_object_agg(margin::text, cnt order by margin) as distribution
    from (
      select scope, margin, count(*)::integer as cnt
      from ordered group by scope, margin
    ) m
    group by scope
  )
  insert into public.historical_team_statistics (
    scope, through_season, matches_played, wins, draws, losses,
    goals_for, goals_against,
    best_win_streak, best_win_start, best_win_end,
    best_unbeaten_streak, best_unbeaten_start, best_unbeaten_end,
    worst_loss_streak, worst_loss_start, worst_loss_end,
    worst_winless_streak, worst_winless_start, worst_winless_end,
    recent_results, score_margin_distribution, updated_at
  )
  select ordered.scope, ordered.through_season,
    count(*)::integer,
    count(*) filter (where ordered.result = 'V')::integer,
    count(*) filter (where ordered.result = 'N')::integer,
    count(*) filter (where ordered.result = 'D')::integer,
    sum(ordered.goals_for)::integer,
    sum(ordered.goals_against)::integer,
    coalesce((select streak_length from best where best.scope = ordered.scope and kind = 'win'), 0),
    (select start_date from best where best.scope = ordered.scope and kind = 'win'),
    (select end_date from best where best.scope = ordered.scope and kind = 'win'),
    coalesce((select streak_length from best where best.scope = ordered.scope and kind = 'unbeaten'), 0),
    (select start_date from best where best.scope = ordered.scope and kind = 'unbeaten'),
    (select end_date from best where best.scope = ordered.scope and kind = 'unbeaten'),
    coalesce((select streak_length from best where best.scope = ordered.scope and kind = 'loss'), 0),
    (select start_date from best where best.scope = ordered.scope and kind = 'loss'),
    (select end_date from best where best.scope = ordered.scope and kind = 'loss'),
    coalesce((select streak_length from best where best.scope = ordered.scope and kind = 'winless'), 0),
    (select start_date from best where best.scope = ordered.scope and kind = 'winless'),
    (select end_date from best where best.scope = ordered.scope and kind = 'winless'),
    (select results from recent where recent.scope = ordered.scope),
    (select distribution from margins where margins.scope = ordered.scope),
    now()
  from ordered
  group by ordered.scope, ordered.through_season;
end;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Statistiques des joueurs
-- ---------------------------------------------------------------------------
create or replace view public.v_statistics_players
with (security_invoker = true) as
with open_season AS (
         SELECT v_statistics_season_periods.season_id AS id,
            v_statistics_season_periods.period_label AS name
           FROM v_statistics_season_periods
          WHERE v_statistics_season_periods.period_key = 'current'::text
        ), prev_ref AS (
         SELECT v_statistics_season_periods.season_id AS id,
            v_statistics_season_periods.period_label AS name
           FROM v_statistics_season_periods
          WHERE v_statistics_season_periods.period_key = 'previous'::text
        ), app_present AS (
         SELECT present.match_id,
            present.season_player_id,
            m.season_id,
            m.score_as_grinta,
            m.score_adverse
           FROM ( SELECT match_attendance.match_id,
                    match_attendance.season_player_id
                   FROM match_attendance
                UNION
                 SELECT match_player_stats.match_id,
                    match_player_stats.season_player_id
                   FROM match_player_stats
                UNION
                 SELECT match_man_of_match.match_id,
                    match_man_of_match.season_player_id
                   FROM match_man_of_match) present
             JOIN matches m ON m.id = present.match_id AND (m.status = ANY (ARRAY['termine'::text, 'archive'::text]))
        ), app_results AS (
         SELECT app_present.season_player_id,
            count(*)::integer AS matches_played,
            count(*) FILTER (WHERE app_present.score_as_grinta > app_present.score_adverse)::integer AS wins,
            count(*) FILTER (WHERE app_present.score_as_grinta = app_present.score_adverse)::integer AS draws,
            count(*) FILTER (WHERE app_present.score_as_grinta < app_present.score_adverse)::integer AS losses,
            count(*) FILTER (WHERE app_present.score_adverse = 0)::integer AS team_clean_sheets
           FROM app_present
          GROUP BY app_present.season_player_id
        ), app_pstats AS (
         SELECT st.season_player_id,
            COALESCE(sum(st.goals), 0::bigint)::integer AS goals,
            COALESCE(sum(st.assists), 0::bigint)::integer AS assists,
            count(*) FILTER (WHERE st.clean_sheet)::integer AS clean_sheets
           FROM match_player_stats st
             JOIN matches m ON m.id = st.match_id AND (m.status = ANY (ARRAY['termine'::text, 'archive'::text]))
          GROUP BY st.season_player_id
        ), app_mvp AS (
         SELECT mvp.season_player_id,
            count(DISTINCT mvp.match_id)::integer AS hdm
           FROM match_man_of_match mvp
             JOIN matches m ON m.id = mvp.match_id AND (m.status = ANY (ARRAY['termine'::text, 'archive'::text]))
          GROUP BY mvp.season_player_id
        ), app_season_player AS (
         SELECT sp.id AS season_player_id,
            sp.season_id,
            sp.profile_id,
            sp."position" AS display_order,
            concat_ws(' '::text, sp.first_name, NULLIF(sp.last_name, ''::text)) AS full_name,
            sp.is_goalkeeper,
            sp.is_active,
            COALESCE(r.matches_played, 0) AS matches_played,
            COALESCE(r.wins, 0) AS wins,
            COALESCE(r.draws, 0) AS draws,
            COALESCE(r.losses, 0) AS losses,
            COALESCE(g.goals, 0) AS goals,
            COALESCE(g.assists, 0) AS assists,
            COALESCE(mv.hdm, 0) AS hdm,
            COALESCE(g.clean_sheets, 0) AS clean_sheets,
            COALESCE(r.team_clean_sheets, 0) AS team_clean_sheets,
                CASE
                    WHEN sp.is_goalkeeper THEN COALESCE(g.clean_sheets, 0)
                    ELSE COALESCE(g.goals, 0)
                END AS ranking_metric
           FROM season_players sp
             LEFT JOIN app_results r ON r.season_player_id = sp.id
             LEFT JOIN app_pstats g ON g.season_player_id = sp.id
             LEFT JOIN app_mvp mv ON mv.season_player_id = sp.id
          WHERE NOT sp.is_coach
        ), roster_position AS (
         -- Le poste de l'effectif fait foi : un gardien inscrit après l'import
         -- de ses anciens matchs reste une seule et même personne.
         -- Son nom aussi, s'il est écrit autrement dans les anciens matchs.
         SELECT private.fold_name(asp.full_name) AS name_key,
            (array_agg(asp.full_name ORDER BY season.name DESC, asp.is_active DESC, asp.season_player_id))[1] AS full_name,
            bool_or(asp.is_goalkeeper) AS is_goalkeeper
           FROM app_season_player asp
             JOIN seasons season ON season.id = asp.season_id
          GROUP BY (private.fold_name(asp.full_name))
         HAVING bool_or(asp.is_goalkeeper) = bool_and(asp.is_goalkeeper)
        ), shown_season_player AS (
         -- Saison affichée = matchs de l'application + matchs passés ajoutés.
         SELECT asp.season_id,
            asp.profile_id,
            asp.display_order,
            asp.full_name,
            asp.is_goalkeeper,
            asp.is_active,
            asp.matches_played + COALESCE(past.matches_played, 0) AS matches_played,
            asp.wins + COALESCE(past.wins, 0) AS wins,
            asp.draws + COALESCE(past.draws, 0) AS draws,
            asp.losses + COALESCE(past.losses, 0) AS losses,
            asp.goals + COALESCE(past.goals, 0) AS goals,
            asp.assists,
            asp.hdm + COALESCE(past.hdm, 0) AS hdm,
            asp.clean_sheets + COALESCE(past.clean_sheets, 0) AS clean_sheets,
            asp.team_clean_sheets + COALESCE(past.team_clean_sheets, 0) AS team_clean_sheets,
            asp.ranking_metric +
                CASE
                    WHEN asp.is_goalkeeper THEN COALESCE(past.clean_sheets, 0)
                    ELSE COALESCE(past.goals, 0)
                END AS ranking_metric
           FROM v_statistics_season_periods period
             JOIN app_season_player asp ON asp.season_id = period.season_id
             LEFT JOIN LATERAL private.archive_season_totals(period.season_id) past(season_player_id, matches_played, wins, draws, losses, goals, hdm, clean_sheets, team_clean_sheets) ON past.season_player_id = asp.season_player_id
        ), prev_has_app AS (
         SELECT (EXISTS ( SELECT 1
                   FROM app_season_player asp
                     JOIN prev_ref pr ON pr.id = asp.season_id)) AS has_app
        ), current_ranked AS (
         SELECT 'current'::text AS period_key,
            os.name AS period_label,
            rank() OVER (PARTITION BY asp.is_goalkeeper ORDER BY asp.ranking_metric DESC)::integer AS display_rank,
            COALESCE(asp.display_order, 9999) AS display_order,
            asp.full_name AS player_name,
            asp.is_goalkeeper,
            asp.matches_played,
            asp.wins,
            asp.draws,
            asp.losses,
            asp.goals,
            asp.assists,
            asp.hdm,
            asp.clean_sheets,
            asp.profile_id,
            asp.team_clean_sheets,
            NULL::uuid AS archive_player_id,
            asp.full_name AS app_full_name
           FROM shown_season_player asp
             JOIN open_season os ON os.id = asp.season_id
          WHERE asp.is_active
        ), previous_from_app AS (
         SELECT 'previous'::text AS period_key,
            pr.name AS period_label,
            rank() OVER (PARTITION BY asp.is_goalkeeper ORDER BY asp.ranking_metric DESC)::integer AS display_rank,
            COALESCE(asp.display_order, 9999) AS display_order,
            asp.full_name AS player_name,
            asp.is_goalkeeper,
            asp.matches_played,
            asp.wins,
            asp.draws,
            asp.losses,
            asp.goals,
            asp.assists,
            asp.hdm,
            asp.clean_sheets,
            asp.profile_id,
            asp.team_clean_sheets,
            NULL::uuid AS archive_player_id,
            asp.full_name AS app_full_name
           FROM shown_season_player asp
             JOIN prev_ref pr ON pr.id = asp.season_id
             CROSS JOIN prev_has_app ph
          WHERE ph.has_app
        ), previous_from_import AS (
         SELECT 'previous'::text AS period_key,
            h.season_name AS period_label,
            h.display_rank,
            h.display_rank AS display_order,
            COALESCE(rp.full_name, h.player_name) AS player_name,
            COALESCE(rp.is_goalkeeper, h.is_goalkeeper) AS is_goalkeeper,
            h.matches_played,
            h.wins,
            h.draws,
            h.losses,
            h.goals,
            0 AS assists,
            h.hdm,
            COALESCE(h.clean_sheets, 0) AS clean_sheets,
            h.profile_id,
            COALESCE(h.team_clean_sheets, 0) AS team_clean_sheets,
            h.player_id AS archive_player_id,
            NULL::text AS app_full_name
           FROM historical_player_statistics h
             CROSS JOIN prev_has_app ph
             LEFT JOIN roster_position rp ON rp.name_key = private.fold_name(h.player_name)
          WHERE h.scope = 'previous'::text AND NOT ph.has_app
        ), historical_all_time AS (
         SELECT h.player_id,
            private.fold_name(h.player_name) AS name_key,
            COALESCE(rp.full_name, h.player_name) AS player_name,
            h.profile_id,
            COALESCE(rp.is_goalkeeper, h.is_goalkeeper) AS is_goalkeeper,
            h.matches_played,
            h.wins,
            h.draws,
            h.losses,
            h.goals,
            h.hdm,
            COALESCE(h.clean_sheets, 0) AS clean_sheets,
            COALESCE(h.team_clean_sheets, 0) AS team_clean_sheets
           FROM historical_player_statistics h
             LEFT JOIN roster_position rp ON rp.name_key = private.fold_name(h.player_name)
          WHERE h.scope = 'all_time'::text
        ), app_all AS (
         -- Un joueur réinscrit avec une autre orthographe reste une seule
         -- personne ; la dernière saison donne le nom affiché.
         SELECT private.fold_name(app_season_player.full_name) AS name_key,
            (array_agg(app_season_player.full_name ORDER BY season.name DESC, app_season_player.is_active DESC, app_season_player.season_player_id))[1] AS full_name,
            app_season_player.is_goalkeeper,
            max(app_season_player.profile_id::text)::uuid AS profile_id,
            sum(app_season_player.matches_played)::integer AS matches_played,
            sum(app_season_player.wins)::integer AS wins,
            sum(app_season_player.draws)::integer AS draws,
            sum(app_season_player.losses)::integer AS losses,
            sum(app_season_player.goals)::integer AS goals,
            sum(app_season_player.assists)::integer AS assists,
            sum(app_season_player.hdm)::integer AS hdm,
            sum(app_season_player.clean_sheets)::integer AS clean_sheets,
            sum(app_season_player.team_clean_sheets)::integer AS team_clean_sheets
           FROM app_season_player
             JOIN seasons season ON season.id = app_season_player.season_id
          GROUP BY (private.fold_name(app_season_player.full_name)), app_season_player.is_goalkeeper
         HAVING sum(app_season_player.matches_played) > 0
        ), all_time_combined AS (
         SELECT COALESCE(app.full_name, history.player_name) AS player_name,
            COALESCE(history.profile_id, app.profile_id) AS profile_id,
            COALESCE(history.is_goalkeeper, app.is_goalkeeper) AS is_goalkeeper,
            COALESCE(history.matches_played, 0) + COALESCE(app.matches_played, 0) AS matches_played,
            COALESCE(history.wins, 0) + COALESCE(app.wins, 0) AS wins,
            COALESCE(history.draws, 0) + COALESCE(app.draws, 0) AS draws,
            COALESCE(history.losses, 0) + COALESCE(app.losses, 0) AS losses,
            COALESCE(history.goals, 0) + COALESCE(app.goals, 0) AS goals,
            COALESCE(app.assists, 0) AS assists,
            COALESCE(history.hdm, 0) + COALESCE(app.hdm, 0) AS hdm,
            COALESCE(history.clean_sheets, 0) + COALESCE(app.clean_sheets, 0) AS clean_sheets,
            COALESCE(history.team_clean_sheets, 0) + COALESCE(app.team_clean_sheets, 0) AS team_clean_sheets,
            history.player_id AS archive_player_id,
            app.full_name AS app_full_name
           FROM historical_all_time history
             FULL JOIN app_all app ON history.name_key = app.name_key AND history.is_goalkeeper = app.is_goalkeeper
        ), all_time_ranked AS (
         SELECT 'all_time'::text AS period_key,
            'Toutes saisons'::text AS period_label,
            rank() OVER (PARTITION BY all_time_combined.is_goalkeeper ORDER BY all_time_combined.matches_played DESC, all_time_combined.goals DESC, all_time_combined.player_name)::integer AS display_rank,
            rank() OVER (PARTITION BY all_time_combined.is_goalkeeper ORDER BY all_time_combined.matches_played DESC, all_time_combined.goals DESC, all_time_combined.player_name)::integer AS display_order,
            all_time_combined.player_name,
            all_time_combined.is_goalkeeper,
            all_time_combined.matches_played,
            all_time_combined.wins,
            all_time_combined.draws,
            all_time_combined.losses,
            all_time_combined.goals,
            all_time_combined.assists,
            all_time_combined.hdm,
            all_time_combined.clean_sheets,
            all_time_combined.profile_id,
            all_time_combined.team_clean_sheets,
            all_time_combined.archive_player_id,
            all_time_combined.app_full_name
           FROM all_time_combined
        )
 SELECT current_ranked.period_key,
    current_ranked.period_label,
    current_ranked.display_rank,
    current_ranked.display_order,
    current_ranked.player_name,
    current_ranked.is_goalkeeper,
    current_ranked.matches_played,
    current_ranked.wins,
    current_ranked.draws,
    current_ranked.losses,
    current_ranked.goals,
    current_ranked.hdm,
    current_ranked.clean_sheets,
    current_ranked.profile_id,
    current_ranked.team_clean_sheets,
    current_ranked.assists,
    current_ranked.archive_player_id,
    current_ranked.app_full_name
   FROM current_ranked
UNION ALL
 SELECT previous_from_app.period_key,
    previous_from_app.period_label,
    previous_from_app.display_rank,
    previous_from_app.display_order,
    previous_from_app.player_name,
    previous_from_app.is_goalkeeper,
    previous_from_app.matches_played,
    previous_from_app.wins,
    previous_from_app.draws,
    previous_from_app.losses,
    previous_from_app.goals,
    previous_from_app.hdm,
    previous_from_app.clean_sheets,
    previous_from_app.profile_id,
    previous_from_app.team_clean_sheets,
    previous_from_app.assists,
    previous_from_app.archive_player_id,
    previous_from_app.app_full_name
   FROM previous_from_app
UNION ALL
 SELECT previous_from_import.period_key,
    previous_from_import.period_label,
    previous_from_import.display_rank,
    previous_from_import.display_order,
    previous_from_import.player_name,
    previous_from_import.is_goalkeeper,
    previous_from_import.matches_played,
    previous_from_import.wins,
    previous_from_import.draws,
    previous_from_import.losses,
    previous_from_import.goals,
    previous_from_import.hdm,
    previous_from_import.clean_sheets,
    previous_from_import.profile_id,
    previous_from_import.team_clean_sheets,
    previous_from_import.assists,
    previous_from_import.archive_player_id,
    previous_from_import.app_full_name
   FROM previous_from_import
UNION ALL
 SELECT all_time_ranked.period_key,
    all_time_ranked.period_label,
    all_time_ranked.display_rank,
    all_time_ranked.display_order,
    all_time_ranked.player_name,
    all_time_ranked.is_goalkeeper,
    all_time_ranked.matches_played,
    all_time_ranked.wins,
    all_time_ranked.draws,
    all_time_ranked.losses,
    all_time_ranked.goals,
    all_time_ranked.hdm,
    all_time_ranked.clean_sheets,
    all_time_ranked.profile_id,
    all_time_ranked.team_clean_sheets,
    all_time_ranked.assists,
    all_time_ranked.archive_player_id,
    all_time_ranked.app_full_name
   FROM all_time_ranked;

alter view public.v_statistics_players owner to club_scope;

-- ---------------------------------------------------------------------------
-- 4. Statistiques de l'équipe
-- ---------------------------------------------------------------------------
create or replace view public.v_statistics_team_dynamic_base
with (security_invoker = true) as
with open_season AS (
         SELECT v_statistics_season_periods.season_id AS id,
            v_statistics_season_periods.period_label AS name
           FROM v_statistics_season_periods
          WHERE v_statistics_season_periods.period_key = 'current'::text
        ), previous_season AS (
         SELECT v_statistics_season_periods.season_id AS id,
            v_statistics_season_periods.period_label AS name
           FROM v_statistics_season_periods
          WHERE v_statistics_season_periods.period_key = 'previous'::text
        ), baseline AS (
         SELECT historical_team_statistics.scope,
            historical_team_statistics.through_season,
            historical_team_statistics.matches_played,
            historical_team_statistics.wins,
            historical_team_statistics.draws,
            historical_team_statistics.losses,
            historical_team_statistics.goals_for,
            historical_team_statistics.goals_against,
            historical_team_statistics.best_win_streak,
            historical_team_statistics.best_win_start,
            historical_team_statistics.best_win_end,
            historical_team_statistics.best_unbeaten_streak,
            historical_team_statistics.best_unbeaten_start,
            historical_team_statistics.best_unbeaten_end,
            historical_team_statistics.worst_loss_streak,
            historical_team_statistics.worst_loss_start,
            historical_team_statistics.worst_loss_end,
            historical_team_statistics.worst_winless_streak,
            historical_team_statistics.worst_winless_start,
            historical_team_statistics.worst_winless_end,
            historical_team_statistics.updated_at
           FROM historical_team_statistics
          WHERE historical_team_statistics.scope = 'all_time'::text
        ), scored_matches AS (
         SELECT m.id,
            m.season_id,
            s.name AS season_name,
            m.match_date,
            m.score_as_grinta AS goals_for,
            m.score_adverse AS goals_against,
            m.score_as_grinta - m.score_adverse AS margin,
                CASE
                    WHEN m.score_as_grinta > m.score_adverse THEN 'V'::text
                    WHEN m.score_as_grinta = m.score_adverse THEN 'N'::text
                    ELSE 'D'::text
                END AS result
           FROM matches m
             JOIN seasons s ON s.id = m.season_id
          WHERE (m.status = ANY (ARRAY['termine'::text, 'archive'::text])) AND m.score_as_grinta IS NOT NULL AND m.score_adverse IS NOT NULL
        ), period_refs AS (
         SELECT 'current'::text AS period_key,
            current.id AS season_id,
            current.name AS period_label
           FROM open_season current
        UNION ALL
         SELECT 'previous'::text AS text,
            previous.id,
            previous.name
           FROM previous_season previous
        ), period_matches AS (
         -- Saison affichée = matchs de l'application + matchs passés ajoutés.
         SELECT refs.period_key,
            matches.id,
            matches.match_date,
            matches.goals_for,
            matches.goals_against,
            matches.margin,
            matches.result
           FROM period_refs refs
             JOIN scored_matches matches ON matches.season_id = refs.season_id
        UNION ALL
         SELECT refs.period_key,
            past.match_id,
            past.match_date,
            past.goals_for,
            past.goals_against,
            past.goals_for - past.goals_against,
                CASE
                    WHEN past.goals_for > past.goals_against THEN 'V'::text
                    WHEN past.goals_for = past.goals_against THEN 'N'::text
                    ELSE 'D'::text
                END
           FROM period_refs refs
             CROSS JOIN LATERAL private.archive_season_results(refs.season_id) past(match_id, match_date, goals_for, goals_against)
        ), period_totals AS (
         SELECT refs.period_key,
            refs.period_label,
            count(matches.id)::integer AS matches_played,
            count(*) FILTER (WHERE matches.result = 'V'::text)::integer AS wins,
            count(*) FILTER (WHERE matches.result = 'N'::text)::integer AS draws,
            count(*) FILTER (WHERE matches.result = 'D'::text)::integer AS losses,
            COALESCE(sum(matches.goals_for), 0::bigint)::integer AS goals_for,
            COALESCE(sum(matches.goals_against), 0::bigint)::integer AS goals_against
           FROM period_refs refs
             LEFT JOIN period_matches matches ON matches.period_key = refs.period_key
          GROUP BY refs.period_key, refs.period_label
        ), period_recent_ranked AS (
         SELECT refs.period_key,
            matches.result,
            matches.match_date,
            matches.id,
            row_number() OVER (PARTITION BY refs.period_key ORDER BY matches.match_date DESC, matches.id DESC) AS recent_rank
           FROM period_refs refs
             JOIN period_matches matches ON matches.period_key = refs.period_key
        ), period_recent AS (
         SELECT period_recent_ranked.period_key,
            array_agg(period_recent_ranked.result ORDER BY period_recent_ranked.match_date, period_recent_ranked.id) AS recent_results
           FROM period_recent_ranked
          WHERE period_recent_ranked.recent_rank <= 6
          GROUP BY period_recent_ranked.period_key
        ), period_margin_counts AS (
         SELECT refs.period_key,
            matches.margin,
            count(*)::integer AS match_count
           FROM period_refs refs
             JOIN period_matches matches ON matches.period_key = refs.period_key
          GROUP BY refs.period_key, matches.margin
        ), period_margins AS (
         SELECT period_margin_counts.period_key,
            jsonb_object_agg(period_margin_counts.margin::text, period_margin_counts.match_count ORDER BY period_margin_counts.margin) AS distribution
           FROM period_margin_counts
          GROUP BY period_margin_counts.period_key
        ), period_streak_expanded AS (
         SELECT refs.period_key,
            matches.id,
            matches.match_date,
            streak.kind,
            streak.qualifies,
            sum(
                CASE
                    WHEN streak.qualifies THEN 0
                    ELSE 1
                END) OVER (PARTITION BY refs.period_key, streak.kind ORDER BY matches.match_date, matches.id) AS streak_group
           FROM period_refs refs
             JOIN period_matches matches ON matches.period_key = refs.period_key
             CROSS JOIN LATERAL ( VALUES ('win'::text,matches.result = 'V'::text), ('unbeaten'::text,matches.result <> 'D'::text), ('loss'::text,matches.result = 'D'::text), ('winless'::text,matches.result <> 'V'::text)) streak(kind, qualifies)
        ), period_streaks AS (
         SELECT period_streak_expanded.period_key,
            period_streak_expanded.kind,
            count(*)::integer AS streak_length,
            min(period_streak_expanded.match_date) AS start_date,
            max(period_streak_expanded.match_date) AS end_date
           FROM period_streak_expanded
          WHERE period_streak_expanded.qualifies
          GROUP BY period_streak_expanded.period_key, period_streak_expanded.kind, period_streak_expanded.streak_group
        ), period_streak_ranked AS (
         SELECT period_streaks.period_key,
            period_streaks.kind,
            period_streaks.streak_length,
            period_streaks.start_date,
            period_streaks.end_date,
            row_number() OVER (PARTITION BY period_streaks.period_key, period_streaks.kind ORDER BY period_streaks.streak_length DESC, period_streaks.end_date DESC) AS streak_rank
           FROM period_streaks
        ), period_streak_summary AS (
         SELECT period_streak_ranked.period_key,
            COALESCE(max(period_streak_ranked.streak_length) FILTER (WHERE period_streak_ranked.kind = 'win'::text AND period_streak_ranked.streak_rank = 1), 0) AS best_win_streak,
            max(period_streak_ranked.start_date) FILTER (WHERE period_streak_ranked.kind = 'win'::text AND period_streak_ranked.streak_rank = 1) AS best_win_start,
            max(period_streak_ranked.end_date) FILTER (WHERE period_streak_ranked.kind = 'win'::text AND period_streak_ranked.streak_rank = 1) AS best_win_end,
            COALESCE(max(period_streak_ranked.streak_length) FILTER (WHERE period_streak_ranked.kind = 'unbeaten'::text AND period_streak_ranked.streak_rank = 1), 0) AS best_unbeaten_streak,
            max(period_streak_ranked.start_date) FILTER (WHERE period_streak_ranked.kind = 'unbeaten'::text AND period_streak_ranked.streak_rank = 1) AS best_unbeaten_start,
            max(period_streak_ranked.end_date) FILTER (WHERE period_streak_ranked.kind = 'unbeaten'::text AND period_streak_ranked.streak_rank = 1) AS best_unbeaten_end,
            COALESCE(max(period_streak_ranked.streak_length) FILTER (WHERE period_streak_ranked.kind = 'loss'::text AND period_streak_ranked.streak_rank = 1), 0) AS worst_loss_streak,
            max(period_streak_ranked.start_date) FILTER (WHERE period_streak_ranked.kind = 'loss'::text AND period_streak_ranked.streak_rank = 1) AS worst_loss_start,
            max(period_streak_ranked.end_date) FILTER (WHERE period_streak_ranked.kind = 'loss'::text AND period_streak_ranked.streak_rank = 1) AS worst_loss_end,
            COALESCE(max(period_streak_ranked.streak_length) FILTER (WHERE period_streak_ranked.kind = 'winless'::text AND period_streak_ranked.streak_rank = 1), 0) AS worst_winless_streak,
            max(period_streak_ranked.start_date) FILTER (WHERE period_streak_ranked.kind = 'winless'::text AND period_streak_ranked.streak_rank = 1) AS worst_winless_start,
            max(period_streak_ranked.end_date) FILTER (WHERE period_streak_ranked.kind = 'winless'::text AND period_streak_ranked.streak_rank = 1) AS worst_winless_end
           FROM period_streak_ranked
          GROUP BY period_streak_ranked.period_key
        ), dynamic_periods AS (
         SELECT totals.period_key,
            totals.period_label,
            totals.matches_played,
            totals.wins,
            totals.draws,
            totals.losses,
            totals.goals_for,
            totals.goals_against,
            totals.goals_for - totals.goals_against AS goal_difference,
            0 AS clean_sheets,
            COALESCE(recent.recent_results, ARRAY[]::text[]) AS recent_results,
            margins.distribution AS score_margin_distribution,
            COALESCE(streaks.best_win_streak, 0) AS best_win_streak,
            streaks.best_win_start,
            streaks.best_win_end,
            COALESCE(streaks.best_unbeaten_streak, 0) AS best_unbeaten_streak,
            streaks.best_unbeaten_start,
            streaks.best_unbeaten_end,
            COALESCE(streaks.worst_loss_streak, 0) AS worst_loss_streak,
            streaks.worst_loss_start,
            streaks.worst_loss_end,
            COALESCE(streaks.worst_winless_streak, 0) AS worst_winless_streak,
            streaks.worst_winless_start,
            streaks.worst_winless_end
           FROM period_totals totals
             LEFT JOIN period_recent recent USING (period_key)
             LEFT JOIN period_margins margins USING (period_key)
             LEFT JOIN period_streak_summary streaks USING (period_key)
        ), post_baseline_matches AS (
         SELECT matches.id,
            matches.season_id,
            matches.season_name,
            matches.match_date,
            matches.goals_for,
            matches.goals_against,
            matches.margin,
            matches.result
           FROM scored_matches matches
             CROSS JOIN baseline history
          WHERE matches.season_name > history.through_season
        ), all_time_sequence AS (
         SELECT matches.id,
            matches.season_id,
            matches.season_name,
            matches.match_date,
            matches.goals_for,
            matches.goals_against,
            matches.margin,
            matches.result
           FROM scored_matches matches
             CROSS JOIN baseline history
          WHERE matches.season_name >= history.through_season
        ), all_time_totals AS (
         SELECT history.matches_played + count(matches.id)::integer AS matches_played,
            history.wins + count(*) FILTER (WHERE matches.result = 'V'::text)::integer AS wins,
            history.draws + count(*) FILTER (WHERE matches.result = 'N'::text)::integer AS draws,
            history.losses + count(*) FILTER (WHERE matches.result = 'D'::text)::integer AS losses,
            history.goals_for + COALESCE(sum(matches.goals_for), 0::bigint)::integer AS goals_for,
            history.goals_against + COALESCE(sum(matches.goals_against), 0::bigint)::integer AS goals_against
           FROM baseline history
             LEFT JOIN post_baseline_matches matches ON true
          GROUP BY history.matches_played, history.wins, history.draws, history.losses, history.goals_for, history.goals_against
        ), all_time_recent_ranked AS (
         SELECT all_time_sequence.result,
            all_time_sequence.match_date,
            all_time_sequence.id,
            row_number() OVER (ORDER BY all_time_sequence.match_date DESC, all_time_sequence.id DESC) AS recent_rank
           FROM all_time_sequence
        ), all_time_recent AS (
         SELECT array_agg(all_time_recent_ranked.result ORDER BY all_time_recent_ranked.match_date, all_time_recent_ranked.id) AS recent_results
           FROM all_time_recent_ranked
          WHERE all_time_recent_ranked.recent_rank <= 6
        ), all_time_streak_expanded AS (
         SELECT matches.id,
            matches.match_date,
            streak.kind,
            streak.qualifies,
            sum(
                CASE
                    WHEN streak.qualifies THEN 0
                    ELSE 1
                END) OVER (PARTITION BY streak.kind ORDER BY matches.match_date, matches.id) AS streak_group
           FROM all_time_sequence matches
             CROSS JOIN LATERAL ( VALUES ('win'::text,matches.result = 'V'::text), ('unbeaten'::text,matches.result <> 'D'::text), ('loss'::text,matches.result = 'D'::text), ('winless'::text,matches.result <> 'V'::text)) streak(kind, qualifies)
        ), all_time_streaks AS (
         SELECT all_time_streak_expanded.kind,
            count(*)::integer AS streak_length,
            min(all_time_streak_expanded.match_date) AS start_date,
            max(all_time_streak_expanded.match_date) AS end_date
           FROM all_time_streak_expanded
          WHERE all_time_streak_expanded.qualifies
          GROUP BY all_time_streak_expanded.kind, all_time_streak_expanded.streak_group
        ), all_time_streak_ranked AS (
         SELECT all_time_streaks.kind,
            all_time_streaks.streak_length,
            all_time_streaks.start_date,
            all_time_streaks.end_date,
            row_number() OVER (PARTITION BY all_time_streaks.kind ORDER BY all_time_streaks.streak_length DESC, all_time_streaks.end_date DESC) AS streak_rank
           FROM all_time_streaks
        ), all_time_dynamic_streaks AS (
         SELECT COALESCE(max(all_time_streak_ranked.streak_length) FILTER (WHERE all_time_streak_ranked.kind = 'win'::text AND all_time_streak_ranked.streak_rank = 1), 0) AS best_win_streak,
            max(all_time_streak_ranked.start_date) FILTER (WHERE all_time_streak_ranked.kind = 'win'::text AND all_time_streak_ranked.streak_rank = 1) AS best_win_start,
            max(all_time_streak_ranked.end_date) FILTER (WHERE all_time_streak_ranked.kind = 'win'::text AND all_time_streak_ranked.streak_rank = 1) AS best_win_end,
            COALESCE(max(all_time_streak_ranked.streak_length) FILTER (WHERE all_time_streak_ranked.kind = 'unbeaten'::text AND all_time_streak_ranked.streak_rank = 1), 0) AS best_unbeaten_streak,
            max(all_time_streak_ranked.start_date) FILTER (WHERE all_time_streak_ranked.kind = 'unbeaten'::text AND all_time_streak_ranked.streak_rank = 1) AS best_unbeaten_start,
            max(all_time_streak_ranked.end_date) FILTER (WHERE all_time_streak_ranked.kind = 'unbeaten'::text AND all_time_streak_ranked.streak_rank = 1) AS best_unbeaten_end,
            COALESCE(max(all_time_streak_ranked.streak_length) FILTER (WHERE all_time_streak_ranked.kind = 'loss'::text AND all_time_streak_ranked.streak_rank = 1), 0) AS worst_loss_streak,
            max(all_time_streak_ranked.start_date) FILTER (WHERE all_time_streak_ranked.kind = 'loss'::text AND all_time_streak_ranked.streak_rank = 1) AS worst_loss_start,
            max(all_time_streak_ranked.end_date) FILTER (WHERE all_time_streak_ranked.kind = 'loss'::text AND all_time_streak_ranked.streak_rank = 1) AS worst_loss_end,
            COALESCE(max(all_time_streak_ranked.streak_length) FILTER (WHERE all_time_streak_ranked.kind = 'winless'::text AND all_time_streak_ranked.streak_rank = 1), 0) AS worst_winless_streak,
            max(all_time_streak_ranked.start_date) FILTER (WHERE all_time_streak_ranked.kind = 'winless'::text AND all_time_streak_ranked.streak_rank = 1) AS worst_winless_start,
            max(all_time_streak_ranked.end_date) FILTER (WHERE all_time_streak_ranked.kind = 'winless'::text AND all_time_streak_ranked.streak_rank = 1) AS worst_winless_end
           FROM all_time_streak_ranked
        ), all_time_period AS (
         SELECT 'all_time'::text AS period_key,
            'Toutes saisons'::text AS period_label,
            totals.matches_played,
            totals.wins,
            totals.draws,
            totals.losses,
            totals.goals_for,
            totals.goals_against,
            totals.goals_for - totals.goals_against AS goal_difference,
            0 AS clean_sheets,
            COALESCE(recent.recent_results, ARRAY[]::text[]) AS recent_results,
            NULL::jsonb AS score_margin_distribution,
                CASE
                    WHEN dynamic.best_win_streak > history.best_win_streak THEN dynamic.best_win_streak
                    ELSE history.best_win_streak
                END AS best_win_streak,
                CASE
                    WHEN dynamic.best_win_streak > history.best_win_streak THEN dynamic.best_win_start
                    ELSE history.best_win_start
                END AS best_win_start,
                CASE
                    WHEN dynamic.best_win_streak > history.best_win_streak THEN dynamic.best_win_end
                    ELSE history.best_win_end
                END AS best_win_end,
                CASE
                    WHEN dynamic.best_unbeaten_streak > history.best_unbeaten_streak THEN dynamic.best_unbeaten_streak
                    ELSE history.best_unbeaten_streak
                END AS best_unbeaten_streak,
                CASE
                    WHEN dynamic.best_unbeaten_streak > history.best_unbeaten_streak THEN dynamic.best_unbeaten_start
                    ELSE history.best_unbeaten_start
                END AS best_unbeaten_start,
                CASE
                    WHEN dynamic.best_unbeaten_streak > history.best_unbeaten_streak THEN dynamic.best_unbeaten_end
                    ELSE history.best_unbeaten_end
                END AS best_unbeaten_end,
                CASE
                    WHEN dynamic.worst_loss_streak > history.worst_loss_streak THEN dynamic.worst_loss_streak
                    ELSE history.worst_loss_streak
                END AS worst_loss_streak,
                CASE
                    WHEN dynamic.worst_loss_streak > history.worst_loss_streak THEN dynamic.worst_loss_start
                    ELSE history.worst_loss_start
                END AS worst_loss_start,
                CASE
                    WHEN dynamic.worst_loss_streak > history.worst_loss_streak THEN dynamic.worst_loss_end
                    ELSE history.worst_loss_end
                END AS worst_loss_end,
                CASE
                    WHEN dynamic.worst_winless_streak > history.worst_winless_streak THEN dynamic.worst_winless_streak
                    ELSE history.worst_winless_streak
                END AS worst_winless_streak,
                CASE
                    WHEN dynamic.worst_winless_streak > history.worst_winless_streak THEN dynamic.worst_winless_start
                    ELSE history.worst_winless_start
                END AS worst_winless_start,
                CASE
                    WHEN dynamic.worst_winless_streak > history.worst_winless_streak THEN dynamic.worst_winless_end
                    ELSE history.worst_winless_end
                END AS worst_winless_end
           FROM all_time_totals totals
             CROSS JOIN baseline history
             CROSS JOIN all_time_recent recent
             CROSS JOIN all_time_dynamic_streaks dynamic
        )
 SELECT dynamic_periods.period_key,
    dynamic_periods.period_label,
    dynamic_periods.matches_played,
    dynamic_periods.wins,
    dynamic_periods.draws,
    dynamic_periods.losses,
    dynamic_periods.goals_for,
    dynamic_periods.goals_against,
    dynamic_periods.goal_difference,
    dynamic_periods.clean_sheets,
    dynamic_periods.recent_results,
    dynamic_periods.score_margin_distribution,
    dynamic_periods.best_win_streak,
    dynamic_periods.best_win_start,
    dynamic_periods.best_win_end,
    dynamic_periods.best_unbeaten_streak,
    dynamic_periods.best_unbeaten_start,
    dynamic_periods.best_unbeaten_end,
    dynamic_periods.worst_loss_streak,
    dynamic_periods.worst_loss_start,
    dynamic_periods.worst_loss_end,
    dynamic_periods.worst_winless_streak,
    dynamic_periods.worst_winless_start,
    dynamic_periods.worst_winless_end
   FROM dynamic_periods
UNION ALL
 SELECT all_time_period.period_key,
    all_time_period.period_label,
    all_time_period.matches_played,
    all_time_period.wins,
    all_time_period.draws,
    all_time_period.losses,
    all_time_period.goals_for,
    all_time_period.goals_against,
    all_time_period.goal_difference,
    all_time_period.clean_sheets,
    all_time_period.recent_results,
    all_time_period.score_margin_distribution,
    all_time_period.best_win_streak,
    all_time_period.best_win_start,
    all_time_period.best_win_end,
    all_time_period.best_unbeaten_streak,
    all_time_period.best_unbeaten_start,
    all_time_period.best_unbeaten_end,
    all_time_period.worst_loss_streak,
    all_time_period.worst_loss_start,
    all_time_period.worst_loss_end,
    all_time_period.worst_winless_streak,
    all_time_period.worst_winless_start,
    all_time_period.worst_winless_end
   FROM all_time_period;

alter view public.v_statistics_team_dynamic_base owner to club_scope;

-- ---------------------------------------------------------------------------
-- 5. Titres de fin de saison et badges de la saison
-- ---------------------------------------------------------------------------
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
    select (
      (select count(*)
       from public.matches
       where season_id = p_season_id
         and status in ('termine', 'archive'))
      + (select count(*) from private.archive_season_results(p_season_id))
    )::int as c
  ),
  sp_prof as (
    select player.id, player.profile_id
    from public.season_players player
    join eligible_profiles eligible on eligible.id = player.profile_id
    where player.season_id = p_season_id
      and player.profile_id is not null
  ),
  -- Matchs passés de cette saison, ajoutés à la main ou importés : ils sont
  -- dans les statistiques affichées, donc aussi dans les titres.
  past as (
    select spp.profile_id, total.matches_played, total.wins, total.goals, total.hdm
    from sp_prof spp
    join private.archive_season_totals(p_season_id) total
      on total.season_player_id = spp.id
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
    select every.profile_id, sum(every.n)::int as n, sum(every.w)::int as w
    from (
      select pr.profile_id,
             count(*) as n,
             count(*) filter (where m.score_as_grinta > m.score_adverse) as w
      from present pr
      join public.matches m on m.id = pr.match_id
      group by pr.profile_id
      union all
      select past.profile_id, past.matches_played, past.wins from past
    ) every
    group by every.profile_id
  ),
  goals as (
    select every.profile_id, sum(every.g)::int as g
    from (
      select spp.profile_id, sum(s.goals) as g
      from sp_prof spp
      join public.match_player_stats s on s.season_player_id = spp.id
      join public.matches m
        on m.id = s.match_id
       and m.season_id = p_season_id
       and m.status in ('termine', 'archive')
      group by spp.profile_id
      union all
      select past.profile_id, past.goals from past
    ) every
    group by every.profile_id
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
    select every.profile_id, sum(every.c)::int as c
    from (
      select spp.profile_id, count(*) as c
      from sp_prof spp
      join public.match_man_of_match v on v.season_player_id = spp.id
      join public.matches m
        on m.id = v.match_id
       and m.season_id = p_season_id
       and m.status in ('termine', 'archive')
      group by spp.profile_id
      union all
      select past.profile_id, past.hdm from past
    ) every
    group by every.profile_id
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
    aw.title_best_pred_overall
  from player, past, hist, pmax, mpred_a, aw;
$function$;

-- ---------------------------------------------------------------------------
-- 6. Anciens matchs ajoutés avant la création de la première saison
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.open_or_create_season(p_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  season_name text := btrim(coalesce(p_name, ''));
  start_year integer;
  end_year integer;
  season_id uuid;
  season_status text;
begin
  if not public.is_match_staff() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;
  if season_name !~ '^[0-9]{4}-[0-9]{4}$' then
    raise exception 'Le nom doit respecter le format 2026-2027.' using errcode = '22023';
  end if;

  start_year := substring(season_name from 1 for 4)::integer;
  end_year := substring(season_name from 6 for 4)::integer;
  if end_year <> start_year + 1 then
    raise exception 'La saison doit couvrir deux années consécutives.' using errcode = '22023';
  end if;
  if start_year < 2000 or start_year > 2100 then
    raise exception 'Cette année de saison n’est pas acceptée.' using errcode = '22023';
  end if;

  select season.id, season.status
  into season_id, season_status
  from public.seasons season
  where season.name = season_name
  for update;

  if found then
    if season_status <> 'open'
       and private.season_has_historical_competition(season_id) then
      raise exception 'Une saison avec des données de compétition ne peut pas être rouverte.'
        using errcode = '22023';
    end if;

    update public.seasons
    set status = 'archived'
    where status = 'open'
      and id <> season_id;

    update public.seasons
    set status = 'open'
    where id = season_id;

    perform private.seed_roster_for_season(season_id);

    return season_id;
  end if;

  update public.seasons
  set status = 'archived'
  where status = 'open';

  insert into public.seasons(name, status)
  values (season_name, 'open')
  returning id into season_id;

  perform private.seed_roster_for_season(season_id);

  -- Première saison d'un club qui avait déjà ajouté ses anciens matchs : la
  -- saison « Précédente » et le départ de « Toutes » en dépendent.
  if not exists (
       select 1 from public.seasons season where season.id <> season_id
     )
     and exists (select 1 from public.historical_match_scores) then
    perform private.rebuild_historical_statistics();
  end if;

  return season_id;
end;
$function$;

-- ---------------------------------------------------------------------------
-- 7. Les téléphones ouverts relisent les statistiques après un ajout, un
--    import ou une suppression : un seul signal par calcul des archives
-- ---------------------------------------------------------------------------
create trigger trg_shared_data_change
after insert on public.historical_player_statistics
for each statement execute function private.signal_shared_data_change();
