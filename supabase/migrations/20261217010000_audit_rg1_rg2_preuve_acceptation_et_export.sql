-- Audit RGPD RG1 + RG2.
--
-- RG1. La politique promet de garder la preuve d'acceptation 5 ans après la fin
--      du compte. Les colonnes d'acceptation sont sur public.profiles et partent
--      avec le compte : la promesse n'était pas tenue. On garde donc une table
--      minimale, sans nom, sans club, sans contenu du profil : une empreinte
--      (sha-256) de l'identifiant du compte, la version acceptée, la date, la
--      déclaration d'âge. Elle est alimentée à chaque acceptation, marquée à la
--      suppression du compte (quelle que soit la voie : suppression par le
--      membre, par un admin, comptes inactifs, club effacé) et purgée 5 ans
--      après cette suppression.
-- RG2. L'export « Mes données » ne lisait que les tables avec profile_id : le
--      joueur ne recevait ni ses présences, ni ses stats de match, ni ses
--      participations. On ajoute les tables rattachées à sa fiche joueur.

create table private.terms_acceptance_proof (
  id uuid primary key default gen_random_uuid(),
  user_hash text not null,
  terms_version text not null,
  age_confirmation text,
  accepted_at timestamptz not null,
  account_deleted_at timestamptz
);

comment on table private.terms_acceptance_proof is
  'Preuve minimale d''acceptation des CGU : empreinte de l''identifiant, version, date, âge. Gardée 5 ans après la suppression du compte. Volontairement sans club_id.';

create index terms_acceptance_proof_user_idx on private.terms_acceptance_proof (user_hash);
create index terms_acceptance_proof_deleted_idx on private.terms_acceptance_proof (account_deleted_at)
  where account_deleted_at is not null;

alter table private.terms_acceptance_proof enable row level security;
revoke all on private.terms_acceptance_proof from public, anon, authenticated;

create function private.terms_proof_hash(p_user uuid) returns text
language sql immutable
set search_path to ''
as $$ select encode(sha256(convert_to(p_user::text, 'UTF8')), 'hex') $$;

revoke all on function private.terms_proof_hash(uuid) from public, anon, authenticated;

-- Reprise de l'existant.
insert into private.terms_acceptance_proof (user_hash, terms_version, age_confirmation, accepted_at)
select private.terms_proof_hash(p.id), p.terms_version, p.age_confirmation,
       coalesce(p.terms_accepted_at, p.created_at)
from public.profiles p
where p.terms_version is not null;

create function private.record_terms_proof() returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  if new.terms_version is null then
    return new;
  end if;
  if tg_op = 'UPDATE'
     and new.terms_version is not distinct from old.terms_version
     and new.terms_accepted_at is not distinct from old.terms_accepted_at
     and new.age_confirmation is not distinct from old.age_confirmation then
    return new;
  end if;
  insert into private.terms_acceptance_proof (user_hash, terms_version, age_confirmation, accepted_at)
  values (private.terms_proof_hash(new.id), new.terms_version, new.age_confirmation,
          coalesce(new.terms_accepted_at, now()));
  return new;
end;
$$;

revoke all on function private.record_terms_proof() from public, anon, authenticated;

create trigger record_terms_proof
  after insert or update of terms_version, terms_accepted_at, age_confirmation
  on public.profiles
  for each row execute function private.record_terms_proof();

-- Fin du compte : toutes les suppressions (membre, admin, comptes inactifs,
-- effacement d'un club) finissent par supprimer la ligne auth.users.
create function private.mark_terms_proof_account_deleted() returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  update private.terms_acceptance_proof
  set account_deleted_at = now()
  where user_hash = private.terms_proof_hash(old.id)
    and account_deleted_at is null;
  return old;
end;
$$;

revoke all on function private.mark_terms_proof_account_deleted() from public, anon, authenticated;

create trigger mark_terms_proof_account_deleted
  before delete on auth.users
  for each row execute function private.mark_terms_proof_account_deleted();

create function private.purge_terms_proofs(p_now timestamptz default now()) returns integer
language plpgsql security definer
set search_path to ''
as $$
declare
  v_count integer;
begin
  delete from private.terms_acceptance_proof
  where account_deleted_at is not null
    and account_deleted_at + interval '5 years' <= p_now;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function private.purge_terms_proofs(timestamptz) from public, anon, authenticated;

-- Chaque jour à 4 h 41 UTC.
select cron.schedule(
  'terms-proof-purge',
  '41 4 * * *',
  $cron$select private.purge_terms_proofs(now());$cron$
);

-- RG2 : export complet.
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

  -- Absences déclarées et historique des notifications.
  v_result := v_result || jsonb_build_object(
    'notification_history',
    coalesce((select jsonb_agg(to_jsonb(history))
              from private.notification_history history
              where history.profile_id = v_uid), '[]'::jsonb)
  );

  return v_result;
end;
$$;
