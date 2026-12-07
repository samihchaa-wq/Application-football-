-- Audit RGPD RG5 + RG10.
--
-- RG5. Un admin seul dans son club pouvait supprimer son compte : le club
--      restait, sans membre. Désormais l'effacement du compte efface aussi le
--      club (fonction manage-user, action delete-self, qui bloque d'abord si un
--      abonnement payé est en cours). Côté Stripe : l'appli ne crée ni client ni
--      abonnement récurrent (paiements Checkout uniques), donc rien à résilier ;
--      si un identifiant Stripe a été saisi à la main sur le club, une alerte
--      « à supprimer dans Stripe » est créée pour l'éditeur avant l'effacement.
-- RG10. Un club qui demande sa suppression n'avait aucun outil : la logique
--      d'effacement est extraite de la purge « impayé 3 ans » et réutilisée.

create function private.erase_clubs(p_clubs uuid[]) returns integer
language plpgsql security definer
set search_path to ''
as $$
declare
  v_users uuid[];
  v_table record;
  v_club record;
begin
  if coalesce(cardinality(p_clubs), 0) = 0 then
    return 0;
  end if;

  -- Stripe : rien n'est supprimé automatiquement chez Stripe. Si le club a un
  -- identifiant Stripe saisi à la main, l'éditeur est prévenu (alerte « autre »).
  for v_club in
    select club.id, club.name, sub.stripe_customer_id, sub.stripe_subscription_id
    from public.clubs club
    join public.club_subscriptions sub on sub.club_id = club.id
    where club.id = any(p_clubs)
      and (sub.stripe_customer_id is not null or sub.stripe_subscription_id is not null)
  loop
    insert into private.payment_alerts (kind, stripe_object_id, club_name, message)
    values (
      'other',
      'erase-stripe:' || v_club.id::text,
      v_club.name,
      left('Club effacé : supprimer ou résilier dans Stripe '
        || coalesce('le client ' || v_club.stripe_customer_id, '')
        || case when v_club.stripe_customer_id is not null and v_club.stripe_subscription_id is not null then ' et ' else '' end
        || coalesce('l''abonnement ' || v_club.stripe_subscription_id, '') || '.', 500)
    )
    on conflict (stripe_object_id) do nothing;
  end loop;

  select coalesce(array_agg(distinct profile.id), '{}') into v_users
  from public.profiles profile
  where profile.club_id = any(p_clubs)
    and profile.id not in (select operator.user_id from private.platform_operators operator);

  set local session_replication_role = replica;
  update public.club_invoices set club_id = null, payment_id = null
  where club_id = any(p_clubs);
  update private.club_refunds set club_id = null, payment_id = null
  where club_id = any(p_clubs);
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
    using p_clubs;
  end loop;
  delete from private.club_referrals where referrer_club_id = any(p_clubs) or referred_club_id = any(p_clubs);
  delete from public.clubs where id = any(p_clubs);
  set local session_replication_role = origin;

  -- Fichiers (photos, badges, logos) : les lignes de stockage des comptes
  -- effacés partent avec eux, sinon elles resteraient orphelines.
  begin
    perform set_config('storage.allow_delete_query', 'true', true);
    delete from storage.objects
    where bucket_id in ('profile-photos', 'badge-images')
      and owner_id in (select unnest(v_users)::text);
  exception when others then
    raise warning 'erase_clubs : nettoyage des fichiers impossible : %', sqlerrm;
  end;

  delete from auth.users where id = any(v_users);

  return cardinality(p_clubs);
end;
$$;

revoke all on function private.erase_clubs(uuid[]) from public, anon, authenticated;

create or replace function private.purge_expired_clubs(p_now timestamptz default now()) returns integer
language plpgsql security definer
set search_path to ''
as $$
declare
  v_clubs uuid[];
begin
  select coalesce(array_agg(club.id), '{}') into v_clubs
  from public.clubs club
  join public.club_subscriptions sub on sub.club_id = club.id
  where club.status = 'suspended'
    and sub.auto_suspended_at is not null
    and sub.auto_suspended_at + private.unpaid_data_retention() <= p_now;

  return private.erase_clubs(v_clubs);
end;
$$;

-- Effacement d'un club vide (dernier membre parti), appelé par manage-user.
create function public.erase_empty_club(p_club_id uuid) returns boolean
language plpgsql security definer
set search_path to ''
as $$
begin
  if exists (
    select 1 from public.profiles profile
    where profile.club_id = p_club_id
      and profile.id not in (select operator.user_id from private.platform_operators operator)
  ) then
    raise exception 'Le club a encore des membres.' using errcode = '23514';
  end if;
  return private.erase_clubs(array[p_club_id]) = 1;
end;
$$;

revoke all on function public.erase_empty_club(uuid) from public, anon, authenticated;
grant execute on function public.erase_empty_club(uuid) to service_role;

-- Effacement à la demande d'un club (accord : « supprimer, sauvegardes
-- comprises »). Réservé à l'éditeur, depuis la console SQL (aucun droit pour
-- l'appli). Procédure : docs/RGPD_EFFACEMENT_CLUB.md.
create function private.erase_club_on_request(p_club_id uuid) returns boolean
language sql security definer
set search_path to ''
as $$ select private.erase_clubs(array[p_club_id]) = 1 $$;

revoke all on function private.erase_club_on_request(uuid) from public, anon, authenticated;
