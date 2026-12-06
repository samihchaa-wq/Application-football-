-- Audit L10 : l'effacement d'un club impayé supprime aussi ses fichiers.
-- Les factures et avoirs restent conservés 10 ans (lien vers le club vidé).

create or replace function private.purge_expired_clubs(p_now timestamptz default now()) returns integer
language plpgsql security definer
set search_path to ''
as $$
declare
  v_clubs uuid[];
  v_users uuid[];
  v_table record;
begin
  select coalesce(array_agg(club.id), '{}') into v_clubs
  from public.clubs club
  join public.club_subscriptions sub on sub.club_id = club.id
  where club.status = 'suspended'
    and sub.auto_suspended_at is not null
    and sub.auto_suspended_at + private.unpaid_data_retention() <= p_now;

  if cardinality(v_clubs) = 0 then
    return 0;
  end if;

  select coalesce(array_agg(distinct profile.id), '{}') into v_users
  from public.profiles profile
  where profile.club_id = any(v_clubs)
    and profile.id not in (select operator.user_id from private.platform_operators operator);

  set local session_replication_role = replica;
  update public.club_invoices set club_id = null, payment_id = null
  where club_id = any(v_clubs);
  update private.club_refunds set club_id = null, payment_id = null
  where club_id = any(v_clubs);
  for v_table in
    select namespace.nspname as schema_name, class.relname as table_name
    from pg_attribute attribute
    join pg_class class on class.oid = attribute.attrelid
    join pg_namespace namespace on namespace.oid = class.relnamespace
    where attribute.attname = 'club_id'
      and not attribute.attisdropped
      and class.relkind in ('r', 'p')
      and namespace.nspname in ('public', 'private')
      and (namespace.nspname || '.' || class.relname)
          not in ('public.club_invoices', 'private.club_refunds')
  loop
    execute format('delete from %I.%I where club_id = any($1)', v_table.schema_name, v_table.table_name)
    using v_clubs;
  end loop;
  delete from private.club_referrals where referrer_club_id = any(v_clubs) or referred_club_id = any(v_clubs);
  delete from public.clubs where id = any(v_clubs);
  set local session_replication_role = origin;

  -- Fichiers (photos, badges, logos) : les lignes de stockage des comptes
  -- effacés partent avec eux, sinon elles resteraient orphelines.
  begin
    perform set_config('storage.allow_delete_query', 'true', true);
    delete from storage.objects
    where bucket_id in ('profile-photos', 'badge-images')
      and owner_id in (select unnest(v_users)::text);
  exception when others then
    raise warning 'purge_expired_clubs : nettoyage des fichiers impossible : %', sqlerrm;
  end;

  delete from auth.users where id = any(v_users);

  return cardinality(v_clubs);
end;
$$;
