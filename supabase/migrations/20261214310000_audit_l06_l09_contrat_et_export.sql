-- Audit L06 + L09 : preuve d'acceptation du contrat par un club existant, et
-- export des données du club par son administrateur.

-- 1. Contrat : version acceptée et acceptation d'une nouvelle version.
create function public.admin_get_club_contract()
returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_row public.club_contract_acceptances;
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  select * into v_row
  from public.club_contract_acceptances acceptance
  where acceptance.club_id = (select private.current_club_id())
  order by acceptance.accepted_at desc, acceptance.id desc
  limit 1;
  return jsonb_build_object(
    'accepted_version', v_row.contract_version,
    'accepted_at', v_row.accepted_at
  );
end;
$$;

create function public.admin_accept_club_contract(p_version text)
returns jsonb
language plpgsql security definer
set search_path to ''
as $$
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  if p_version is null or p_version !~ '^\d{4}-\d{2}-\d{2}$' then
    raise exception 'Version invalide.' using errcode = '22023';
  end if;
  insert into public.club_contract_acceptances (club_id, profile_id, contract_version)
  values ((select private.current_club_id()), (select private.uid()), p_version);
  return public.admin_get_club_contract();
end;
$$;

-- 2. Export des données du club (administrateur). Liste fermée de tables :
-- pas de jetons, d'abonnements push ni de secrets.
create function public.admin_export_club_data()
returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_club uuid := (select private.current_club_id());
  v_result jsonb := jsonb_build_object(
    'exported_at', now(),
    'club_id', v_club
  );
  v_table text;
  v_rows jsonb;
  v_tables text[] := array[
    'club_settings', 'club_venues', 'club_events', 'seasons', 'season_players',
    'season_awards', 'players', 'guest_players', 'player_aliases', 'opponents',
    'matches', 'match_attendance', 'match_player_stats', 'match_live_events',
    'match_compositions', 'match_predictions', 'match_odds', 'match_man_of_match',
    'match_sport_participants', 'player_unavailabilities', 'profile_private_details',
    'badges', 'profile_badges', 'club_invoices', 'club_payments',
    'club_subscriptions', 'club_contract_acceptances',
    'historical_match_scores', 'historical_match_details', 'historical_match_players',
    'historical_player_statistics', 'historical_team_statistics'
  ];
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;

  -- Membres : sans adresse technique ni indicateurs internes.
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', p.id, 'first_name', p.first_name, 'last_name', p.last_name,
    'surnom', p.surnom, 'email', p.email, 'username', p.username,
    'role', p.role, 'status', p.status, 'is_goalkeeper', p.is_goalkeeper,
    'created_at', p.created_at
  ) order by p.created_at), '[]'::jsonb)
  into v_rows
  from public.profiles p
  where p.club_id = v_club;
  v_result := v_result || jsonb_build_object('profiles', v_rows);

  for v_table in select unnest(v_tables) loop
    if exists (
      select 1 from information_schema.columns c
      where c.table_schema = 'public' and c.table_name = v_table
        and c.column_name = 'club_id'
    ) then
      execute format(
        'select coalesce(jsonb_agg(to_jsonb(t)), ''[]''::jsonb) from public.%I t where t.club_id = $1',
        v_table
      ) into v_rows using v_club;
      v_result := v_result || jsonb_build_object(v_table, v_rows);
    end if;
  end loop;
  return v_result;
end;
$$;

revoke all on function public.admin_get_club_contract() from public, anon;
revoke all on function public.admin_accept_club_contract(text) from public, anon;
revoke all on function public.admin_export_club_data() from public, anon;
grant execute on function public.admin_get_club_contract() to authenticated;
grant execute on function public.admin_accept_club_contract(text) to authenticated;
grant execute on function public.admin_export_club_data() to authenticated;
