-- Même jour civil que le formulaire et refus des corrections silencieuses.
-- Conserve les droits et propriétaires des deux fonctions en place.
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
  if v_date > (now() at time zone 'Europe/Paris')::date then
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

  -- L'import par fichier l'a déjà fait, une fois pour tous ses matchs.
  if current_setting('app.historical_import_bulk', true) is distinct from 'yes' then
    perform private.adopt_archived_namesakes();
  end if;

  -- Adversaire : réutilisé s'il existe déjà sous ce nom.
  select opponent.id into v_opponent_id
  from public.opponents opponent
  where private.fold_name(opponent.name) = private.fold_name(v_opponent_name)
  order by lower(btrim(opponent.name)) = lower(v_opponent_name) desc,
    opponent.created_at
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

CREATE OR REPLACE FUNCTION public.admin_import_historical_matches(p_document jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_rows jsonb;
  v_row jsonb;
  v_date date;
  v_opponent text;
  v_key text;
  v_seen jsonb := '{}'::jsonb;
  v_number integer := 0;
  v_proposed jsonb;
  v_saved jsonb;
  v_current_club uuid;
  v_existing record;
  v_modern record;
  v_imported integer := 0;
  v_skipped integer := 0;
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  if p_document is null or jsonb_typeof(p_document) <> 'object'
     or p_document ->> 'format' is distinct from 'petit-filet-historique'
     or p_document ->> 'version' is distinct from '1'
     or jsonb_typeof(p_document -> 'matches') is distinct from 'array' then
    raise exception 'Format d’historique incorrect : Petit Filet v1 requis.'
      using errcode = '22023';
  end if;
  v_rows := p_document -> 'matches';
  if jsonb_array_length(v_rows) < 1 or jsonb_array_length(v_rows) > 400 then
    raise exception 'Un fichier doit contenir de 1 à 400 matchs.'
      using errcode = '22023';
  end if;
  v_current_club := (select private.current_club_id());
  if v_current_club is null then
    raise exception 'Équipe introuvable.' using errcode = '42501';
  end if;

  -- Empêche deux imports concurrents du même club de créer le même match.
  perform private.lock_club_history();

  perform set_config('app.historical_import_bulk', 'yes', true);
  for v_row in select value from jsonb_array_elements(v_rows) loop
    v_number := v_number + 1;
    if jsonb_typeof(v_row) <> 'object' then
      raise exception 'Une ligne de match est invalide.' using errcode = '22023';
    end if;
    if jsonb_typeof(v_row -> 'score_for') is distinct from 'number'
       or jsonb_typeof(v_row -> 'score_against') is distinct from 'number'
       or (v_row ? 'is_home'
           and jsonb_typeof(v_row -> 'is_home') <> 'boolean')
       or (v_row ? 'match_type'
           and v_row ->> 'match_type' not in ('amical', 'championnat')) then
      raise exception 'Date, score ou propriété optionnelle invalide.'
        using errcode = '22023';
    end if;
    begin
      v_date := (v_row ->> 'date')::date;
    exception when others then
      raise exception 'Date illisible dans le document.' using errcode = '22023';
    end;
    if v_date is null or v_date > (now() at time zone 'Europe/Paris')::date then
      raise exception 'Match hors de la période historique autorisée.' using errcode = '22023';
    end if;
    v_opponent := btrim(regexp_replace(coalesce(v_row ->> 'opponent', ''), '\s+', ' ', 'g'));
    if char_length(v_opponent) < 2 or char_length(v_opponent) > 100 then
      raise exception 'Nom d’adversaire invalide.' using errcode = '22023';
    end if;
    v_key := v_date::text || '|' || private.fold_name(v_opponent);
    -- Conserver le rang de la première occurrence. La comparaison porte
    -- sur tous les détails sans recopier les fiches à chaque passage.
    if v_seen ? v_key then
      if ((v_rows -> ((v_seen ->> v_key)::integer)) - 'opponent' - 'date')
          is distinct from (v_row - 'opponent' - 'date') then
        raise exception 'Deux matchs contradictoires le même jour contre %.',
          v_opponent using errcode = '22023';
      end if;
      v_skipped := v_skipped + 1;
      continue;
    end if;
    v_seen := v_seen || jsonb_build_object(v_key, v_number - 1);

    select score.score_as_grinta, score.score_adverse, score.is_home,
           score.match_type, score.match_time, score.address, detail.scorers,
           detail.motm_names, detail.bench_players, detail.present_names
      into v_existing
    from public.historical_match_scores score
    join public.opponents opponent on opponent.id = score.opponent_id
    left join public.historical_match_details detail
      on detail.match_id = score.id and detail.club_id = v_current_club
    where score.club_id = v_current_club
      and opponent.club_id = v_current_club
      and score.match_date = v_date
      and private.fold_name(opponent.name) = private.fold_name(v_opponent)
    limit 1;
    if found then
      if v_existing.score_as_grinta = (v_row ->> 'score_for')::integer
         and v_existing.score_adverse = (v_row ->> 'score_against')::integer
         and (not (v_row ? 'is_home') or
              v_existing.is_home is not distinct from (v_row ->> 'is_home')::boolean)
         and (not (v_row ? 'match_type') or
              v_existing.match_type is not distinct from v_row ->> 'match_type') then
        -- Un champ omis ne demande aucun changement. Si les buteurs
        -- sont fournis, comparer les totaux par joueur, quel que soit l'ordre.
        if v_row ? 'scorers' then
          select jsonb_object_agg(name, goals) into v_proposed from (
            select private.fold_name(entry ->> 'name') as name,
                   sum(coalesce((entry ->> 'goals')::integer, 1)) as goals
            from jsonb_array_elements(v_row -> 'scorers') entry group by 1
          ) proposed;
          select jsonb_object_agg(name, goals) into v_saved from (
            select private.fold_name(entry ->> 'name') as name,
                   sum(coalesce((entry ->> 'goals')::integer, 1)) as goals
            from jsonb_array_elements(v_existing.scorers) entry group by 1
          ) saved;
          if v_saved is distinct from v_proposed then
            raise exception 'Match % du % contre % : les buteurs diffèrent de l’archive. Vérifie la fiche avant de réimporter.',
              v_number, v_date, v_opponent using errcode = '22023';
          end if;
        end if;
        if (v_row ? 'time' and v_existing.match_time is distinct from (v_row ->> 'time')::time)
          or (v_row ? 'address' and v_existing.address is distinct from btrim(v_row ->> 'address'))
          or exists (
            select 1
            from (values ('present', v_existing.present_names),
                         ('bench', v_existing.bench_players),
                         ('motm', v_existing.motm_names)) as lists(field_name, stored)
            cross join lateral jsonb_array_elements(v_row -> lists.field_name) entry
            where not exists (
              select 1 from jsonb_array_elements_text(lists.stored) as known(player_name)
              where private.fold_name(known.player_name) = private.fold_name(entry ->> 'name')
            )
          ) then
          raise exception 'Match % du % contre % : les détails diffèrent de l’archive.',
            v_number, v_date, v_opponent using errcode = '22023';
        end if;
        v_skipped := v_skipped + 1;
        continue;
      end if;
      raise exception 'Match déjà présent avec des valeurs différentes : % contre %.',
        v_date, v_opponent using errcode = '22023';
    end if;

    -- Même saison déjà suivie : une rencontre moderne prime sur
    -- l'import. Un match identique est ignoré ; un conflit bloque tout.
    select m.score_as_grinta, m.score_adverse, m.location,
           m.match_type, m.status
      into v_modern
    from public.matches m
    join public.opponents opponent on opponent.id = m.opponent_id
    where m.club_id = v_current_club
      and opponent.club_id = v_current_club
      and m.match_date = v_date
      and private.fold_name(opponent.name) = private.fold_name(v_opponent)
    limit 1;
    if found then
      if v_modern.status in ('termine', 'archive')
         and v_modern.score_as_grinta = (v_row ->> 'score_for')::integer
         and v_modern.score_adverse = (v_row ->> 'score_against')::integer
         and (not (v_row ? 'is_home') or
              (v_modern.location = 'domicile') = (v_row ->> 'is_home')::boolean)
         and (not (v_row ? 'match_type') or
              v_modern.match_type = v_row ->> 'match_type') then
        v_skipped := v_skipped + 1;
        continue;
      end if;
      raise exception 'Match déjà présent dans le calendrier de Petit Filet : % contre %.',
        v_date, v_opponent using errcode = '22023';
    end if;

    if v_imported = 0 then
      perform private.adopt_archived_namesakes();
    end if;
    -- Réutilise exactement les validations et les liens joueur de la saisie.
    perform public.admin_add_historical_match(v_row);
    v_imported := v_imported + 1;
  end loop;
  perform set_config('app.historical_import_bulk', '', true);
  if v_imported > 0 then
    perform private.rebuild_historical_statistics();
    perform public.recalculate_upcoming_match_odds_v4();
  end if;
  return jsonb_build_object('imported', v_imported, 'skipped', v_skipped);
end;
$function$;
