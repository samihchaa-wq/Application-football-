-- « Ajouter un match passé » : toutes les dates jusqu'à aujourd'hui.
--
-- Avant : la date maximale était la veille de la première saison suivie dans
-- l'application. Un club arrivé en cours de saison ne pouvait donc saisir
-- aucun match déjà joué depuis le 1er juillet (calendrier bloqué en juin).
--
-- Maintenant : tout jour passé est accepté. Pour ne jamais compter deux fois
-- le même match, un jour où le club a déjà un match au calendrier (non
-- annulé) est refusé. Le calcul « Toutes saisons » ne change pas : il
-- compte les archives, puis les matchs des saisons de l'application après la
-- saison de départ (rebuild_historical_statistics, qui borne through_season).
--
-- Les fonctions sont reprises de leur définition de production ; le
-- propriétaire (club_scope) et les droits sont conservés par create or replace.

-- ---------------------------------------------------------------------------
-- 1. Un seul match par jour : archives ET calendrier de l'application
-- ---------------------------------------------------------------------------
create or replace function private.refuse_second_historical_match_same_day()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
begin
  -- Import en masse, copie de l'ancienne appli, scripts : pas de connexion
  -- utilisateur, les archives sont reprises telles quelles.
  if current_setting('app.historical_import_bulk', true) = 'yes'
     or (select auth.uid()) is null then
    return new;
  end if;
  if exists (
    select 1
    from public.historical_match_scores existing
    where existing.club_id = new.club_id
      and existing.match_date = new.match_date
      and existing.id is distinct from new.id
  ) or exists (
    select 1
    from public.matches calendar_match
    where calendar_match.club_id = new.club_id
      and calendar_match.match_date = new.match_date
      and calendar_match.status <> 'annule'
  ) then
    raise exception 'Un match est déjà prévu ce jour-là pour ton club. Un seul match par jour est possible pour le moment.'
      using errcode = '22023';
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 2. Le formulaire : dernier jour autorisé = aujourd'hui
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_get_history_entry_context()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;

  return jsonb_build_object(
    -- Dernier jour autorisé (inclus) : aujourd'hui.
    'last_allowed_date', current_date,
    'players', coalesce((
      select jsonb_agg(jsonb_build_object(
          'player_id', roster.player_id,
          'name', roster.full_name,
          'display_name', roster.display_name,
          'is_goalkeeper', roster.is_goalkeeper,
          'photo_url', roster.photo_url,
          'in_current_roster', roster.in_current_roster
        ) order by not roster.in_current_roster, lower(roster.display_name))
      from (
        select distinct on (sp.player_id)
          sp.player_id,
          btrim(concat_ws(' ', sp.first_name, nullif(sp.last_name, ''))) as full_name,
          coalesce(nullif(btrim(profile.surnom), ''), nullif(btrim(profile.first_name), ''),
            btrim(sp.first_name)) as display_name,
          sp.is_goalkeeper,
          coalesce(profile.photo_url, sp.photo_url) as photo_url,
          exists (
            select 1 from public.season_players current_sp
            join public.seasons season on season.id = current_sp.season_id
            where current_sp.player_id = sp.player_id
              and season.status = 'open' and current_sp.is_active
          ) as in_current_roster
        from public.season_players sp
        left join public.profiles profile on profile.id = sp.profile_id
        where not sp.is_coach
        order by sp.player_id, sp.joined_at desc
      ) roster
    ), '[]'::jsonb),
    -- Anciens joueurs déjà saisis sans compte dans l'application.
    'former_players', coalesce((
      select jsonb_agg(distinct link.source_name order by link.source_name)
      from public.historical_player_name_links link
      where not exists (
        select 1 from public.season_players sp where sp.player_id = link.player_id
      )
    ), '[]'::jsonb),
    'opponents', coalesce((
      select jsonb_agg(opponent.name order by lower(opponent.name))
      from public.opponents opponent
    ), '[]'::jsonb)
  );
end;
$function$;

