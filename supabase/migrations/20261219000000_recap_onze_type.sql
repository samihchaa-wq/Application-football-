-- Onze type de l'année : à chaque poste du schéma que le club joue le plus,
-- le joueur au meilleur taux de victoire à CE poste, à condition d'y avoir joué
-- plus de 5 matchs et d'y avoir passé au moins 30 % de ses matchs. Un joueur
-- n'apparaît qu'une fois. Si personne ne remplit les seuils à un poste, ils
-- sont élargis par paliers (≥4 matchs et 20 %, puis ≥2 et 10 %, puis tout joueur
-- ayant joué là) jusqu'à trouver quelqu'un ; le joueur s'affiche normalement.

create table public.year_wrapped_xi (
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  year integer not null,
  slot integer not null,
  family text not null,
  -- Identité canonique du joueur (celle de l'archive), à défaut son compte.
  player_key uuid not null,
  player_name text not null,
  photo text,
  matches_at_pos integer not null,
  wins_at_pos integer not null,
  win_pct numeric(5,2) not null,
  qualified boolean not null,
  formation text not null,
  primary key (club_id, year, slot)
);
create index year_wrapped_xi_club_id_idx on public.year_wrapped_xi (club_id);

alter table public.year_wrapped_xi enable row level security;
revoke all on public.year_wrapped_xi from public, anon;
grant select on public.year_wrapped_xi to authenticated;
grant all on public.year_wrapped_xi to service_role;
grant select, insert, update, delete on public.year_wrapped_xi to club_scope;
create policy club_isolation on public.year_wrapped_xi
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on public.year_wrapped_xi
  for all to club_scope using (true) with check (true);
create policy active_authenticated_profile_only on public.year_wrapped_xi
  as restrictive for all to authenticated
  using ((select private.is_active_profile()))
  with check ((select private.is_active_profile()));
create policy year_wrapped_xi_read on public.year_wrapped_xi
  for select to authenticated
  using ((select private.is_active_profile()));

create trigger trg_shared_data_change
after insert or delete or update on public.year_wrapped_xi
for each statement execute function private.signal_shared_data_change();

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
  v_lines jsonb;
  v_label text;
  v_total integer;
  v_slot integer := 0;
  v_rows integer := 0;
  v_rec record;
  v_tier integer;
  v_i integer;
  v_state jsonb;
  v_players uuid[];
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
    wins integer, win_pct numeric, goals integer, tier integer, fam_n integer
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

  -- Le schéma le plus joué de l'année, d'abord par LIGNE (gardien, défense,
  -- milieu, attaque : gauche, droite et axe regroupés), puis, parmi ces matchs,
  -- le détail par poste le plus fréquent (il sert au nom « 4-1-4-1 » et au
  -- placement final). Les schémas candidats sont ceux des compos complètes
  -- (11 titulaires placés) ; une compo incomplète (un emplacement non rempli)
  -- compte pour le schéma auquel elle ressemble sans le dépasser. À égalité,
  -- le plus récent.
  with per_match as (
    select match_id, family, count(*)::integer as n
    from pg_temp.xi_placed
    group by match_id, family
  ),
  lined as (
    select match_id,
           case family
             when 'Gardien' then 'gk'
             when 'Arrière latéral' then 'def'
             when 'Défenseur central' then 'def'
             when 'Ailier' then 'att'
             when 'Attaquant' then 'att'
             else 'mid'
           end as line,
           sum(n)::integer as n
    from per_match
    group by 1, 2
  ),
  match_lines as (
    select match_id, jsonb_object_agg(line, n) as lines, sum(n)::integer as total
    from lined
    group by match_id
  ),
  candidates as (
    select distinct lines from match_lines where total = 11
  ),
  votes as (
    select candidates.lines, match_lines.match_id
    from candidates
    join match_lines
      on not exists (
        select 1
        from jsonb_each_text(match_lines.lines) own
        where own.value::integer
          > coalesce((candidates.lines ->> own.key)::integer, 0)
      )
  )
  select votes.lines
  into v_lines
  from votes
  join pg_temp.xi_matches xm on xm.id = votes.match_id
  group by votes.lines
  order by count(*) desc, max(xm.kickoff_at) desc
  limit 1;

  if v_lines is null then
    return 0;
  end if;

  with per_match as (
    select match_id, family, count(*)::integer as n
    from pg_temp.xi_placed
    group by match_id, family
  ),
  lined as (
    select match_id,
           case family
             when 'Gardien' then 'gk'
             when 'Arrière latéral' then 'def'
             when 'Défenseur central' then 'def'
             when 'Ailier' then 'att'
             when 'Attaquant' then 'att'
             else 'mid'
           end as line,
           sum(n)::integer as n
    from per_match
    group by 1, 2
  ),
  complete as (
    select match_id, jsonb_object_agg(line, n) as lines
    from lined
    group by match_id
    having sum(n) = 11
  ),
  detail as (
    select match_id, jsonb_object_agg(family, n) as formation
    from per_match
    group by match_id
  )
  select detail.formation
  into v_formation
  from detail
  join complete on complete.match_id = detail.match_id
  join pg_temp.xi_matches xm on xm.id = detail.match_id
  where complete.lines = v_lines
  group by detail.formation
  order by count(*) desc, max(xm.kickoff_at) desc
  limit 1;

  -- Le schéma s'écrit ligne par ligne, de la défense à l'attaque : « 4-1-4-1 »,
  -- « 4-2-1-2-1 », « 4-3-3 » (trois milieux, deux ailiers et un attaquant).
  declare
    v_def integer := coalesce((v_formation ->> 'Arrière latéral')::integer, 0)
      + coalesce((v_formation ->> 'Défenseur central')::integer, 0);
    v_mdef integer := coalesce((v_formation ->> 'Milieu défensif')::integer, 0);
    v_mid integer := coalesce((v_formation ->> 'Milieu')::integer, 0);
    v_mo integer := coalesce((v_formation ->> 'Milieu offensif')::integer, 0);
    v_wing integer := coalesce((v_formation ->> 'Ailier')::integer, 0);
    v_att integer := coalesce((v_formation ->> 'Attaquant')::integer, 0);
    v_parts integer[];
  begin
    if v_mo = 0 and v_mdef + v_mid = 3 and (v_mdef = 0 or v_mid = 0)
       and v_wing = 2 and v_att = 1 then
      v_parts := array[v_def, v_mdef, v_mid, v_mo, v_wing + v_att];
    else
      v_parts := array[v_def, v_mdef, v_mid, v_mo, v_wing, v_att];
    end if;
    select string_agg(part::text, '-')
    into v_label
    from unnest(v_parts) part
    where part > 0;
  end;

  -- Candidats : un couple (joueur, poste du schéma) existe si le joueur a joué
  -- à ce poste (ou, en dernier recours, dans la même ligne). Son taux de
  -- victoire est celui de TOUS ses matchs de l'année. Palier 0 = critères
  -- normaux : au moins un tiers des matchs de l'année (avec compo) et au moins
  -- 2 matchs (ou 20 % de ses matchs) à ce poste. Les paliers suivants élargissent
  -- d'abord le nombre de matchs au poste, puis le total de matchs.
  select count(distinct match_id)::integer into v_total from pg_temp.xi_placed;

  with at_fam as (
    select placed.player_key, placed.family,
           count(distinct placed.match_id)::integer as n
    from pg_temp.xi_placed placed
    group by placed.player_key, placed.family
  ),
  fallback as (
    select distinct at_fam.player_key, formation_family.key as family, 0 as n
    from at_fam
    cross join jsonb_object_keys(v_formation) as formation_family(key)
    where (case at_fam.family
             when 'Gardien' then 'gk'
             when 'Arrière latéral' then 'def'
             when 'Défenseur central' then 'def'
             when 'Ailier' then 'att'
             when 'Attaquant' then 'att'
             else 'mid' end)
        = (case formation_family.key
             when 'Gardien' then 'gk'
             when 'Arrière latéral' then 'def'
             when 'Défenseur central' then 'def'
             when 'Ailier' then 'att'
             when 'Attaquant' then 'att'
             else 'mid' end)
  ),
  edges as (
    select player_key, family, max(n)::integer as n
    from (
      select * from at_fam
      union all
      select * from fallback
    ) every_edge
    group by player_key, family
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
    edges.player_key,
    edges.family,
    names.name,
    coalesce(names.photo, (
      select season_player.photo_url
      from public.season_players season_player
      where season_player.player_id = edges.player_key
        and season_player.photo_url is not null
      order by season_player.joined_at desc
      limit 1
    )),
    totals.n,
    totals.wins,
    round(100.0 * totals.wins / totals.n, 2),
    coalesce(goals.goals, 0),
    case
      when totals.n >= ceil(v_total / 3.0)
        and (edges.n >= 2 or edges.n >= 0.2 * totals.n) then 0
      when totals.n >= ceil(v_total / 3.0) and edges.n >= 1 then 1
      when totals.n >= ceil(v_total / 6.0) and edges.n >= 1 then 2
      when edges.n >= 1 then 3
      else 4
    end,
    edges.n
  from edges
  join totals on totals.player_key = edges.player_key
  join names on names.player_key = edges.player_key
  left join goals on goals.player_key = edges.player_key
  where v_formation ? edges.family;

  -- Affectation OPTIMALE des 11 postes : la combinaison qui maximise la somme
  -- des taux de victoire, chaque joueur une seule fois. Le taux compte pleinement
  -- pour un joueur dont c'est le poste habituel et à moitié pour un joueur
  -- qui n'y a joué qu'en dépannage : on évite ainsi de placer à un poste un
  -- joueur qui n'y joue presque jamais. On avance joueur par
  -- joueur (programmation dynamique) ; l'état est le nombre de postes déjà
  -- pourvus par famille. Si les 11 postes ne peuvent pas être pourvus, on
  -- élargit les critères d'un palier et on recommence.
  create temporary table if not exists pg_temp.xi_dp (
    step integer, state jsonb, score numeric, prev_state jsonb,
    player_key uuid, family text
  ) on commit drop;
  create temporary table if not exists pg_temp.xi_dp_next (
    step integer, state jsonb, score numeric, prev_state jsonb,
    player_key uuid, family text
  ) on commit drop;

  for v_tier in 0..4 loop
    select coalesce(array_agg(distinct c.player_key), '{}')
    into v_players
    from pg_temp.xi_candidates c
    where c.tier <= v_tier;

    truncate pg_temp.xi_dp;
    insert into pg_temp.xi_dp values (0, '{}'::jsonb, 0, null, null, null);

    for v_i in 1..coalesce(array_length(v_players, 1), 0) loop
      truncate pg_temp.xi_dp_next;
      insert into pg_temp.xi_dp_next
      select v_i, d.state, d.score, d.state, null, null
      from pg_temp.xi_dp d
      where d.step = v_i - 1
      union all
      select v_i,
             jsonb_set(d.state, array[c.family],
               to_jsonb(coalesce((d.state ->> c.family)::integer, 0) + 1)),
             d.score + c.win_pct * (0.5 + 0.5 * least(1.0, c.fam_n::numeric / c.at_pos))
               + c.goals / 1000.0 + c.at_pos / 100000.0,
             d.state, c.player_key, c.family
      from pg_temp.xi_dp d
      join pg_temp.xi_candidates c
        on c.player_key = v_players[v_i] and c.tier <= v_tier
      where d.step = v_i - 1
        and coalesce((d.state ->> c.family)::integer, 0)
          < (v_formation ->> c.family)::integer;
      insert into pg_temp.xi_dp
      select distinct on (n.state) n.*
      from pg_temp.xi_dp_next n
      order by n.state, n.score desc;
    end loop;

    select d.state into v_state
    from pg_temp.xi_dp d
    where d.step = coalesce(array_length(v_players, 1), 0)
      and d.state = v_formation
    limit 1;

    exit when v_state is not null;
  end loop;

  if v_state is null then
    return 0;
  end if;

  -- On remonte le chemin gagnant pour retrouver qui joue à quel poste.
  v_i := coalesce(array_length(v_players, 1), 0);
  while v_i > 0 loop
    select d.* into v_rec
    from pg_temp.xi_dp d
    where d.step = v_i and d.state = v_state;
    if v_rec.player_key is not null then
      insert into pg_temp.xi_assign values (v_rec.player_key, v_rec.family);
    end if;
    v_state := v_rec.prev_state;
    v_i := v_i - 1;
  end loop;

  for v_rec in
    select assign.family, c.*
    from pg_temp.xi_assign assign
    join pg_temp.xi_candidates c
      on c.player_key = assign.player_key and c.family = assign.family
    order by assign.family, c.win_pct desc, c.player_key
  loop
    v_slot := v_slot + 1;
    insert into public.year_wrapped_xi (
      year, slot, family, player_key, player_name, photo,
      matches_at_pos, wins_at_pos, win_pct, qualified, formation
    ) values (
      p_year, v_slot, v_rec.family, v_rec.player_key, v_rec.player_name,
      v_rec.photo, v_rec.at_pos, v_rec.wins, v_rec.win_pct, v_rec.tier = 0,
      v_label
    );
    v_rows := v_rows + 1;
  end loop;

  return v_rows;
end;
$function$;

create or replace function public.get_year_wrapped_xi()
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare
  v_year integer;
begin
  if not public.is_active_profile() then
    return null;
  end if;
  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    return null;
  end if;
  return (
    select jsonb_build_object(
      'year', v_year,
      'formation', max(xi.formation),
      'players', jsonb_agg(
        jsonb_build_object(
          'slot', xi.slot,
          'family', xi.family,
          'name', xi.player_name,
          'photo', xi.photo,
          'matches', xi.matches_at_pos,
          'wins', xi.wins_at_pos,
          'win_pct', xi.win_pct,
          'qualified', xi.qualified,
          'is_me', xi.player_key = (
            select coalesce(me.player_id, me.id)
            from public.profiles me
            where me.id = private.uid()
          )
        ) order by
          case xi.family
            when 'Gardien' then 1
            when 'Arrière latéral' then 2
            when 'Défenseur central' then 3
            when 'Milieu défensif' then 4
            when 'Milieu' then 5
            when 'Milieu offensif' then 6
            when 'Ailier' then 7
            else 8
          end,
          xi.slot
      )
    )
    from public.year_wrapped_xi xi
    where xi.year = v_year
    having count(*) > 0
  );
end;
$function$;

-- Le calcul du récap calcule aussi le onze type.
create or replace function private.process_year_wrapped()
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
  v_last timestamptz;
  v_done integer;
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

  v_done := private.build_year_wrapped(v_year);
  perform private.build_year_wrapped_xi(v_year);
  return v_done;
end;
$function$;

revoke all on function private.build_year_wrapped_xi(integer) from public;
alter function private.build_year_wrapped_xi(integer) owner to club_scope;
grant execute on function private.build_year_wrapped_xi(integer) to club_scope;
revoke all on function public.get_year_wrapped_xi() from public, anon;
alter function public.get_year_wrapped_xi() owner to club_scope;
grant execute on function public.get_year_wrapped_xi() to authenticated, service_role;
