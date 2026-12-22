-- Un même nom écrit avec ou sans accents désigne la même personne ou le même
-- club.
--
-- Avant : un historique tapé sans accents, en capitales ou sans tiret
-- (« THEO MARTIN », « Jean Philippe Roux ») créait un deuxième joueur à côté
-- de « Théo Martin » : deux lignes dans les statistiques, une fiche vide, pas
-- de badges. Un adversaire « Etoile Rouge » s'ajoutait à « Étoile Rouge », et
-- un match déjà au calendrier pouvait être importé une deuxième fois.
--
-- Après : les noms se comparent avec private.fold_name(). Le nom exact reste
-- prioritaire ; si plusieurs personnes correspondent, rien n'est deviné.
-- Aucune donnée existante n'est réécrite par cette migration.
--
-- Deux autres défauts de l'import, corrigés ici :
-- - historique importé avant la création de l'effectif : le match suivant était
--   refusé pour un faux homonyme (adopt_archived_namesakes) ;
-- - gros effectif : l'import dépassait la limite de 8 secondes de l'API
--   (recherche d'un nom mémorisée ici, calcul unique dans
--   rebuild_historical_statistics, migration 20261223110000).

create function private.known_player_spelling(p_name text)
returns text
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  v_normalized text := private.normalize_player_name(p_name);
  v_folded text;
  v_spelling text;
begin
  -- Orthographe déjà rapprochée une première fois, ou nom connu tel quel.
  select link.source_name into v_spelling
  from public.historical_player_name_links link
  where link.normalized_name = v_normalized;
  if found then
    return case when private.normalize_player_name(v_spelling) <> v_normalized
      then v_spelling end;
  end if;
  if exists (
    select 1 from public.player_aliases alias
    where private.normalize_player_name(alias.alias) = v_normalized
  ) then
    return null;
  end if;

  v_folded := private.fold_name(p_name);
  with known as materialized (
    select link.player_id, link.source_name as spelling
    from public.historical_player_name_links link
    where private.fold_name(link.source_name) = v_folded
    union all
    select alias.player_id, alias.alias
    from public.player_aliases alias
    where private.fold_name(alias.alias) = v_folded
  )
  select case when count(distinct known.player_id) = 1 then
    (array_agg(known.spelling order by
      -- Le nom actuel du joueur d'abord.
      private.normalize_player_name(known.spelling)
        = private.normalize_player_name(player.display_name) desc,
      known.spelling desc
    ))[1] end
    into v_spelling
  from known
  join public.players player on player.id = known.player_id;

  return v_spelling;
end;
$function$;

alter function private.known_player_spelling(text) owner to club_scope;
revoke all on function private.known_player_spelling(text)
  from public, anon, authenticated;

-- Historique importé avant la création de l'effectif : l'ancien joueur et le
-- membre du même nom étaient deux fiches. Cocher ce membre dans un match passé,
-- ou importer un deuxième fichier, était refusé (« Deux joueurs différents
-- portent le nom… »). La fiche du membre reprend maintenant les anciens matchs,
-- s'il est seul à porter ce nom et n'a jamais joué avec cet ancien joueur.
-- Un seul administrateur à la fois modifie l'historique d'un club : deux ajouts
-- au même instant recalculaient les mêmes lignes de statistiques et l'un des
-- deux échouait.
create function private.lock_club_history()
returns void
language sql
security definer
set search_path to ''
as $function$
  select pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(private.current_club_id()::text || ':history-import', 0)
  );
$function$;

alter function private.lock_club_history() owner to club_scope;
revoke all on function private.lock_club_history()
  from public, anon, authenticated;

