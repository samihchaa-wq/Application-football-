-- Un compte peut toujours être supprimé, quoi qu'il ait fait dans le club.
--
-- Avant :
--   * un administrateur qui avait publié une composition, créé un événement du
--     club ou créé un match d'une saison archivée ne pouvait pas supprimer son
--     compte (erreur), et le ménage des comptes inactifs échouait pour lui ;
--   * 24 h après un match, sa composition publiée refusait toute écriture : le
--     joueur qui supprimait son compte gardait son vrai nom dans l'historique
--     du club, au lieu de « Ancien joueur » ;
--   * son nom de buteur ou de passeur restait dans les anciens comptes rendus ;
--   * l'alerte prévue dans ce cas pour l'éditeur n'était jamais enregistrée :
--     la fonction n'avait pas le droit d'écrire dans cette table.

-- 1. Une composition, un événement ou un match restent sans leur auteur.
alter table public.match_compositions
  drop constraint match_compositions_check,
  add constraint match_compositions_check check (
    (version = 0 and published_at is null and published_by is null)
    or (version > 0 and published_at is not null)
  );

alter table public.club_events
  alter column created_by drop not null,
  drop constraint club_events_created_by_fkey,
  add constraint club_events_created_by_fkey
    foreign key (created_by) references auth.users(id) on delete set null;

CREATE OR REPLACE FUNCTION private.guard_match_season_finality()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_source_status text;
  v_target_status text;
  v_archive_only boolean := false;
begin
  if tg_op = 'INSERT' then
    select season.status
    into v_target_status
    from public.seasons season
    where season.id = new.season_id
    for share;

    if not found or v_target_status <> 'open' then
      raise exception 'Un match ne peut être ajouté qu''à une saison ouverte.'
        using errcode = '22023';
    end if;

    return new;
  end if;

  select season.status
  into v_source_status
  from public.seasons season
  where season.id = old.season_id;

  if tg_op = 'DELETE' then
    if v_source_status = 'archived' then
      raise exception 'Les matchs d’une saison archivée ne peuvent plus être modifiés.'
        using errcode = '22023';
    end if;

    return old;
  end if;

  if new.season_id is distinct from old.season_id then
    if v_source_status = 'archived' then
      raise exception 'Les matchs d’une saison archivée ne peuvent plus être modifiés.'
        using errcode = '22023';
    end if;

    select season.status
    into v_target_status
    from public.seasons season
    where season.id = new.season_id
    for share;

    if not found or v_target_status <> 'open' then
      raise exception 'Un match ne peut être déplacé que vers une saison ouverte.'
        using errcode = '22023';
    end if;

    return new;
  end if;

  if v_source_status = 'archived' then
    -- Keep the harmless housekeeping transition supported when a season was
    -- archived with a finished match after its correction window had closed.
    v_archive_only := old.status = 'termine'
      and new.status = 'archive'
      and (
        to_jsonb(new) - array['status', 'updated_at']::text[]
      ) = (
        to_jsonb(old) - array['status', 'updated_at']::text[]
      );

    -- Le compte de l'auteur est effacé : le match, lui, ne change pas.
    if not v_archive_only
       and not (
         new.created_by is null
         and to_jsonb(new) - array['created_by', 'updated_at']::text[]
           = to_jsonb(old) - array['created_by', 'updated_at']::text[]
       ) then
      raise exception 'Les matchs d’une saison archivée ne peuvent plus être modifiés.'
        using errcode = '22023';
    end if;
  end if;

  return new;
end;
$function$;

-- 2. Le verrou des 24 h protège la composition, pas les noms.
CREATE OR REPLACE FUNCTION private.guard_finished_match_composition_write()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_match_id uuid;
  v_status text;
  v_allowed text := coalesce(
    current_setting('as_grinta.allow_postmatch_composition_write', true),
    'off'
  );
  v_is_cascade_delete boolean := tg_op = 'DELETE' and pg_trigger_depth() > 1;
  v_full_match_delete boolean := tg_op = 'DELETE' and coalesce(
    current_setting('as_grinta.allow_match_delete', true),
    'off'
  ) = 'on';
