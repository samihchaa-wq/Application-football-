-- Titres de fin de saison : le coach n'est plus dans la course aux titres
-- sportifs (assidu, buteur, passeur, Homme du match, taux de victoires).
--
-- Un joueur nommé coach en cours de saison disparaît du classement affiché,
-- mais gardait ses matchs et ses buts pour les titres. Il pouvait donc être
-- sacré meilleur buteur à la place du premier du classement visible, qui ne
-- recevait rien. Les matchs passés du même coach étaient déjà écartés : les
-- deux moitiés du calcul suivent maintenant la même règle.
--
-- Généré depuis la version en place : seule la ligne sur le coach est ajoutée.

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
      -- Le coach n'est jamais dans les « Statistiques Joueurs » : les titres
      -- sportifs reviennent au premier du classement affiché. Il garde les
      -- titres de pronostics, calculés plus bas sur son compte.
      and not player.is_coach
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