create function private.adopt_archived_namesakes()
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_pair record;
begin
  perform private.lock_club_history();

  for v_pair in
    with identity as materialized (
      select player.id as player_id,
        private.fold_name(coalesce(squad.full_name, player.display_name)) as name_key,
        squad.full_name is not null
          or exists (select 1 from public.profiles profile where profile.player_id = player.id) as is_member,
        exists (select 1 from public.guest_players guest where guest.player_id = player.id) as is_guest,
        exists (select 1 from public.historical_match_players played where played.player_id = player.id) as has_archive
      from public.players player
      left join lateral (
        select concat_ws(' ', sp.first_name, nullif(sp.last_name, '')) as full_name
        from public.season_players sp
        where sp.player_id = player.id
        order by sp.joined_at desc
        limit 1
      ) squad on true
    ),
    member as materialized (
      select identity.name_key, min(identity.player_id::text)::uuid as player_id
      from identity
      where identity.is_member
      group by identity.name_key
      having count(*) = 1
    )
    select archived.player_id as archived_id, member.player_id as member_id
    from identity archived
    join member on member.name_key = archived.name_key
    where archived.has_archive and not archived.is_member and not archived.is_guest
    order by archived.player_id
  loop
    -- Présents dans un même match : ce sont deux personnes.
    if exists (
      select 1
      from public.historical_match_players a
      join public.historical_match_players b on b.match_id = a.match_id
      where a.player_id = v_pair.archived_id and b.player_id = v_pair.member_id
    ) or exists (
      select 1
      from public.historical_unscored_match_contributions a
      join public.historical_unscored_match_contributions b on b.match_date = a.match_date
      where a.player_id = v_pair.archived_id and b.player_id = v_pair.member_id
    ) then
      continue;
    end if;

    -- Lignes recalculées à la fin de l'ajout ou de l'import.
    delete from public.historical_player_statistics
    where player_id = v_pair.archived_id;
    perform private.merge_player_identities(v_pair.archived_id, v_pair.member_id);
  end loop;
end;
$function$;

alter function private.adopt_archived_namesakes() owner to club_scope;
revoke all on function private.adopt_archived_namesakes()
  from public, anon, authenticated;

-- Match passé, à la main ou par fichier.
CREATE OR REPLACE FUNCTION private.history_entry_name(p_player jsonb)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_name text := nullif(btrim(regexp_replace(coalesce(p_player ->> 'name', ''), '\s+', ' ', 'g')), '');
  v_player_id uuid := nullif(p_player ->> 'player_id', '')::uuid;
  v_linked uuid;
  v_known text;
begin
  if v_name is null then
    raise exception 'Un joueur n’a pas de nom.' using errcode = '22023';
  end if;
  if char_length(v_name) > 80 then
    raise exception 'Le nom « % » est trop long.', left(v_name, 20) using errcode = '22023';
  end if;

  if v_player_id is not null then
    if not exists (select 1 from public.players player where player.id = v_player_id) then
      raise exception 'Joueur inconnu.' using errcode = '22023';
    end if;
    -- Le nom saisi désigne désormais ce joueur dans les archives.
    insert into public.historical_player_name_links (normalized_name, source_name, player_id)
    values (private.normalize_player_name(v_name), v_name, v_player_id)
    on conflict (club_id, normalized_name) do nothing;

    select link.player_id into v_linked
    from public.historical_player_name_links link
    where link.normalized_name = private.normalize_player_name(v_name);
    if v_linked is distinct from v_player_id then
      raise exception 'Deux joueurs différents portent le nom « % ». Ajoute une initiale pour les distinguer.', v_name
        using errcode = '22023';
    end if;
  else
    -- Fichier tapé sans accents, en capitales ou sans tiret (« THEO MARTIN »
    -- pour « Théo Martin ») : même joueur, on garde l'orthographe connue.
    v_known := private.known_player_spelling(v_name);
    -- Connu dès maintenant : deux orthographes dans un même match désignent
    -- la même personne.
    v_player_id := private.resolve_historical_player_name(coalesce(v_known, v_name));
    if v_known is not null then
      insert into public.historical_player_name_links (normalized_name, source_name, player_id)
      values (private.normalize_player_name(v_name), v_known, v_player_id)
      on conflict (club_id, normalized_name) do nothing;
      v_name := v_known;
    end if;
  end if;

  return v_name;