begin
  v_match_id := case when tg_op = 'DELETE' then old.match_id else new.match_id end;

  select match.status::text into v_status
  from public.matches match
  where match.id = v_match_id;

  if v_status in ('termine', 'archive')
     and not v_is_cascade_delete
     and not v_full_match_delete then
    if v_allowed not in ('on', 'identity') then
      raise exception 'Finished match compositions are immutable'
        using errcode = '55000';
    end if;

    -- Compte effacé ou joueur renommé : seuls des noms changent, jamais la
    -- composition. Possible à tout moment.
    if v_allowed <> 'identity' or tg_op <> 'UPDATE' then
      perform private.assert_match_postgame_correction_open(v_match_id);
    end if;
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$function$;

-- 3. Le nom du buteur et du passeur s'efface aussi des anciens comptes rendus.
CREATE OR REPLACE FUNCTION private.rename_player_in_jsonb(p_doc jsonb, p_ids text[], p_old_names text[], p_display text, p_first text, p_last text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare
  v_entry record;
  v_out jsonb;
  v_is_player boolean;
begin
  if p_doc is null then
    return null;
  end if;

  case jsonb_typeof(p_doc)
  when 'object' then
    v_is_player := exists (
      select 1 from jsonb_each_text(p_doc) field
      where field.key in (
          'id', 'player_id', 'season_player_id', 'guest_player_id',
          'profile_id', 'participant_id'
        )
        and field.value = any(p_ids)
    );
    v_out := '{}'::jsonb;
    for v_entry in select key, value from jsonb_each(p_doc) loop
      if v_is_player and jsonb_typeof(v_entry.value) = 'string'
         and v_entry.key in (
           'name', 'display_name', 'player_name', 'scorer_name', 'full_name',
           'nickname'
         ) then
        v_out := v_out || jsonb_build_object(v_entry.key, p_display);
      elsif v_is_player and jsonb_typeof(v_entry.value) = 'string'
            and v_entry.key = 'first_name' then
        v_out := v_out || jsonb_build_object(v_entry.key, p_first);
      elsif v_is_player and jsonb_typeof(v_entry.value) = 'string'
            and v_entry.key = 'last_name' then
        v_out := v_out || jsonb_build_object(v_entry.key, p_last);
      elsif v_is_player and jsonb_typeof(v_entry.value) = 'string'
            and v_entry.key = 'last_initial' then
        v_out := v_out || jsonb_build_object(v_entry.key, upper(left(p_last, 1)));
      elsif v_is_player and jsonb_typeof(v_entry.value) = 'string'
            and v_entry.key = 'surnom' then
        v_out := v_out || jsonb_build_object(v_entry.key, '');
      -- Buteur et passeur : l'identifiant est à côté, sous un autre nom.
      elsif v_entry.key in ('scorer_name', 'assist_name')
            and p_doc ->> replace(v_entry.key, '_name', '_participant_id') = any(p_ids) then
        v_out := v_out || jsonb_build_object(v_entry.key, p_display);
      else
        v_out := v_out || jsonb_build_object(
          v_entry.key,
          private.rename_player_in_jsonb(
            v_entry.value, p_ids, p_old_names, p_display, p_first, p_last
          )
        );
      end if;
    end loop;
    return v_out;
  when 'array' then
    return coalesce((
      select jsonb_agg(
        private.rename_player_in_jsonb(
          element.value, p_ids, p_old_names, p_display, p_first, p_last
        )
        order by element.ordinality
      )
      from jsonb_array_elements(p_doc) with ordinality element(value, ordinality)
    ), '[]'::jsonb);
  when 'string' then
    if private.normalize_player_name(p_doc #>> '{}') = any(p_old_names) then
      return to_jsonb(p_display);
    end if;
    return p_doc;
  else
    return p_doc;
  end case;
end;
$function$;

-- 4. Mêmes fonctions qu'avant ; elles annoncent un changement de nom.
CREATE OR REPLACE FUNCTION private.rename_player_everywhere(p_player_id uuid, p_mode text)
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_club uuid := (select private.current_club_id());
  v_player public.players%rowtype;
  v_first text;
  v_last text;
  v_base_first text;
  v_base_last text;
  v_display text;
  v_candidate text;
  v_suffix integer := 1;
  v_old text[];
  v_ids text[];
  v_new_norm text;
begin
  if p_mode is null or p_mode not in ('short', 'anonymous') then
    raise exception 'Choix invalide.' using errcode = '22023';
  end if;

  select * into v_player
  from public.players player
  where player.id = p_player_id and player.club_id = v_club
  for update;
  if not found then
    raise exception 'Joueur introuvable.' using errcode = 'PT404';
  end if;

  -- Prénom et nom connus : effectif de saison, puis invité, puis le libellé.
  select nullif(btrim(sp.first_name), ''), nullif(btrim(sp.last_name), '')
  into v_first, v_last
  from public.season_players sp
  where sp.player_id = p_player_id
  limit 1;
  if v_first is null then
    select nullif(btrim(g.first_name), ''), nullif(btrim(g.last_name), '')
    into v_first, v_last
    from public.guest_players g
    where g.player_id = p_player_id
    order by g.created_at desc
    limit 1;
  end if;
  if v_first is null then
    v_first := split_part(btrim(v_player.display_name), ' ', 1);
    v_last := nullif(btrim(substr(btrim(v_player.display_name), length(v_first) + 1)), '');
  end if;

  if p_mode = 'short' then
    if v_last is null then
      raise exception 'Ce joueur n''a pas de nom de famille à raccourcir : choisis « Ancien joueur ».'
        using errcode = '22023';
    end if;
    v_base_first := v_first;
    v_base_last := upper(left(v_last, 1)) || '.';
  else
    v_base_first := 'Ancien';
    v_base_last := 'joueur';
  end if;

  -- Tous les noms déjà portés par ce joueur, normalisés.
  select array_agg(distinct normalized) filter (where normalized is not null)
  into v_old
  from (
    select private.normalize_player_name(v_player.display_name) as normalized
    union all
    select private.normalize_player_name(alias.alias)
    from public.player_aliases alias where alias.player_id = p_player_id
    union all
    select private.normalize_player_name(btrim(sp.first_name || ' ' || coalesce(sp.last_name, '')))
    from public.season_players sp where sp.player_id = p_player_id
    union all
    select private.normalize_player_name(btrim(g.first_name || ' ' || coalesce(g.last_name, '')))
    from public.guest_players g where g.player_id = p_player_id
    union all
    select private.normalize_player_name(btrim(profile.first_name || ' ' || coalesce(profile.last_name, '')))
    from public.profiles profile where profile.player_id = p_player_id
    union all
    select link.normalized_name
    from public.historical_player_name_links link where link.player_id = p_player_id
    union all
    select private.normalize_player_name(h.player_name)
    from public.historical_player_statistics h where h.player_id = p_player_id
  ) names;

  -- Nouveau nom unique dans le club : deux « Ancien joueur » ou deux
  -- « Yves D. » ne doivent jamais se confondre.
  loop
    v_last := v_base_last || case when v_suffix > 1 then ' ' || v_suffix else '' end;
    v_candidate := v_base_first || ' ' || v_last;
    v_new_norm := private.normalize_player_name(v_candidate);
    exit when not exists (
        select 1 from public.players other
        where other.club_id = v_club and other.id <> p_player_id
          and private.normalize_player_name(other.display_name) = v_new_norm
      )
      and not exists (
        select 1 from public.player_aliases alias
        where alias.club_id = v_club and alias.player_id <> p_player_id
          and private.normalize_player_name(alias.alias) = v_new_norm
      )
      and not exists (
        select 1 from public.historical_player_name_links link
        where link.club_id = v_club and link.player_id <> p_player_id
          and link.normalized_name = v_new_norm
      )
      and not exists (
        select 1 from public.historical_player_statistics h
        where h.club_id = v_club and h.player_id <> p_player_id
          and private.normalize_player_name(h.player_name) = v_new_norm
      );
    v_suffix := v_suffix + 1;
  end loop;
  v_display := v_candidate;
  v_old := array_remove(v_old, v_new_norm);

  -- Identifiants sous lesquels ce joueur apparaît dans les documents.
  select array_agg(distinct id) filter (where id is not null)
  into v_ids
  from (
    select p_player_id::text as id
    union all
    select sp.id::text from public.season_players sp where sp.player_id = p_player_id
    union all
    select sp.profile_id::text from public.season_players sp where sp.player_id = p_player_id
    union all
    select profile.id::text from public.profiles profile where profile.player_id = p_player_id
    union all
    select g.id::text from public.guest_players g where g.player_id = p_player_id
    union all
    select participant.id::text
    from public.match_sport_participants participant
    where participant.season_player_id in (
        select sp.id from public.season_players sp where sp.player_id = p_player_id
      )
      or participant.guest_player_id in (
        select g.id from public.guest_players g where g.player_id = p_player_id
      )
  ) ids;

  -- Les compositions de matchs terminés sont protégées : la réécriture du
  -- nom est la seule modification autorisée ici.
  perform set_config('as_grinta.allow_postmatch_composition_write', 'identity', true);

  -- a. Le nouveau nom désigne d'abord le même joueur.
  insert into public.historical_player_name_links (normalized_name, source_name, player_id)
  values (v_new_norm, v_display, p_player_id)
  on conflict (club_id, normalized_name) do update
  set player_id = excluded.player_id, source_name = excluded.source_name, updated_at = now();

  -- b. Tables où le nom est une colonne.
  update public.players set display_name = v_display, updated_at = now()
  where id = p_player_id;
  update public.season_players set first_name = v_base_first, last_name = v_last
  where player_id = p_player_id;
  update public.guest_players set first_name = v_base_first, last_name = v_last
  where player_id = p_player_id;
  -- Compte encore présent mais inactif (archivé) : son nom suit aussi.
  update public.profiles set first_name = v_base_first, last_name = v_last, surnom = ''
  where player_id = p_player_id and status <> 'active';
  update public.historical_player_statistics set player_name = v_display
  where player_id = p_player_id;
  update public.historical_match_players set source_name = v_display
  where player_id = p_player_id;
  update private.match_live_notification_events set scorer_name = v_display
  where club_id = v_club and private.normalize_player_name(scorer_name) = any(v_old);

  -- c. Documents JSON (seules les lignes qui changent sont réécrites).
  with rewritten as (
    select d.match_id,
      private.rename_player_in_jsonb(d.field_players, v_ids, v_old, v_display, v_base_first, v_last) as field_players,
      private.rename_player_in_jsonb(d.bench_players, v_ids, v_old, v_display, v_base_first, v_last) as bench_players,
      private.rename_player_in_jsonb(d.present_names, v_ids, v_old, v_display, v_base_first, v_last) as present_names,
      private.rename_player_in_jsonb(d.motm_names, v_ids, v_old, v_display, v_base_first, v_last) as motm_names,
      private.rename_player_in_jsonb(d.scorers, v_ids, v_old, v_display, v_base_first, v_last) as scorers
    from public.historical_match_details d
    where d.club_id = v_club
  )
  update public.historical_match_details d
  set field_players = r.field_players, bench_players = r.bench_players,
      present_names = r.present_names, motm_names = r.motm_names, scorers = r.scorers
  from rewritten r
  where d.match_id = r.match_id
    and (d.field_players, d.bench_players, d.present_names, d.motm_names, d.scorers)
      is distinct from (r.field_players, r.bench_players, r.present_names, r.motm_names, r.scorers);

  update public.match_composition_publications t
  set snapshot = private.rename_player_in_jsonb(t.snapshot, v_ids, v_old, v_display, v_base_first, v_last)
  where t.club_id = v_club
    and t.snapshot is distinct from
      private.rename_player_in_jsonb(t.snapshot, v_ids, v_old, v_display, v_base_first, v_last);

  update public.match_sport_finalization_versions t
  set snapshot = private.rename_player_in_jsonb(t.snapshot, v_ids, v_old, v_display, v_base_first, v_last)
  where t.club_id = v_club
    and t.snapshot is distinct from
      private.rename_player_in_jsonb(t.snapshot, v_ids, v_old, v_display, v_base_first, v_last);

  update public.match_live_sessions t
  set starting_lineup_snapshot = private.rename_player_in_jsonb(t.starting_lineup_snapshot, v_ids, v_old, v_display, v_base_first, v_last)
  where t.club_id = v_club
    and t.starting_lineup_snapshot is distinct from
      private.rename_player_in_jsonb(t.starting_lineup_snapshot, v_ids, v_old, v_display, v_base_first, v_last);

  update public.match_sport_participant_events t
  set old_value = private.rename_player_in_jsonb(t.old_value, v_ids, v_old, v_display, v_base_first, v_last),
      new_value = private.rename_player_in_jsonb(t.new_value, v_ids, v_old, v_display, v_base_first, v_last)
  where t.club_id = v_club
    and (t.old_value, t.new_value) is distinct from (
      private.rename_player_in_jsonb(t.old_value, v_ids, v_old, v_display, v_base_first, v_last),
      private.rename_player_in_jsonb(t.new_value, v_ids, v_old, v_display, v_base_first, v_last)
    );

  update private.sport_admin_audit_log t
  set metadata = private.rename_player_in_jsonb(t.metadata, v_ids, v_old, v_display, v_base_first, v_last)
  where t.club_id = v_club
    and t.metadata is distinct from
      private.rename_player_in_jsonb(t.metadata, v_ids, v_old, v_display, v_base_first, v_last);

  update private.profile_badge_audit_log t
  set metadata = private.rename_player_in_jsonb(t.metadata, v_ids, v_old, v_display, v_base_first, v_last),
      state_before = private.rename_player_in_jsonb(t.state_before, v_ids, v_old, v_display, v_base_first, v_last),
      state_after = private.rename_player_in_jsonb(t.state_after, v_ids, v_old, v_display, v_base_first, v_last)
  where t.club_id = v_club
    and (t.metadata, t.state_before, t.state_after) is distinct from (
      private.rename_player_in_jsonb(t.metadata, v_ids, v_old, v_display, v_base_first, v_last),
      private.rename_player_in_jsonb(t.state_before, v_ids, v_old, v_display, v_base_first, v_last),
      private.rename_player_in_jsonb(t.state_after, v_ids, v_old, v_display, v_base_first, v_last)
    );

  -- d. Les anciens noms ne désignent plus personne.
  delete from public.historical_player_name_links
  where player_id = p_player_id and normalized_name <> v_new_norm;
  delete from public.player_aliases
  where player_id = p_player_id
    and private.normalize_player_name(alias) <> v_new_norm;

  -- Trace sans l'ancien nom.
  insert into private.sport_admin_audit_log (actor_profile_id, action, metadata)
  values (
    (select private.uid()),
    'rename_former_player',
    jsonb_build_object('player_id', p_player_id, 'mode', p_mode)
  );

  return v_display;
end;
$function$;

create function private.report_anonymization_failure(p_player_id uuid, p_state text)
returns void
language sql
security definer
set search_path to ''
as $function$
  insert into private.payment_alerts (kind, stripe_object_id, message)
  values (
    'anonymization_failed',
    'anonymize:' || p_player_id::text,
    left('Joueur ' || p_player_id::text || ' non anonymisé à la suppression du compte ('
      || p_state || '). À faire : select private.anonymize_player(''' || p_player_id::text
      || ''');', 500)
  )
  on conflict (stripe_object_id) do update
    set updated_at = now(), resolved_at = null, resolved_by = null;
$function$;
revoke all on function private.report_anonymization_failure(uuid, text)
  from public, anon, authenticated;
grant execute on function private.report_anonymization_failure(uuid, text) to club_scope;

CREATE OR REPLACE FUNCTION private.prepare_profile_for_hard_deletion(p_profile_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_player_id uuid;
begin
  if p_profile_id is null then
    raise exception 'Profile id is required' using errcode = '22023';
  end if;
  if p_profile_id = '00000000-0000-0000-0000-000000000001'::uuid then
    raise exception 'Technical profile cannot be deleted' using errcode = '22023';
  end if;
  -- Comptes de démonstration : partagés entre prospects, jamais supprimés
  -- depuis l'application (remis à neuf chaque nuit par le script de démo).
  if private.is_demo_profile(p_profile_id)
     and coalesce(current_setting('pf.demo_reset', true), '') <> 'on' then
    raise exception 'Les comptes de démonstration ne peuvent pas être supprimés.'
      using errcode = '42501';
  end if;

  -- Il quitte l'effectif et les matchs à venir, pendant que son nom et le lien
  -- vers sa fiche existent encore. Un échec ici ne doit jamais empêcher
  -- l'effacement du compte.
  begin
    perform private.withdraw_profile_from_team(p_profile_id);
  exception when others then
    raise warning 'Joueur non retiré des matchs à venir : % (%)', sqlerrm, sqlstate;
  end;

  -- Le joueur reste dans l'historique du club sous le nom « Ancien joueur »
  -- (politique de confidentialité), sa photo est effacée. Un échec ici ne
  -- doit jamais empêcher l'effacement du compte : l'éditeur peut alors
  -- anonymiser le joueur à la main (private.anonymize_player).
  for v_player_id in
    select distinct linked.player_id
    from (
      select profile.player_id from public.profiles profile
      where profile.id = p_profile_id and profile.player_id is not null
      union
      select season_player.player_id from public.season_players season_player
      where season_player.profile_id = p_profile_id
    ) linked
  loop
    begin
      perform private.rename_player_everywhere(v_player_id, 'anonymous');
      update public.season_players set photo_url = null
      where player_id = v_player_id and photo_url is not null;
    exception when others then
      raise warning 'Joueur % non anonymisé : % (%)', v_player_id, sqlerrm, sqlstate;
      -- Alerte « À faire » pour l'éditeur (anonymisation à la main). Elle
      -- ne doit jamais, à son tour, empêcher l'effacement du compte.
      begin
        perform private.report_anonymization_failure(v_player_id, sqlstate);
      exception when others then
        raise warning 'Alerte anonymisation impossible pour % : %', v_player_id, sqlerrm;
      end;
    end;
  end loop;

  -- Données propres au compte : effacées.
  delete from public.sport_availability_notification_events
  where profile_id = p_profile_id;
  delete from public.match_sport_motm_votes
  where voter_profile_id = p_profile_id;

  -- Traces d'auteur : vidées (« compte supprimé »).
  perform set_config('as_grinta.allow_postmatch_composition_write', 'identity', true);

  update private.sport_admin_audit_log set actor_profile_id = null
  where actor_profile_id = p_profile_id;
  update public.guest_players set created_by = null where created_by = p_profile_id;
  update public.guest_players set updated_by = null where updated_by = p_profile_id;
  update public.match_composition_publications set published_by = null
  where published_by = p_profile_id;
  update public.match_compositions set last_modified_by = null
  where last_modified_by = p_profile_id;
  update public.match_compositions set published_by = null
  where published_by = p_profile_id;
  update public.match_sport_finalization_versions set created_by = null
  where created_by = p_profile_id;
  update public.match_sport_finalizations set validated_by = null
  where validated_by = p_profile_id;
  update public.match_sport_finalizations set corrected_by = null
  where corrected_by = p_profile_id;
  update public.match_sport_workflows set created_by = null where created_by = p_profile_id;
  update public.match_sport_workflows set updated_by = null where updated_by = p_profile_id;
  update public.sport_waitlist_entries set created_by = null where created_by = p_profile_id;
  update public.sport_waitlist_entries set updated_by = null where updated_by = p_profile_id;
  update public.match_live_events set created_by = null where created_by = p_profile_id;
  update public.match_live_sessions set updated_by = null where updated_by = p_profile_id;
  update public.matches set created_by = null where created_by = p_profile_id;
end;
$function$;
