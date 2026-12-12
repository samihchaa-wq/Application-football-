-- Onze type : dispositif choisi parmi des schémas classiques (4-4-2, 4-3-3,
-- 3-5-2, 3-4-3, 4-5-1), meilleur total de taux de victoire lissé.

create or replace function private.build_year_wrapped_xi(p_year integer)
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_start timestamptz := make_timestamptz(p_year, 1, 1, 0, 0, 0, 'Europe/Paris');
  v_end timestamptz := make_timestamptz(p_year + 1, 1, 1, 0, 0, 0, 'Europe/Paris');
  v_formation jsonb;
  v_keeper uuid;
  v_min integer;
  v_found integer;
  v_label text;
  v_total integer;
  v_slot integer := 0;
  v_rows integer := 0;
  v_rec record;
  v_tier integer;
  v_p0 numeric;
  v_k constant integer := 5;
begin
  if p_year < 2026 then
    return 0;
  end if;

  delete from public.year_wrapped_xi where year = p_year;

  create temporary table if not exists pg_temp.xi_matches (
    id uuid, kickoff_at timestamptz, score_as_grinta integer, score_adverse integer
  ) on commit drop;
  truncate pg_temp.xi_matches;
  create temporary table if not exists pg_temp.xi_placed (
    match_id uuid, player_key uuid, family text
  ) on commit drop;
  truncate pg_temp.xi_placed;
  create temporary table if not exists pg_temp.xi_candidates (
    player_key uuid, family text, player_name text, photo text, at_pos integer,
    wins integer, win_pct numeric, goals integer, tier integer, fam_n integer,
    line text, smooth numeric
  ) on commit drop;
  truncate pg_temp.xi_candidates;
  create temporary table if not exists pg_temp.xi_assign (
    player_key uuid, family text
  ) on commit drop;
  truncate pg_temp.xi_assign;

  -- Tous les matchs de l'année : ceux de l'application, plus ceux de l'archive
  -- du club (sauf matchs entre nous et jours déjà présents dans l'application).
  insert into pg_temp.xi_matches
  select match.id, match.kickoff_at, match.score_as_grinta, match.score_adverse
  from public.matches match
  where match.kickoff_at >= v_start
    and match.kickoff_at < v_end
    and match.status in ('termine', 'archive')
    and match.match_type <> 'entre_nous'
  union all
  select history.id,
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
      select 1 from public.matches app_match
      where app_match.status in ('termine', 'archive')
        and (app_match.kickoff_at at time zone 'Europe/Paris')::date
          = history.match_date
    );

  -- Chaque titulaire placé sur le terrain, rattaché à la famille de poste du
  -- point du schéma le plus proche (coordonnées 0..1 ; l'archive les stocke en %).
  with slots(family, sx, sy) as (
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
  raw as (
    select entry.match_id,
           season_player.player_id as player_key,
           entry.x::double precision as x,
           entry.y::double precision as y
    from public.match_composition_entries entry
    join pg_temp.xi_matches xm on xm.id = entry.match_id
    join public.match_sport_participants participant
      on participant.id = entry.participant_id
    join public.season_players season_player
      on season_player.id = participant.season_player_id
    left join public.profiles account on account.id = season_player.profile_id
    where entry.zone = 'field'::public.sport_composition_zone
      and entry.x is not null
      and entry.y is not null
      and coalesce(account.is_test_account, false) = false
    union all
    select history_player.match_id,
           history_player.player_id,
           (least(greatest(history_player.x_pct, 0), 100) / 100)::double precision,
           (least(greatest(history_player.y_pct, 0), 100) / 100)::double precision
    from public.historical_match_players history_player
    join pg_temp.xi_matches xm on xm.id = history_player.match_id
    where history_player.is_starter
      and history_player.x_pct is not null
      and history_player.y_pct is not null
  )
  insert into pg_temp.xi_placed
  select distinct raw.match_id, raw.player_key, nearest.family
  from raw
  cross join lateral (
    select slots.family
    from slots
    order by (slots.sx - raw.x) ^ 2 + (slots.sy - raw.y) ^ 2
    limit 1
  ) nearest;

  -- Les 11 meilleurs taux de victoire de l'année. Éligible : au moins un tiers
  -- des matchs de l'année (avec compo) ; seuil élargi par paliers seulement si
  -- on n'a pas onze joueurs. Le meilleur gardien est retenu d'office, puis les
  -- dix meilleurs taux parmi les autres. Chacun est rangé à son poste habituel
  -- (celui où il a le plus joué) ; le dispositif en découle : « 5-2-3 », etc.
  select count(distinct match_id)::integer into v_total from pg_temp.xi_placed;

  -- Taux de victoire du club sur ces matchs : sert à lisser les joueurs qui ont
  -- peu de matchs (leur taux est tiré vers celui du club, poids de 5 matchs).
  select coalesce(
    count(distinct xm.id) filter (where xm.score_as_grinta > xm.score_adverse)
      / nullif(count(distinct xm.id), 0)::numeric, 0)
  into v_p0
  from pg_temp.xi_matches xm
  where exists (select 1 from pg_temp.xi_placed p where p.match_id = xm.id);

  with fam as (
    select placed.player_key, placed.family,
           count(distinct placed.match_id)::integer as n,
           case placed.family
             when 'Gardien' then 'gk'
             when 'Arrière latéral' then 'def'
             when 'Défenseur central' then 'def'
             when 'Ailier' then 'att'
             when 'Attaquant' then 'att'
             else 'mid'
           end as line
    from pg_temp.xi_placed placed
    group by placed.player_key, placed.family
  ),
  line_n as (
    select player_key, line, sum(n)::integer as n
    from fam
    group by player_key, line
  ),
  main_line as (
    select distinct on (player_key) player_key, line
    from line_n
    order by player_key, n desc, line
  ),
  main_family as (
    select distinct on (fam.player_key) fam.player_key, fam.family
    from fam
    join main_line on main_line.player_key = fam.player_key
                  and main_line.line = fam.line
    order by fam.player_key, fam.n desc, fam.family
  ),
  totals as (
    select
      placed.player_key,
      count(distinct placed.match_id)::integer as n,
      count(distinct placed.match_id) filter (
        where xm.score_as_grinta > xm.score_adverse
      )::integer as wins
    from pg_temp.xi_placed placed
    join pg_temp.xi_matches xm on xm.id = placed.match_id
    group by placed.player_key
  ),
  goals as (
    select scored.player_key, sum(scored.goals)::integer as goals
    from (
      select season_player.player_id as player_key, stat.goals
      from public.match_player_stats stat
      join pg_temp.xi_matches xm on xm.id = stat.match_id
      join public.season_players season_player
        on season_player.id = stat.season_player_id
      union all
      select history_player.player_id, history_player.goals
      from public.historical_match_players history_player
      join pg_temp.xi_matches xm on xm.id = history_player.match_id
    ) scored
    group by scored.player_key
  ),
  -- Nom et photo : le compte du joueur s'il en a un, sinon le nom d'archive.
  names as (
    select distinct on (candidate.player_key)
      candidate.player_key,
      candidate.name,
      candidate.photo
    from (
      select
        account.player_id as player_key,
        coalesce(nullif(btrim(account.surnom), ''), account.first_name)
          || case when coalesce(btrim(account.last_name), '') = '' then ''
                  else ' ' || upper(left(btrim(account.last_name), 1)) || '.' end as name,
        account.photo_url as photo,
        0 as rank
      from public.profiles account
      where account.player_id is not null
      union all
      select
        season_player.player_id,
        season_player.first_name
          || case when coalesce(btrim(season_player.last_name), '') = '' then ''
                  else ' ' || upper(left(btrim(season_player.last_name), 1)) || '.' end,
        season_player.photo_url,
        1
      from public.season_players season_player
      union all
      select history_player.player_id, history_player.source_name, null, 2
      from public.historical_match_players history_player
    ) candidate
    where candidate.name is not null
    order by candidate.player_key, candidate.rank
  )
  insert into pg_temp.xi_candidates
  select
    totals.player_key,
    main_family.family,
    names.name,
    coalesce(names.photo, (
      select season_player.photo_url
      from public.season_players season_player
      where season_player.player_id = totals.player_key
        and season_player.photo_url is not null
      order by season_player.joined_at desc
      limit 1
    )),
    totals.n,
    totals.wins,
    round(100.0 * totals.wins / totals.n, 2),
    coalesce(goals.goals, 0),
    0,
    coalesce((
      select fam.n from fam
      where fam.player_key = totals.player_key and fam.family = 'Gardien'
    ), 0),
    main_line.line,
    (totals.wins + v_k * v_p0) / (totals.n + v_k)
  from totals
  join main_family on main_family.player_key = totals.player_key
  join main_line on main_line.player_key = totals.player_key
  join names on names.player_key = totals.player_key
  left join goals on goals.player_key = totals.player_key;

  for v_tier in 0..2 loop
    truncate pg_temp.xi_assign;
    v_min := case v_tier
      when 0 then ceil(v_total / 3.0)
      when 1 then ceil(v_total / 6.0)
      else 1 end;

    -- Le meilleur gardien : meilleur taux parmi ceux qui ont joué au but.
    select c.player_key into v_keeper
    from pg_temp.xi_candidates c
    where c.at_pos >= v_min and c.fam_n >= 2
    order by c.smooth desc, c.at_pos desc, c.goals desc, c.player_key
    limit 1;
    if v_keeper is null then
      select c.player_key into v_keeper
      from pg_temp.xi_candidates c
      where c.at_pos >= v_min and c.fam_n >= 1
      order by c.smooth desc, c.at_pos desc, c.goals desc, c.player_key
      limit 1;
    end if;
    if v_keeper is null then
      continue;
    end if;

    insert into pg_temp.xi_assign values (v_keeper, 'Gardien');

    -- Le dispositif est choisi parmi des schémas classiques : pour chaque
    -- schéma réalisable, les meilleurs de chaque ligne (taux lissé) ; on garde
    -- le schéma dont le total est le plus haut (à égalité : l'ordre de la liste).
    insert into pg_temp.xi_assign
    with ranked as (
      select c.player_key, c.family, c.line,
             row_number() over (
               partition by c.line
               order by c.smooth desc, c.at_pos desc, c.goals desc, c.player_key
             ) as rn,
             c.smooth
      from pg_temp.xi_candidates c
      where c.at_pos >= v_min and c.player_key <> v_keeper
        and c.line in ('def', 'mid', 'att')
    ),
    schemes(idx, d, m, a) as (
      values (1, 4, 4, 2), (2, 4, 3, 3), (3, 3, 5, 2), (4, 3, 4, 3), (5, 4, 5, 1)
    ),
    best as (
      select s.idx
      from schemes s
      join ranked r
        on (r.line = 'def' and r.rn <= s.d)
        or (r.line = 'mid' and r.rn <= s.m)
        or (r.line = 'att' and r.rn <= s.a)
      group by s.idx
      having count(*) = 10
      order by sum(r.smooth) desc, s.idx
      limit 1
    )
    select r.player_key, r.family
    from best
    join schemes s on s.idx = best.idx
    join ranked r
      on (r.line = 'def' and r.rn <= s.d)
      or (r.line = 'mid' and r.rn <= s.m)
      or (r.line = 'att' and r.rn <= s.a);

    if (select count(*) from pg_temp.xi_assign) = 11 then
      v_found := v_tier;
      exit;
    end if;
  end loop;

  -- Aucun schéma classique réalisable (très peu de joueurs) : repli sur les dix
  -- meilleurs taux lissés, chacun à son poste habituel.
  if (select count(*) from pg_temp.xi_assign) < 11 then
    truncate pg_temp.xi_assign;
    select c.player_key into v_keeper
    from pg_temp.xi_candidates c
    order by (c.fam_n >= 2) desc, c.smooth desc, c.at_pos desc, c.player_key
    limit 1;
    if v_keeper is not null then
      insert into pg_temp.xi_assign values (v_keeper, 'Gardien');
      insert into pg_temp.xi_assign
      select c.player_key, c.family
      from pg_temp.xi_candidates c
      where c.player_key <> v_keeper
      order by c.smooth desc, c.at_pos desc, c.goals desc, c.player_key
      limit 10;
      v_found := 2;
    end if;
  end if;

  if (select count(*) from pg_temp.xi_assign) < 11 then
    return 0;
  end if;

  -- Le dispositif découle des onze : le nombre de joueurs par poste.
  select jsonb_object_agg(family, n)
  into v_formation
  from (
    select family, count(*)::integer as n
    from pg_temp.xi_assign
    group by family
  ) counted;

  -- Le dispositif s'écrit défenseurs-milieux-attaquants : « 5-2-3 ».
  select
    coalesce(sum(f.value::integer) filter (
      where f.key in ('Arrière latéral', 'Défenseur central')), 0)
    || '-' ||
    coalesce(sum(f.value::integer) filter (
      where f.key in ('Milieu défensif', 'Milieu', 'Milieu offensif')), 0)
    || '-' ||
    coalesce(sum(f.value::integer) filter (
      where f.key in ('Ailier', 'Attaquant')), 0)
  into v_label
  from jsonb_each(v_formation) f;

  for v_rec in
    select assign.family as slot_family, c.player_key, c.player_name, c.photo,
           c.at_pos, c.wins, c.win_pct
    from pg_temp.xi_assign assign
    join pg_temp.xi_candidates c on c.player_key = assign.player_key
    order by assign.family, c.win_pct desc, c.player_key
  loop
    v_slot := v_slot + 1;
    insert into public.year_wrapped_xi (
      year, slot, family, player_key, player_name, photo,
      matches_at_pos, wins_at_pos, win_pct, qualified, formation
    ) values (
      p_year, v_slot, v_rec.slot_family, v_rec.player_key, v_rec.player_name,
      v_rec.photo, v_rec.at_pos, v_rec.wins, v_rec.win_pct, v_found = 0, v_label
    );
    v_rows := v_rows + 1;
  end loop;

  return v_rows;
end;
$function$;

revoke all on function private.build_year_wrapped_xi(integer) from public;
alter function private.build_year_wrapped_xi(integer) owner to club_scope;
grant execute on function private.build_year_wrapped_xi(integer) to club_scope;