end;
$function$;

-- Un membre qui s'inscrit retrouve ses anciens matchs.
CREATE OR REPLACE FUNCTION private.find_reusable_profile_player_identity(p_display_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_normalized text := private.normalize_player_name(p_display_name);
  v_candidate uuid;
  v_candidate_count integer;
begin
  if v_normalized is null or v_normalized = '' then
    return null;
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_normalized, 0)
  );

  select count(*)::integer
    into v_candidate_count
  from (
    select distinct pa.player_id
    from public.player_aliases pa
    where private.normalize_player_name(pa.alias) = v_normalized
  ) matches;

  if v_candidate_count > 1 then
    return null;
  end if;

  if v_candidate_count = 1 then
    select pa.player_id
      into v_candidate
    from public.player_aliases pa
    where private.normalize_player_name(pa.alias) = v_normalized
    group by pa.player_id
    limit 1;
  else
    -- Même nom aux accents, tirets et apostrophes près : ses anciens matchs
    -- sont peut-être arrivés d'un fichier tapé sans accents. Plusieurs
    -- personnes possibles : on ne devine pas.
    select case when count(distinct pa.player_id) = 1
      then min(pa.player_id::text)::uuid end
      into v_candidate
    from public.player_aliases pa
    where private.fold_name(pa.alias) = private.fold_name(p_display_name);
  end if;

  if v_candidate is null then
    return null;
  end if;

  if exists (
    select 1
    from public.profiles p
    where p.player_id = v_candidate
  ) then
    return null;
  end if;

  return v_candidate;
end;
$function$;

