-- « Stats → Équipe → Toutes » :
--   * affichait 0 match, 0 but et aucune série à tout club qui n'avait jamais
--     saisi de match d'avant l'application, même après plusieurs matchs joués :
--     les totaux s'ajoutaient à un bilan de départ qui n'existait pas. Sans
--     archives, ce bilan de départ vaut maintenant zéro ;
--   * coupait en deux une série commencée dans les matchs saisis et poursuivie
--     dans l'application : elle pouvait être plus courte que dans « Actuelle ».
--
-- Les deux vues sont reprises à l'identique ; seuls « baseline » et
-- « all_time_sequence » changent.

-- Tous les résultats saisis du club, quelle que soit leur saison (même règle
-- d'accès que private.archive_season_results).
create function private.archive_results()
returns table (match_id uuid, match_date date, goals_for integer, goals_against integer)
language sql stable security definer set search_path to '' as $$
  select score.id, score.match_date,
    score.score_as_grinta::integer, score.score_adverse::integer
  from public.historical_match_scores score
  where (select private.uid()) is null or (select private.is_active_profile());
$$;
alter function private.archive_results() owner to club_scope;
revoke all on function private.archive_results() from public, anon;
grant execute on function private.archive_results() to authenticated, service_role;

create or replace view public.v_statistics_team_dynamic_base
with (security_invoker = true) as
 WITH open_season AS (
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
        UNION ALL
         -- Aucun match d'avant l'application : on part de zéro.
         SELECT 'all_time'::text, ''::text, 0, 0, 0, 0, 0, 0,
            0, NULL::date, NULL::date, 0, NULL::date, NULL::date,
            0, NULL::date, NULL::date, 0, NULL::date, NULL::date, now()
          WHERE NOT (EXISTS ( SELECT 1 FROM historical_team_statistics
                  WHERE historical_team_statistics.scope = 'all_time'::text))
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
                END AS "case"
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
            matches.match_date,
            matches.result
           FROM scored_matches matches
        UNION ALL
         SELECT past.match_id,
            past.match_date,
                CASE
                    WHEN past.goals_for > past.goals_against THEN 'V'::text
                    WHEN past.goals_for = past.goals_against THEN 'N'::text
                    ELSE 'D'::text
                END
           FROM private.archive_results() past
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

create or replace view public.v_statistics_team
with (security_invoker = true) as
 WITH baseline AS (
         SELECT historical_team_statistics.through_season,
            historical_team_statistics.recent_results,
            historical_team_statistics.score_margin_distribution
           FROM historical_team_statistics
          WHERE historical_team_statistics.scope = 'all_time'::text
        UNION ALL
         -- Aucun match d'avant l'application : on part de zéro.
         SELECT ''::text, NULL::text[], NULL::jsonb
          WHERE NOT (EXISTS ( SELECT 1 FROM historical_team_statistics
                  WHERE historical_team_statistics.scope = 'all_time'::text))
        ), post_baseline AS (
         SELECT m.id,
            m.match_date,
                CASE
                    WHEN m.score_as_grinta > m.score_adverse THEN 'V'::text
                    WHEN m.score_as_grinta = m.score_adverse THEN 'N'::text
                    ELSE 'D'::text
                END AS result,
            m.score_as_grinta - m.score_adverse AS margin
           FROM matches m
             JOIN seasons s ON s.id = m.season_id
             CROSS JOIN baseline b
          WHERE (m.status = ANY (ARRAY['termine'::text, 'archive'::text])) AND m.score_as_grinta IS NOT NULL AND m.score_adverse IS NOT NULL AND s.name > b.through_season
        ), post_ranked AS (
         SELECT post_baseline.id,
            post_baseline.match_date,
            post_baseline.result,
            post_baseline.margin,
            row_number() OVER (ORDER BY post_baseline.match_date DESC, post_baseline.id DESC) AS rn
           FROM post_baseline
        ), post_recent AS (
         SELECT COALESCE(array_agg(post_ranked.result ORDER BY post_ranked.match_date, post_ranked.id) FILTER (WHERE post_ranked.rn <= 6), ARRAY[]::text[]) AS results,
            count(*)::integer AS total_count
           FROM post_ranked
        ), recent_all_time AS (
         SELECT
                CASE
                    WHEN p.total_count >= 6 THEN p.results
                    ELSE COALESCE(b.recent_results[GREATEST(COALESCE(array_length(b.recent_results, 1), 0) - (6 - p.total_count) + 1, 1):COALESCE(array_length(b.recent_results, 1), 0)], ARRAY[]::text[]) || p.results
                END AS results
           FROM baseline b
             CROSS JOIN post_recent p
        ), margin_parts AS (
         SELECT jsonb_each_text.key::integer AS margin,
            jsonb_each_text.value::integer AS cnt
           FROM baseline b,
            LATERAL jsonb_each_text(COALESCE(b.score_margin_distribution, '{}'::jsonb)) jsonb_each_text(key, value)
        UNION ALL
         SELECT post_baseline.margin,
            count(*)::integer AS count
           FROM post_baseline
          GROUP BY post_baseline.margin
        ), all_time_margins AS (
         SELECT COALESCE(jsonb_object_agg(x.margin::text, x.cnt ORDER BY x.margin), '{}'::jsonb) AS distribution
           FROM ( SELECT margin_parts.margin,
                    sum(margin_parts.cnt)::integer AS cnt
                   FROM margin_parts
                  GROUP BY margin_parts.margin) x
        )
 SELECT period_key,
    period_label,
    matches_played,
    wins,
    draws,
    losses,
    goals_for,
    goals_against,
    goal_difference,
    clean_sheets,
        CASE
            WHEN period_key = 'previous'::text THEN recent_results
            WHEN period_key = 'all_time'::text THEN ( SELECT recent_all_time.results
               FROM recent_all_time)
            ELSE recent_results
        END AS recent_results,
        CASE
            WHEN period_key = 'all_time'::text THEN ( SELECT all_time_margins.distribution
               FROM all_time_margins)
            ELSE score_margin_distribution
        END AS score_margin_distribution,
    best_win_streak,
    best_win_start,
    best_win_end,
    best_unbeaten_streak,
    best_unbeaten_start,
    best_unbeaten_end,
    worst_loss_streak,
    worst_loss_start,
    worst_loss_end,
    worst_winless_streak,
    worst_winless_start,
    worst_winless_end
   FROM v_statistics_team_with_recent_results source;
