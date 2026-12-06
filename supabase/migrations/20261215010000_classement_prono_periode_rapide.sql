-- Classement Prono (Statistiques) : « Classement indisponible ».
-- La vue v_statistics_predictions relisait toute la vue des points pour
-- chaque pronostic (jointure en boucle, droits de lecture revérifiés à chaque
-- tour) : 16 s mesurées, alors que la base coupe à 8 s les requêtes de l'appli.
-- Les points sont maintenant calculés sur place, avec la même règle que
-- v_match_prediction_points (mêmes barèmes, même cote du match). Résultat
-- identique, colonnes inchangées.
-- Retour arrière : recréer la vue avec « left join public.v_match_prediction_points ».

create or replace view public.v_statistics_predictions
with (security_invoker = true) as
with scale as (
  select
    private.club_rule('prediction_points_exact')::numeric / 10 as exact_score,
    private.club_rule('prediction_points_goal_difference')::numeric / 10 as goal_difference,
    private.club_rule('prediction_points_one_score')::numeric / 10 as one_score,
    private.club_rule('prediction_points_winner')::numeric / 10 as winner
), period_matches as (
  select refs.period_key, m.id, m.score_as_grinta, m.score_adverse
  from public.v_statistics_season_periods refs
  join public.matches m on m.season_id = refs.season_id
  where m.status in ('termine', 'archive')
  union all
  select 'all_time', m.id, m.score_as_grinta, m.score_adverse
  from public.matches m
  where m.club_id = (select private.current_club_id())
    and m.status in ('termine', 'archive')
), scored as materialized (
  select m.period_key, p.profile_id,
    p.predicted_score_as_grinta as pa, p.predicted_score_adverse as pb,
    m.score_as_grinta as sa, m.score_adverse as sb,
    case
      when sign((p.predicted_score_as_grinta - p.predicted_score_adverse)::numeric)
        <> sign((m.score_as_grinta - m.score_adverse)::numeric) then 0::numeric
      else
        case
          when m.score_as_grinta > m.score_adverse then mo.odds_victoire_as_grinta
          when m.score_as_grinta = m.score_adverse then mo.odds_nul
          else mo.odds_victoire_adverse
        end *
        case
          when p.predicted_score_as_grinta = m.score_as_grinta
            and p.predicted_score_adverse = m.score_adverse then scale.exact_score
          when (p.predicted_score_as_grinta - p.predicted_score_adverse)
            = (m.score_as_grinta - m.score_adverse) then scale.goal_difference
          when p.predicted_score_as_grinta = m.score_as_grinta
            or p.predicted_score_adverse = m.score_adverse then scale.one_score
          else scale.winner
        end
    end as points
  from period_matches m
  join public.match_predictions p on p.match_id = m.id and p.is_filled
  left join public.match_odds mo on mo.match_id = m.id
  cross join scale
), totals as (
  select s.period_key, s.profile_id,
    count(*) as match_pronos,
    coalesce(sum(s.points), 0::numeric) as match_points,
    count(*) filter (where sign((s.pa - s.pb)::double precision)
      = sign((s.sa - s.sb)::double precision)) as match_bons,
    count(*) filter (where s.pa = s.sa and s.pb = s.sb) as match_exacts
  from scored s
  group by s.period_key, s.profile_id
)
select t.period_key, p.id as profile_id, p.first_name, p.surnom,
  t.match_points, t.match_bons, t.match_exacts, t.match_pronos
from totals t
join public.profiles p on p.id = t.profile_id
where not p.is_test_account and p.status in ('active', 'archived');