-- Adversaire tapé dans « Nouvel événement ».
CREATE OR REPLACE FUNCTION public.get_or_create_opponent(p_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  normalized_name text := btrim(coalesce(p_name, ''));
  opponent_id uuid;
begin
  if not public.is_match_staff() then
    raise exception 'Staff role required';
  end if;

  if length(normalized_name) < 2 then
    raise exception 'Opponent name must contain at least 2 characters';
  end if;

  select o.id
    into opponent_id
  from public.opponents o
  where o.club_id = private.current_club_id()
    -- « Etoile Rouge » retrouve « Étoile Rouge » : casse, accents, tirets et
    -- apostrophes ne font pas un autre club.
    and private.fold_name(o.name) = private.fold_name(normalized_name)
  order by lower(btrim(o.name)) = lower(normalized_name) desc,
    o.created_at, o.id
  limit 1;

  if opponent_id is not null then
    return opponent_id;
  end if;

  insert into public.opponents(name)
  values (normalized_name)
  returning id into opponent_id;

  return opponent_id;
end;
$function$;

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
  v_signature text;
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
    if v_date is null or v_date > current_date then
      raise exception 'Match hors de la période historique autorisée.' using errcode = '22023';
    end if;
    v_opponent := btrim(regexp_replace(coalesce(v_row ->> 'opponent', ''), '\s+', ' ', 'g'));
    if char_length(v_opponent) < 2 or char_length(v_opponent) > 100 then
      raise exception 'Nom d’adversaire invalide.' using errcode = '22023';
    end if;
    v_key := v_date::text || '|' || private.fold_name(v_opponent);
    v_signature := (v_row ->> 'score_for') || '/' ||
                   (v_row ->> 'score_against') || '/' ||
                   coalesce(v_row ->> 'is_home', '?') || '/' ||
                   coalesce(v_row ->> 'match_type', '?');
    if v_seen ? v_key then
      if v_seen ->> v_key is distinct from v_signature then
        raise exception 'Deux matchs contradictoires le même jour contre %.',
          v_opponent using errcode = '22023';
      end if;
      v_skipped := v_skipped + 1;
      continue;
    end if;
    v_seen := v_seen || jsonb_build_object(v_key, v_signature);

    select score.score_as_grinta, score.score_adverse, score.is_home,
           score.match_type
      into v_existing
    from public.historical_match_scores score
    join public.opponents opponent on opponent.id = score.opponent_id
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

CREATE OR REPLACE FUNCTION public.admin_delete_historical_match(p_match_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;

  perform private.lock_club_history();
  delete from public.historical_match_scores score where score.id = p_match_id;
  if not found then
    return false;
  end if;

  perform private.rebuild_historical_statistics();
  return true;
end;
$function$;

-- « Présences saison passée » de la liste d'attente.
CREATE OR REPLACE FUNCTION private.ensure_sport_waitlist_base(p_season_id uuid, p_actor uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := coalesce(p_actor, (select private.uid()));
  v_previous_season_id uuid;
  v_previous_season_name text;
  v_prev_has_inapp boolean := false;
  v_previous_match_count integer := 0;
  v_max_position integer := 0;
begin
  perform private.require_sports_management_enabled();

  if v_actor is null or not exists (
    select 1 from public.profiles profile
    where profile.id = v_actor and profile.role = 'admin' and profile.status = 'active'
  ) then
    select profile.id into v_actor
    from public.profiles profile
    where profile.role = 'admin' and profile.status = 'active'
    order by profile.created_at limit 1;
  end if;
  if v_actor is null then
    raise exception 'Active administrator profile required' using errcode = '42501';
  end if;

  perform 1 from public.seasons season where season.id = p_season_id for update;
  if not found then
    raise exception 'Sport season not found' using errcode = 'PT404';
  end if;

  delete from public.sport_waitlist_entries entry
  using public.season_players player
  where entry.season_id = p_season_id
    and player.id = entry.season_player_id
    and player.season_id = entry.season_id
    and player.is_coach;

  select previous.id, previous.name into v_previous_season_id, v_previous_season_name
  from public.seasons current
  join public.seasons previous on previous.name < current.name
  where current.id = p_season_id
  order by previous.name desc, previous.created_at desc limit 1;

  if v_previous_season_id is not null then
    select exists (
      select 1 from public.match_attendance attendance
      join public.matches match on match.id = attendance.match_id
      where match.season_id = v_previous_season_id
    ) into v_prev_has_inapp;
  end if;

  if v_prev_has_inapp then
    select count(*)::integer into v_previous_match_count
    from public.matches match
    where match.season_id = v_previous_season_id and match.status in ('termine', 'archive');
  elsif v_previous_season_name is not null then
    select coalesce(max(h.matches_played), 0)::integer into v_previous_match_count
    from public.historical_player_statistics h
    where h.scope = 'previous' and h.season_name = v_previous_season_name;
  end if;

  select coalesce(max(entry.position), 0) into v_max_position
  from public.sport_waitlist_entries entry where entry.season_id = p_season_id;

  insert into public.sport_waitlist_entries (
    season_id, season_player_id, position, previous_season_attendance_count,
    previous_season_match_count, source, created_by, updated_by
  )
  select
    p_season_id, player.id,
    v_max_position + row_number() over (
      order by coalesce(previous_stats.attendance_count, 0) asc,
        player.position asc nulls last, lower(player.first_name),
        lower(player.last_name), player.id
    )::integer,
    coalesce(previous_stats.attendance_count, 0),
    v_previous_match_count,
    case when v_max_position = 0 then 'previous_season_attendance' else 'new_player' end,
    v_actor, v_actor
  from public.season_players player
  left join lateral (
    select case when v_prev_has_inapp then inapp.cnt else hist.mp end as attendance_count
    from (
      select count(distinct attendance.match_id)::integer as cnt
      from public.season_players previous_player
      join public.match_attendance attendance on attendance.season_player_id = previous_player.id
      join public.matches previous_match on previous_match.id = attendance.match_id
        and previous_match.status in ('termine', 'archive')
      where v_previous_season_id is not null
        and previous_player.season_id = v_previous_season_id
        and (
          (previous_player.profile_id is not null and previous_player.profile_id = player.profile_id)
          or private.fold_name(concat_ws(' ', previous_player.first_name, nullif(previous_player.last_name, '')))
             = private.fold_name(concat_ws(' ', player.first_name, nullif(player.last_name, '')))
        )
    ) inapp
    cross join (
      select max(h.matches_played)::integer as mp
      from public.historical_player_statistics h
      where h.scope = 'previous'
        and (v_previous_season_name is null or h.season_name = v_previous_season_name)
        and (
          (h.profile_id is not null and h.profile_id = player.profile_id)
          or private.fold_name(h.player_name)
             = private.fold_name(concat_ws(' ', player.first_name, nullif(player.last_name, '')))
        )
    ) hist
  ) previous_stats on true
  where player.season_id = p_season_id
    and player.is_active
    and not player.is_coach
    and not exists (
      select 1 from public.sport_waitlist_entries existing
      where existing.season_player_id = player.id
    )
  order by coalesce(previous_stats.attendance_count, 0) asc,
    player.position asc nulls last, lower(player.first_name),
    lower(player.last_name), player.id;
end;
$function$;

-- Saison par saison, sur la fiche du joueur.
CREATE OR REPLACE FUNCTION private.get_player_season_statistics(p_full_name text, p_is_goalkeeper boolean, p_profile_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(season_name text, is_current boolean, matches_played integer, wins integer, draws integer, losses integer, goals integer, hdm integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_name text := private.fold_name(coalesce(p_full_name, ''));
begin
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;

  return query
  with open_season as (
    select se.name
    from public.seasons se
    where se.status = 'open'
    order by se.created_at desc
    limit 1
  ),
  -- La ligne Carrière que la fiche affiche : même choix que l'application
  -- (compte, ou nom complet et poste ; la plus fournie en matchs d'abord).
  card as (
    select v.archive_player_id, v.app_full_name, v.is_goalkeeper
    from public.v_statistics_players v
    where v.period_key = 'all_time'
      and (
        (p_profile_id is not null and v.profile_id = p_profile_id)
        or (
          v_name <> ''
          and v.is_goalkeeper = p_is_goalkeeper
          and private.fold_name(v.player_name) = v_name
        )
      )
    order by v.matches_played desc, v.goals desc, lower(v.player_name)
    limit 1
  ),
  -- Ses deux composantes, et elles seules : l'identité de sa ligne d'archive,
  -- dont l'archive match par match suit les matchs, et son groupe
  -- d'effectifs (nom, aux accents près, et poste).
  ids as (
    select card.archive_player_id as player_id
    from card
    where card.archive_player_id is not null
  ),
  archive_matches as (
    select
      case
        when extract(month from s.match_date) >= 7
          then extract(year from s.match_date)::integer
        else extract(year from s.match_date)::integer - 1
      end as start_year,
      bool_or(hmp.is_present) as is_present,
      max(s.score_as_grinta) as goals_for,
      max(s.score_adverse) as goals_against,
      sum(hmp.goals)::integer as goals,
      bool_or(hmp.is_motm) as is_motm
    from public.historical_match_players hmp
    join public.historical_match_scores s on s.id = hmp.match_id
    where hmp.player_id in (select ids.player_id from ids)
    group by hmp.match_id, s.match_date
  ),
  archive_seasons as (
    select
      am.start_year::text || '-' || (am.start_year + 1)::text as season_name,
      count(*) filter (where am.is_present)::integer as matches_played,
      count(*) filter (
        where am.is_present and am.goals_for > am.goals_against
      )::integer as wins,
      count(*) filter (
        where am.is_present and am.goals_for = am.goals_against
      )::integer as draws,
      count(*) filter (
        where am.is_present and am.goals_for < am.goals_against
      )::integer as losses,
      coalesce(sum(am.goals), 0)::integer as goals,
      count(*) filter (where am.is_motm)::integer as hdm
    from archive_matches am
    group by am.start_year
  ),
  unscored_seasons as (
    select
      us.start_year::text || '-' || (us.start_year + 1)::text as season_name,
      0 as matches_played,
      0 as wins,
      0 as draws,
      0 as losses,
      coalesce(sum(us.goals), 0)::integer as goals,
      count(*) filter (where us.is_motm)::integer as hdm
    from (
      select
        case
          when extract(month from c.match_date) >= 7
            then extract(year from c.match_date)::integer
          else extract(year from c.match_date)::integer - 1
        end as start_year,
        c.goals,
        c.is_motm
      from public.historical_unscored_match_contributions c
      where c.player_id in (select ids.player_id from ids)
    ) us
    group by us.start_year
  ),
  app_rows as (
    select sp.id, sp.season_id
    from public.season_players sp
    join card
      on private.fold_name(concat_ws(' ', sp.first_name, nullif(sp.last_name, '')))
        = private.fold_name(card.app_full_name)
     and sp.is_goalkeeper = card.is_goalkeeper
    where not sp.is_coach
  ),
  app_present as (
    -- Par ligne d'effectif, comme la vue : la fiche retombe sur sa ligne.
    select distinct r.id, present.match_id, m.season_id, m.score_as_grinta, m.score_adverse
    from (
      select ma.match_id, ma.season_player_id from public.match_attendance ma
      union
      select st.match_id, st.season_player_id from public.match_player_stats st
      union
      select mvp.match_id, mvp.season_player_id from public.match_man_of_match mvp
    ) present
    join app_rows r on r.id = present.season_player_id
    join public.matches m
      on m.id = present.match_id
     and m.status in ('termine', 'archive')
  ),
  app_results as (
    select
      ap.season_id,
      count(*)::integer as matches_played,
      count(*) filter (where ap.score_as_grinta > ap.score_adverse)::integer as wins,
      count(*) filter (where ap.score_as_grinta = ap.score_adverse)::integer as draws,
      count(*) filter (where ap.score_as_grinta < ap.score_adverse)::integer as losses
    from app_present ap
    group by ap.season_id
  ),
  app_goals as (
    select r.season_id, coalesce(sum(st.goals), 0)::integer as goals
    from public.match_player_stats st
    join app_rows r on r.id = st.season_player_id
    join public.matches m
      on m.id = st.match_id
     and m.status in ('termine', 'archive')
    group by r.season_id
  ),
  app_mvp as (
    select r.season_id, count(distinct (r.id, mvp.match_id))::integer as hdm
    from public.match_man_of_match mvp
    join app_rows r on r.id = mvp.season_player_id
    join public.matches m
      on m.id = mvp.match_id
     and m.status in ('termine', 'archive')
    group by r.season_id
  ),
  app_seasons as (
    select
      se.name as season_name,
      ar.matches_played,
      ar.wins,
      ar.draws,
      ar.losses,
      coalesce(g.goals, 0) as goals,
      coalesce(mv.hdm, 0) as hdm
    from app_results ar
    join public.seasons se on se.id = ar.season_id
    left join app_goals g on g.season_id = ar.season_id
    left join app_mvp mv on mv.season_id = ar.season_id
  )
  select
    u.season_name,
    coalesce(u.season_name = (select os.name from open_season os), false),
    sum(u.matches_played)::integer,
    sum(u.wins)::integer,
    sum(u.draws)::integer,
    sum(u.losses)::integer,
    sum(u.goals)::integer,
    sum(u.hdm)::integer
  from (
    select * from archive_seasons
    union all
    select * from unscored_seasons
    union all
    select * from app_seasons
  ) u
  group by u.season_name
  order by u.season_name;
end;
$function$;