-- ---------------------------------------------------------------------------
-- 3. L'ajout : plus de plafond de saison, seulement « pas dans le futur »
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_add_historical_match(p_match jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_id uuid := gen_random_uuid();
  v_opponent_name text := btrim(regexp_replace(coalesce(p_match ->> 'opponent', ''), '\s+', ' ', 'g'));
  v_opponent_id uuid;
  v_date date;
  v_time time;
  v_score_for integer;
  v_score_against integer;
  v_match_type text := case
    when current_setting('app.historical_import_bulk', true) = 'yes'
      then nullif(p_match ->> 'match_type', '')
    else coalesce(nullif(p_match ->> 'match_type', ''), 'championnat')
  end;
  v_is_home boolean := case
    when current_setting('app.historical_import_bulk', true) = 'yes'
      then (p_match ->> 'is_home')::boolean
    else coalesce((p_match ->> 'is_home')::boolean, true)
  end;
  v_address text := nullif(btrim(coalesce(p_match ->> 'address', '')), '');
  v_formation text := nullif(btrim(coalesce(p_match ->> 'formation', '')), '');
  v_field jsonb := '[]'::jsonb;
  v_bench jsonb := '[]'::jsonb;
  v_present jsonb := '[]'::jsonb;
  v_scorers jsonb := '[]'::jsonb;
  v_motm jsonb := '[]'::jsonb;
  v_entry jsonb;
  v_name text;
  v_goals integer;
  v_scorer_goals integer := 0;
  v_x numeric;
  v_y numeric;
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  if p_match is null or jsonb_typeof(p_match) <> 'object' then
    raise exception 'Match manquant.' using errcode = '22023';
  end if;

  -- Affiche
  if char_length(v_opponent_name) < 2 or char_length(v_opponent_name) > 100 then
    raise exception 'Indique le nom de l’adversaire (2 à 100 caractères).' using errcode = '22023';
  end if;
  begin
    v_date := (p_match ->> 'date')::date;
    v_time := nullif(p_match ->> 'time', '')::time;
    v_score_for := (p_match ->> 'score_for')::integer;
    v_score_against := (p_match ->> 'score_against')::integer;
  exception when others then
    raise exception 'Date, heure ou score illisible.' using errcode = '22023';
  end;
  if v_date is null then
    raise exception 'Indique la date du match.' using errcode = '22023';
  end if;
  if v_date > current_date then
    raise exception 'Un match à venir ne peut pas être ajouté à l’historique.' using errcode = '22023';
  end if;
  if v_score_for is null or v_score_against is null
     or v_score_for not between 0 and 99 or v_score_against not between 0 and 99 then
    raise exception 'Indique le score (0 à 99).' using errcode = '22023';
  end if;
  if v_match_type is not null and v_match_type not in ('championnat', 'amical') then
    raise exception 'Type de match inconnu.' using errcode = '22023';
  end if;
  if v_address is not null and char_length(v_address) > 200 then
    raise exception 'Le lieu est trop long.' using errcode = '22023';
  end if;

  -- Adversaire : réutilisé s'il existe déjà sous ce nom.
  select opponent.id into v_opponent_id
  from public.opponents opponent
  where lower(btrim(opponent.name)) = lower(v_opponent_name)
  order by opponent.created_at
  limit 1;
  if v_opponent_id is null then
    insert into public.opponents (name) values (v_opponent_name)
    returning id into v_opponent_id;
  end if;

  -- Composition : titulaires placés sur le terrain.
  for v_entry in select * from jsonb_array_elements(coalesce(p_match -> 'starters', '[]'::jsonb)) loop
    v_name := private.history_entry_name(v_entry);
    v_x := least(greatest(coalesce((v_entry ->> 'x_pct')::numeric, 50), 0), 100);
    v_y := least(greatest(coalesce((v_entry ->> 'y_pct')::numeric, 50), 0), 100);
    v_field := v_field || jsonb_build_array(jsonb_build_object(
      'name', v_name,
      'is_gk', coalesce((v_entry ->> 'is_gk')::boolean, false),
      'x_pct', v_x,
      'y_pct', v_y,
      'position_code', nullif(v_entry ->> 'position_code', ''),
      'position_label', nullif(v_entry ->> 'position_label', '')
    ));
    v_present := v_present || to_jsonb(v_name);
  end loop;

  for v_entry in select * from jsonb_array_elements(coalesce(p_match -> 'bench', '[]'::jsonb)) loop
    v_name := private.history_entry_name(v_entry);
    v_bench := v_bench || to_jsonb(v_name);
    v_present := v_present || to_jsonb(v_name);
  end loop;

  -- Effectif : les présents qui ne figurent pas dans la composition.
  for v_entry in select * from jsonb_array_elements(coalesce(p_match -> 'present', '[]'::jsonb)) loop
    v_name := private.history_entry_name(v_entry);
    v_present := v_present || to_jsonb(v_name);
  end loop;

  for v_entry in select * from jsonb_array_elements(coalesce(p_match -> 'scorers', '[]'::jsonb)) loop
    v_name := private.history_entry_name(v_entry);
    v_goals := coalesce((v_entry ->> 'goals')::integer, 1);
    if v_goals not between 1 and 99 then
      raise exception 'Nombre de buts invalide pour « % ».', v_name using errcode = '22023';
    end if;
    v_scorer_goals := v_scorer_goals + v_goals;
    v_scorers := v_scorers || jsonb_build_array(jsonb_build_object('name', v_name, 'goals', v_goals));
    v_present := v_present || to_jsonb(v_name);
  end loop;
  if v_scorer_goals > v_score_for then
    raise exception 'Les buteurs totalisent % buts pour un score de %.', v_scorer_goals, v_score_for
      using errcode = '22023';
  end if;

  for v_entry in select * from jsonb_array_elements(coalesce(p_match -> 'motm', '[]'::jsonb)) loop
    v_name := private.history_entry_name(v_entry);
    v_motm := v_motm || to_jsonb(v_name);
    v_present := v_present || to_jsonb(v_name);
  end loop;

  -- Une seule fois chaque nom dans la liste des présents.
  select coalesce(jsonb_agg(distinct name), '[]'::jsonb) into v_present
  from jsonb_array_elements_text(v_present) as present(name);

  insert into public.historical_match_scores (
    id, opponent_id, match_date, score_as_grinta, score_adverse,
    is_home, match_time, address, match_type
  ) values (
    v_id, v_opponent_id, v_date, v_score_for, v_score_against,
    v_is_home, v_time, v_address, v_match_type
  );

  -- Les joueurs du match sont reliés à leur fiche par le déclencheur des
  -- archives (historical_match_players).
  insert into public.historical_match_details (
    match_id, formation, field_players, bench_players, present_names, scorers, motm_names
  ) values (
    v_id, case when jsonb_array_length(v_field) > 0 then v_formation end,
    v_field, v_bench, v_present, v_scorers, v_motm
  );

  if current_setting('app.historical_import_bulk', true) is distinct from 'yes' then
    perform private.rebuild_historical_statistics();
  end if;
  return v_id;
end;
$function$;
