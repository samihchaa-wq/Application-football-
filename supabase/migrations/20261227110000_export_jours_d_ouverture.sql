-- « Télécharger mes données » : ajoute les jours où le membre a ouvert l'appli.
--
-- L'appli les compte depuis novembre 2026 (private.profile_daily_visits) ; ils
-- donnent des badges et les gestes de l'avatar. La politique de confidentialité
-- du 27/12/2026 le dit : l'export doit donc les contenir. L'avatar y est déjà,
-- sa table est publique (20261225110000). Même fonction que 20261217010000, un
-- seul bloc change.
create or replace function public.export_my_data() returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_uid uuid := private.uid();
  v_table record;
  v_rows jsonb;
  v_result jsonb;
  v_sp uuid[];
  v_player uuid;
  -- Colonnes jamais exportées : secrets des abonnements de notification, et
  -- identifiants d'autres personnes (qui a modifié la ligne).
  v_hidden text[] := array[
    'p256dh', 'auth', 'endpoint', 'token', 'token_hash',
    'created_by', 'updated_by', 'availability_updated_by',
    'selection_updated_by', 'final_presence_confirmed_by'
  ];
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = '42501';
  end if;

  v_result := jsonb_build_object(
    'exported_at', now(),
    'format', 'Export des données personnelles, version 2',
    'club', (select to_jsonb(club) - 'invite_code' from public.clubs club
             where club.id = private.current_club_id()),
    'profile', (select to_jsonb(profile) from public.profiles profile
                where profile.id = v_uid)
  );

  -- Chaque table du schéma public qui rattache une ligne à un profil.
  for v_table in
    select c.table_name, c.column_name
    from information_schema.columns c
    join information_schema.tables t
      on t.table_schema = c.table_schema and t.table_name = c.table_name
    where c.table_schema = 'public'
      and t.table_type = 'BASE TABLE'
      and c.column_name in ('profile_id', 'voter_profile_id')
      and c.table_name <> 'profiles'
    order by c.table_name
  loop
    execute format(
      'select coalesce(jsonb_agg(to_jsonb(row_data) - $2), ''[]''::jsonb) '
      'from public.%I row_data where row_data.%I = $1',
      v_table.table_name, v_table.column_name
    )
    into v_rows
    using v_uid, v_hidden;

    if jsonb_array_length(v_rows) > 0 then
      v_result := v_result || jsonb_build_object(v_table.table_name, v_rows);
    end if;
  end loop;

  -- Faits sportifs rattachés à ses fiches d'effectif (présences, stats de
  -- match, homme du match, participations, file d'attente, photos de maillot,
  -- bilan de saison). Les votes reçus ne sont jamais exportés : anonymes.
  select coalesce(array_agg(sp.id), '{}') into v_sp
  from public.season_players sp where sp.profile_id = v_uid;

  for v_table in
    select c.table_name
    from information_schema.columns c
    join information_schema.tables t
      on t.table_schema = c.table_schema and t.table_name = c.table_name
    where c.table_schema = 'public'
      and t.table_type = 'BASE TABLE'
      and c.column_name = 'season_player_id'
      and c.table_name <> 'season_players'
      and c.table_name not like '%motm_votes%'
    order by c.table_name
  loop
    execute format(
      'select coalesce(jsonb_agg(to_jsonb(row_data) - $2), ''[]''::jsonb) '
      'from public.%I row_data where row_data.season_player_id = any($1)',
      v_table.table_name
    )
    into v_rows
    using v_sp, v_hidden;

    if jsonb_array_length(v_rows) > 0 then
      v_result := v_result || jsonb_build_object(v_table.table_name, v_rows);
    end if;
  end loop;

  -- Historique rattaché à sa fiche joueur et noms alternatifs enregistrés.
  select profile.player_id into v_player from public.profiles profile where profile.id = v_uid;
  if v_player is not null then
    for v_table in
      select c.table_name
      from information_schema.columns c
      join information_schema.tables t
        on t.table_schema = c.table_schema and t.table_name = c.table_name
      where c.table_schema = 'public'
        and t.table_type = 'BASE TABLE'
        and c.column_name = 'player_id'
        and c.table_name in (
          'historical_match_players', 'historical_unscored_match_contributions',
          'player_aliases'
        )
      order by c.table_name
    loop
      execute format(
        'select coalesce(jsonb_agg(to_jsonb(row_data) - $2), ''[]''::jsonb) '
        'from public.%I row_data where row_data.player_id = $1',
        v_table.table_name
      )
      into v_rows
      using v_player, v_hidden;

      if jsonb_array_length(v_rows) > 0 then
        v_result := v_result || jsonb_build_object(v_table.table_name, v_rows);
      end if;
    end loop;
  end if;

  -- Jours où il a ouvert l'appli (badges « jours sur l'appli ») et historique
  -- des notifications : ces deux tables sont dans le schéma privé.
  v_result := v_result || jsonb_build_object(
    'app_opening_days',
    coalesce((select jsonb_agg(visit.day order by visit.day)
              from private.profile_daily_visits visit
              where visit.profile_id = v_uid), '[]'::jsonb),
    'notification_history',
    coalesce((select jsonb_agg(to_jsonb(history))
              from private.notification_history history
              where history.profile_id = v_uid), '[]'::jsonb)
  );

  return v_result;
end;
$$;
