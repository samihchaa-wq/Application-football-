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
  v_left jsonb;
  v_label text;
  v_family text;
  v_need integer;
  v_total integer;
  v_slot integer := 0;
  v_rows integer := 0;
  v_used uuid[] := '{}';
  v_assigned uuid[] := '{}';
  v_filled jsonb := '{}'::jsonb;
  v_rec record;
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
    player_key uuid, line text, player_name text, photo text, at_pos integer,
    wins integer, win_pct numeric, goals integer, tier integer, line_n integer
  ) on commit drop;
  truncate pg_temp.xi_candidates;
  create temporary table if not exists pg_temp.xi_chosen (
    player_key uuid, line text, player_name text, photo text, at_pos integer,
    wins integer, win_pct numeric, tier integer
  ) on commit drop;
  truncate pg_temp.xi_chosen;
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
  -- placement final). À égalité, le plus récent.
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
  signature as (
    select match_id, jsonb_object_agg(line, n) as lines
    from lined
    group by match_id
    having sum(n) = 11
  )
  select signature.lines
  into v_lines
  from signature
  join pg_temp.xi_matches xm on xm.id = signature.match_id
  group by signature.lines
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
  signature as (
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
  join signature on signature.match_id = detail.match_id
  join pg_temp.xi_matches xm on xm.id = detail.match_id
  where signature.lines = v_lines
  group by detail.formation
  order by count(*) desc, max(xm.kickoff_at) desc
  limit 1;

  -- Candidats : chaque joueur est rattaché aux lignes où il a joué au moins deux
  -- matchs ; son taux de victoire est celui de TOUS ses matchs de l'année.
  -- Éligible : au moins un tiers des matchs de l'année (avec compo) ; seuil
  -- élargi par paliers seulement si une ligne manque de candidats.
  select count(distinct match_id)::integer into v_total from pg_temp.xi_placed;

  with in_line as (
    select
      placed.player_key,
      case placed.family
        when 'Gardien' then 'gk'
        when 'Arrière latéral' then 'def'
        when 'Défenseur central' then 'def'
        when 'Ailier' then 'att'
        when 'Attaquant' then 'att'
        else 'mid'
      end as line,
      placed.match_id
    from pg_temp.xi_placed placed
  ),
  at_line as (
    select
      in_line.player_key,
      in_line.line,
      count(distinct in_line.match_id)::integer as n,
      count(distinct in_line.match_id) filter (
        where xm.score_as_grinta > xm.score_adverse
      )::integer as wins
    from in_line
    join pg_temp.xi_matches xm on xm.id = in_line.match_id
    group by in_line.player_key, in_line.line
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
    at_line.player_key,
    at_line.line,
    names.name,
    coalesce(names.photo, (
      select season_player.photo_url
      from public.season_players season_player
      where season_player.player_id = at_line.player_key
        and season_player.photo_url is not null
      order by season_player.joined_at desc
      limit 1
    )),
    totals.n,
    totals.wins,
    round(100.0 * totals.wins / totals.n, 2),
    coalesce(goals.goals, 0),
    case
      when totals.n >= ceil(v_total / 3.0) and at_line.n >= 2 then 0
      when totals.n >= ceil(v_total / 6.0) and at_line.n >= 2 then 1
      when at_line.n >= 2 then 2
      else 3
    end,
    at_line.n
  from at_line
  join totals on totals.player_key = at_line.player_key
  join names on names.player_key = at_line.player_key
  left join goals on goals.player_key = at_line.player_key;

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

  -- 1) Les meilleurs % de victoires de chaque ligne, nombre selon le schéma.
  for v_rec in
    select c.*
    from pg_temp.xi_candidates c
    where v_lines ? c.line
    order by c.tier asc, c.win_pct desc, c.line_n desc, c.at_pos desc,
             c.goals desc, c.player_key
  loop
    v_need := (v_lines ->> v_rec.line)::integer;
    if coalesce((v_filled ->> v_rec.line)::integer, 0) >= v_need then
      continue;
    end if;
    if v_rec.player_key = any (v_used) then
      continue;
    end if;
    v_used := v_used || v_rec.player_key;
    v_filled := jsonb_set(
      v_filled, array[v_rec.line],
      to_jsonb(coalesce((v_filled ->> v_rec.line)::integer, 0) + 1)
    );
    insert into pg_temp.xi_chosen
    values (v_rec.player_key, v_rec.line, v_rec.player_name, v_rec.photo,
            v_rec.at_pos, v_rec.wins, v_rec.win_pct, v_rec.tier);
  end loop;

  -- 2) Une fois les joueurs choisis, on les place au poste précis le plus
  -- logique : celui de leur ligne où chacun a le plus joué, sans doublon.
  v_left := v_formation;
  for v_rec in
    select chosen.player_key, placed.family, count(distinct placed.match_id) as n
    from pg_temp.xi_chosen chosen
    join pg_temp.xi_placed placed on placed.player_key = chosen.player_key
    where chosen.line = case placed.family
        when 'Gardien' then 'gk'
        when 'Arrière latéral' then 'def'
        when 'Défenseur central' then 'def'
        when 'Ailier' then 'att'
        when 'Attaquant' then 'att'
        else 'mid'
      end
    group by chosen.player_key, placed.family
    order by n desc, chosen.player_key
  loop
    if v_rec.player_key = any (v_assigned) then
      continue;
    end if;
    if coalesce((v_left ->> v_rec.family)::integer, 0) <= 0 then
      continue;
    end if;
    v_assigned := v_assigned || v_rec.player_key;
    v_left := jsonb_set(v_left, array[v_rec.family],
                        to_jsonb((v_left ->> v_rec.family)::integer - 1));
    insert into pg_temp.xi_assign values (v_rec.player_key, v_rec.family);
  end loop;

  -- Les joueurs restants prennent un poste libre de leur ligne.
  for v_rec in
    select chosen.player_key, chosen.line
    from pg_temp.xi_chosen chosen
    where not (chosen.player_key = any (v_assigned))
    order by chosen.win_pct desc, chosen.player_key
  loop
    select f.key into v_family
    from jsonb_each_text(v_left) f
    where f.value::integer > 0
      and v_rec.line = case f.key
        when 'Gardien' then 'gk'
        when 'Arrière latéral' then 'def'
        when 'Défenseur central' then 'def'
        when 'Ailier' then 'att'
        when 'Attaquant' then 'att'
        else 'mid'
      end
    order by f.key
    limit 1;
    if v_family is null then
      continue;
    end if;
    v_assigned := v_assigned || v_rec.player_key;
    v_left := jsonb_set(v_left, array[v_family],
                        to_jsonb((v_left ->> v_family)::integer - 1));
    insert into pg_temp.xi_assign values (v_rec.player_key, v_family);
  end loop;

  for v_rec in
    select assign.family, chosen.*
    from pg_temp.xi_assign assign
    join pg_temp.xi_chosen chosen on chosen.player_key = assign.player_key
    order by assign.family, chosen.win_pct desc, chosen.player_key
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
