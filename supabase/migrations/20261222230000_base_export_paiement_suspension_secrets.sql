-- Base de données : 6 corrections de la liste du 21/12 (catégorie 7).
--
-- 1. L'export des données d'un club contenait 32 tables sur 76 ; il prend
--    maintenant toutes les tables du club, sauf celles qui portent des clés
--    techniques (abonnements push, jetons d'agenda, signaux internes).
-- 2. Les confirmations d'e-mail dont le profil n'existe plus sont purgées
--    (une fois ici, puis chaque nuit).
-- 3. Un paiement hors ligne à 0 € est refusé (il prolongeait d'un an).
-- 4. Suspension : un club rouvert à la main n'est plus re-suspendu la nuit
--    suivante ; une contestation gagnée ne rouvre plus un club suspendu pour
--    impayé ; (re)suspendre ou rouvrir un club déjà dans cet état ne change rien.
-- 5. Les secrets du coffre lisibles par les fonctions du rôle club_scope sont
--    réduits à ceux dont elles se servent (la clé de la copie AS Grinta n'en
--    fait plus partie).
-- 6. Un remboursement carte « en attente » chez Stripe depuis plus de 48 h
--    déclenche une alerte à l'éditeur.
begin;

-- 1. Export ------------------------------------------------------------------

create or replace function public.admin_export_club_data()
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare
  v_club uuid := (select private.current_club_id());
  v_result jsonb := jsonb_build_object(
    'exported_at', now(),
    'club_id', v_club
  );
  v_table text;
  v_rows jsonb;
  -- Clés techniques ou jetons : jamais exportés.
  v_excluded text[] := array[
    'profiles', 'push_subscriptions', 'push_delivery_log', 'calendar_subscriptions',
    'calendar_match_tombstones', 'feature_flag_change_signals', 'shared_data_change_signals'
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

  for v_table in
    select c.table_name::text
    from information_schema.columns c
    join information_schema.tables t
      on t.table_schema = c.table_schema and t.table_name = c.table_name
     and t.table_type = 'BASE TABLE'
    where c.table_schema = 'public' and c.column_name = 'club_id'
      and c.table_name <> all (v_excluded)
    order by c.table_name
  loop
    execute format(
      'select coalesce(jsonb_agg(to_jsonb(t)), ''[]''::jsonb) from public.%I t where t.club_id = $1',
      v_table
    ) into v_rows using v_club;
    v_result := v_result || jsonb_build_object(v_table, v_rows);
  end loop;
  return v_result;
end;
$function$;

-- 2. Confirmations d'e-mail orphelines ---------------------------------------

create or replace function private.purge_email_confirmations()
 returns integer
 language plpgsql
 set search_path to ''
as $$
declare
  v_count integer;
begin
  delete from private.email_confirmations confirmation
  where not exists (select 1 from public.profiles profile where profile.id = confirmation.profile_id)
     or coalesce(confirmation.used_at, confirmation.expires_at) < now() - interval '7 days';
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function private.purge_email_confirmations() from public, anon, authenticated;

select private.purge_email_confirmations();

select cron.schedule(
  'purge-email-confirmations',
  '41 4 * * *',
  $cron$select private.purge_email_confirmations();$cron$
);

-- 3. Paiement hors ligne : montant strictement positif -----------------------

create or replace function public.platform_record_offline_payment(
  p_club_id uuid,
  p_amount_cents integer,
  p_method text,
  p_received_on date default current_date,
  p_note text default null
) returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;
  if p_amount_cents is null or p_amount_cents not between 1 and 1000000 then
    raise exception 'Montant invalide.' using errcode = '22023';
  end if;
  -- La carte n'est jamais notée à la main : elle vient de Stripe.
  if p_method is null or p_method not in ('virement', 'cheque', 'especes', 'autre') then
    raise exception 'Moyen de paiement invalide.' using errcode = '22023';
  end if;
  if p_received_on is null or p_received_on > current_date + 1 then
    raise exception 'Date de réception invalide.' using errcode = '22023';
  end if;

  return private.apply_club_payment(
    p_club_id, p_amount_cents, p_method, p_received_on, p_note, private.uid()
  );
end;
$function$;

-- 4. Suspension --------------------------------------------------------------

alter table public.club_subscriptions
  add column access_reopened_at timestamptz,
  add column dispute_suspended_at timestamptz;

comment on column public.club_subscriptions.access_reopened_at is
  'Date à laquelle l''éditeur a rouvert le club à la main : la suspension de nuit ne s''applique plus tant que l''échéance n''a pas changé.';
comment on column public.club_subscriptions.dispute_suspended_at is
  'Date de la suspension causée par une contestation de carte ; seule une contestation gagnée la lève.';

create or replace function public.platform_set_club_access(p_club_id uuid, p_suspended boolean)
 returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_status text;
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;
  select status into v_status from public.clubs where id = p_club_id for update;
  if not found then
    raise exception 'Club inconnu.' using errcode = 'PT404';
  end if;
  -- Déjà dans l'état demandé : rien à changer (ne réécrit pas l'origine d'une
  -- suspension automatique).
  if (p_suspended and v_status = 'suspended') or (not p_suspended and v_status = 'active') then
    return;
  end if;

  update public.clubs
  set status = case when p_suspended then 'suspended' else 'active' end
  where id = p_club_id;
  -- Une décision à la main n'est pas une suspension pour impayé : elle ne
  -- sera levée ni par un paiement ni automatiquement. Rouvrir à la main un
  -- club en retard le met à l'abri de la suspension de nuit jusqu'à la
  -- prochaine échéance.
  update public.club_subscriptions
  set auto_suspended_at = null,
      dispute_suspended_at = null,
      access_reopened_at = case when p_suspended then null else now() end,
      updated_at = now()
  where club_id = p_club_id;
end;
$function$;

create or replace function private.suspend_unpaid_clubs(p_now timestamptz default now())
 returns integer
 language plpgsql
 set search_path to ''
as $$
declare
  v_count integer;
begin
  with overdue as (
    update public.club_subscriptions sub
    set auto_suspended_at = p_now,
        updated_at = p_now
    from public.clubs club
    where club.id = sub.club_id
      and club.status = 'active'
      and not club.is_demo
      and sub.auto_suspended_at is null
      and private.club_suspension_due_at(
            sub.status, sub.trial_ends_at, sub.current_period_end) <= p_now
      -- Rouvert à la main après l'échéance : on ne le re-suspend pas.
      and (sub.access_reopened_at is null
           or sub.access_reopened_at < private.club_suspension_due_at(
                sub.status, sub.trial_ends_at, sub.current_period_end))
    returning sub.club_id
  )
  update public.clubs club
  set status = 'suspended'
  from overdue
  where club.id = overdue.club_id;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

create or replace function public.stripe_record_dispute(
  p_dispute_id text,
  p_payment_intent_id text,
  p_amount_cents integer,
  p_reason text,
  p_status text
) returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_club text;
  v_club_id uuid;
  v_sub public.club_subscriptions;
begin
  if coalesce(private.jwt() ->> 'role', '') <> 'service_role' then
    raise exception 'Réservé au serveur.' using errcode = '42501';
  end if;
  select club.name, club.id into v_club, v_club_id
  from public.club_payments payment
  join public.clubs club on club.id = payment.club_id
  where payment.stripe_payment_intent_id = p_payment_intent_id;

  insert into private.payment_alerts (kind, stripe_object_id, club_name, amount_cents, message)
  values ('dispute', p_dispute_id, v_club, p_amount_cents,
          left('Contestation de carte (' || coalesce(p_reason, 'motif inconnu') || ') : '
               || coalesce(p_status, 'ouverte') || '.', 500))
  on conflict (stripe_object_id) do update
    set message = excluded.message,
        updated_at = now(),
        -- Une contestation qui évolue redevient à traiter.
        resolved_at = null,
        resolved_by = null;

  if v_club_id is null then
    return;
  end if;
  if p_status in ('won', 'warning_closed') then
    -- Contestation gagnée : on lève seulement la suspension qu'elle avait
    -- causée, et seulement si le club n'est pas aussi en retard de paiement.
    select * into v_sub from public.club_subscriptions
    where club_id = v_club_id for update;
    if found and v_sub.dispute_suspended_at is not null then
      if private.club_suspension_due_at(
           v_sub.status, v_sub.trial_ends_at, v_sub.current_period_end) > now() then
        update public.club_subscriptions
        set auto_suspended_at = null, dispute_suspended_at = null, updated_at = now()
        where club_id = v_club_id;
        update public.clubs set status = 'active'
        where id = v_club_id and status = 'suspended';
      else
        update public.club_subscriptions
        set dispute_suspended_at = null, updated_at = now()
        where club_id = v_club_id;
      end if;
    end if;
  else
    -- Contestation ouverte ou perdue : le club est suspendu en attendant.
    update public.club_subscriptions
    set auto_suspended_at = coalesce(auto_suspended_at, now()),
        dispute_suspended_at = coalesce(dispute_suspended_at, now()),
        updated_at = now()
    where club_id = v_club_id;
    update public.clubs set status = 'suspended'
    where id = v_club_id and status = 'active';
  end if;
end;
$function$;

-- 5. Secrets du coffre -------------------------------------------------------

-- Les fonctions du rôle club_scope (envois, rappels) ne lisent que ces
-- secrets ; les autres (clé de la copie AS Grinta…) leur restent fermés.
create or replace function private.vault_secrets()
 returns table(name text, decrypted_secret text)
 language sql
 stable security definer
 set search_path to ''
as $function$
  select secret.name, secret.decrypted_secret
  from vault.decrypted_secrets secret
  where secret.name in ('project_url', 'push_internal_token', 'push_vapid_public', 'push_vapid_private');
$function$;

-- 6. Remboursement carte en attente ------------------------------------------

create table private.pending_refunds (
  stripe_refund_id text primary key,
  payment_id uuid not null,
  amount_cents integer not null check (amount_cents > 0),
  created_at timestamptz not null default now(),
  alerted_at timestamptz
);
alter table private.pending_refunds enable row level security;
revoke all on private.pending_refunds from public, anon, authenticated;
create policy deny_client_access on private.pending_refunds
  as restrictive to anon, authenticated using (false);

create function public.platform_note_pending_refund(
  p_payment_id uuid,
  p_stripe_refund_id text,
  p_amount_cents integer
) returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;
  if p_stripe_refund_id is null or p_amount_cents is null or p_amount_cents < 1 then
    raise exception 'Remboursement invalide.' using errcode = '22023';
  end if;
  insert into private.pending_refunds (stripe_refund_id, payment_id, amount_cents)
  values (p_stripe_refund_id, p_payment_id, p_amount_cents)
  on conflict (stripe_refund_id) do nothing;
end;
$function$;

revoke all on function public.platform_note_pending_refund(uuid, text, integer) from public, anon;
grant execute on function public.platform_note_pending_refund(uuid, text, integer) to authenticated;

create or replace function private.check_pending_refunds(p_now timestamptz default now())
 returns integer
 language plpgsql
 set search_path to ''
as $$
declare
  v_count integer := 0;
  v_row record;
begin
  -- Enregistrés entre-temps (confirmés par Stripe) : plus en attente.
  delete from private.pending_refunds pending
  where exists (
    select 1 from private.club_refunds refund
    where refund.stripe_refund_id = pending.stripe_refund_id
  );

  for v_row in
    select pending.stripe_refund_id, pending.amount_cents, club.name as club_name
    from private.pending_refunds pending
    left join public.club_payments payment on payment.id = pending.payment_id
    left join public.clubs club on club.id = payment.club_id
    where pending.alerted_at is null
      and pending.created_at <= p_now - interval '48 hours'
  loop
    insert into private.payment_alerts (kind, stripe_object_id, club_name, amount_cents, message)
    values ('other', 'refund-pending:' || v_row.stripe_refund_id, v_row.club_name,
            v_row.amount_cents,
            'Remboursement carte toujours non confirmé par Stripe après 48 h. Vérifie-le dans Stripe.')
    on conflict (stripe_object_id) do nothing;
    update private.pending_refunds set alerted_at = p_now
    where stripe_refund_id = v_row.stripe_refund_id;
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

revoke all on function private.check_pending_refunds(timestamptz) from public, anon, authenticated;

select cron.schedule(
  'check-pending-refunds',
  '7 9 * * *',
  $cron$select private.check_pending_refunds(now());$cron$
);

commit;
