-- Retrait du parrainage.
--
-- Décision de l'éditeur (13/12/2026) : un seul prix, 79 € par club et par an,
-- essai gratuit et paiement sans renouvellement automatique inchangés. Plus de
-- code parrain, plus de réduction « filleul » ni « parrain », plus d'année
-- offerte.
--
-- Rien n'est perdu côté paiements : les tables club_payments,
-- club_invoices, club_refunds, club_subscriptions et card_checkouts ne sont
-- pas touchées (les colonnes discount_percent et welcome_percent de
-- card_checkouts sont gardées, remplies à 0). Le montant à payer est
-- désormais le tarif du club (base_price_cents). En production au moment de
-- cette migration : 0 parrainage, 0 paiement, 0 paiement par carte en cours.
--
-- Les corps de fonctions repris ci-dessous sont ceux de la production
-- (vérifiés par empreinte), moins les lignes de parrainage.

-- ---------------------------------------------------------------------------
-- 1. Montant dû = tarif du club (reprise de 20261127010000, sans réduction)
-- ---------------------------------------------------------------------------

create or replace function private.club_amount_due_cents(p_club_id uuid) returns integer
language sql stable
set search_path to ''
as $$
  select sub.base_price_cents
  from public.club_subscriptions sub
  where sub.club_id = p_club_id
$$;

-- ---------------------------------------------------------------------------
-- 2. Enregistrement d'un paiement (plus de réduction ni de filleul)
-- ---------------------------------------------------------------------------

drop function public.admin_claim_free_year();
drop function private.apply_club_payment(uuid, integer, text, date, text, uuid, integer, integer, text);

create function private.apply_club_payment(
  p_club_id uuid,
  p_amount_cents integer,
  p_method text,
  p_received_on date,
  p_note text,
  p_recorded_by uuid,
  p_stripe_session text default null
) returns jsonb
language plpgsql security definer
set search_path to ''
as $$
declare
  v_sub public.club_subscriptions;
  v_start timestamptz;
  v_end timestamptz;
  v_reopened boolean := false;
begin
  select * into v_sub
  from public.club_subscriptions sub
  where sub.club_id = p_club_id
  for update;
  if not found then
    raise exception 'Club inconnu.' using errcode = 'PT404';
  end if;

  v_start := greatest(
    now(),
    case when v_sub.status = 'trialing' then v_sub.trial_ends_at end,
    case when v_sub.status = 'active' then v_sub.current_period_end end
  );
  v_end := v_start + interval '1 year';

  update public.club_subscriptions
  set status = 'active',
      current_period_end = v_end,
      auto_suspended_at = null,
      updated_at = now()
  where club_id = p_club_id;

  -- Seule une suspension pour impayé est levée par un paiement.
  if v_sub.auto_suspended_at is not null then
    update public.clubs
    set status = 'active'
    where id = p_club_id and status = 'suspended';
    v_reopened := found;
  end if;

  insert into public.club_payments (
    club_id, amount_cents, method, received_on, period_end, note, recorded_by,
    stripe_checkout_session_id
  ) values (
    p_club_id, p_amount_cents, p_method, p_received_on, v_end,
    nullif(btrim(coalesce(p_note, '')), ''), p_recorded_by, p_stripe_session
  );

  return jsonb_build_object(
    'period_end', v_end,
    'reopened', v_reopened
  );
end;
$$;

alter function private.apply_club_payment(uuid, integer, text, date, text, uuid, text)
  owner to postgres;
revoke all on function private.apply_club_payment(uuid, integer, text, date, text, uuid, text)
  from public, anon, authenticated;

-- Confirmation de Stripe : le montant payé est celui figé au clic.
create or replace function public.stripe_record_card_payment(
  p_checkout_id uuid,
  p_session_id text,
  p_amount_cents integer,
  p_currency text
) returns jsonb
language plpgsql security definer
set search_path to ''
as $$
declare
  v_checkout private.card_checkouts;
  v_result jsonb;
begin
  if coalesce(private.jwt() ->> 'role', '') <> 'service_role' then
    raise exception 'Réservé au serveur.' using errcode = '42501';
  end if;
  if p_session_id is null or btrim(p_session_id) = '' then
    raise exception 'Session Stripe manquante.' using errcode = '22023';
  end if;

  select * into v_checkout
  from private.card_checkouts checkout
  where checkout.id = p_checkout_id
  for update;
  if not found then
    raise exception 'Paiement inconnu.' using errcode = 'PT404';
  end if;

  -- Stripe renvoie parfois deux fois le même événement : rien de plus.
  if v_checkout.status = 'paid' then
    return jsonb_build_object('already_recorded', true);
  end if;
  if lower(coalesce(p_currency, '')) <> 'eur'
     or p_amount_cents is distinct from v_checkout.amount_cents then
    raise exception 'Montant ou devise différents du paiement demandé.'
      using errcode = '22023';
  end if;

  v_result := private.apply_club_payment(
    v_checkout.club_id, v_checkout.amount_cents, 'carte', current_date,
    'Paiement par carte (Stripe)', v_checkout.created_by, p_session_id
  );

  update private.card_checkouts
  set status = 'paid', stripe_session_id = p_session_id, paid_at = now()
  where id = v_checkout.id;

  return v_result || jsonb_build_object('already_recorded', false);
end;
$$;

-- Paiement par carte : montant = tarif du club, figé au clic.
create or replace function public.admin_prepare_card_payment()
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_club_id uuid := private.billing_admin_club_id();
  v_club public.clubs;
  v_sub public.club_subscriptions;
  v_amount integer;
  v_id uuid;
  v_created_at timestamptz;
begin
  if v_club_id is null then
    raise exception 'Réservé aux administrateurs du club.' using errcode = '42501';
  end if;
  select * into v_club from public.clubs where id = v_club_id;
  select * into v_sub from public.club_subscriptions where club_id = v_club_id;
  if v_sub.status = 'canceled' then
    raise exception 'Abonnement arrêté : contacte l''éditeur.' using errcode = '22023';
  end if;

  v_amount := private.club_amount_due_cents(v_club_id);
  if v_amount is null or v_amount <= 0 then
    if v_sub.status = 'active' and v_sub.current_period_end > now() then
      raise exception 'Ton abonnement est déjà réglé jusqu''au %.',
        pg_catalog.to_char(v_sub.current_period_end at time zone 'Europe/Paris', 'DD/MM/YYYY')
        using errcode = '22023';
    else
      raise exception 'Rien à payer pour ton club : contacte l''éditeur.' using errcode = '22023';
    end if;
  end if;
  if v_amount < 50 then
    raise exception 'Montant trop faible pour un paiement par carte.' using errcode = '22023';
  end if;

  -- PAY-01 : sans coordonnées de l'éditeur, aucune facture ne peut être
  -- émise ; le client ne paie pas une facture qu'il ne recevrait pas.
  if not private.invoice_settings_ready() then
    raise exception 'Le paiement par carte n''est pas encore ouvert : l''éditeur finalise ses informations de facturation. Réessaie bientôt ou contacte l''éditeur.'
      using errcode = '22023';
  end if;

  -- Un seul appel à la fois par club.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('card_checkout:' || v_club_id::text, 0)
  );

  select checkout.id, checkout.created_at
  into v_id, v_created_at
  from private.card_checkouts checkout
  where checkout.club_id = v_club_id
    and checkout.status = 'pending'
    and checkout.amount_cents = v_amount
    and checkout.created_at > now() - interval '30 minutes'
  order by checkout.created_at desc
  limit 1;

  if v_id is null then
    insert into private.card_checkouts (
      club_id, amount_cents, discount_percent, welcome_percent, created_by
    ) values (
      v_club_id, v_amount, 0, 0, private.uid()
    )
    returning id, created_at into v_id, v_created_at;
  end if;

  return jsonb_build_object(
    'checkout_id', v_id,
    'club_id', v_club_id,
    'club_name', v_club.name,
    'amount_cents', v_amount,
    'created_at_epoch', floor(extract(epoch from v_created_at))::bigint
  );
end;
$function$;

-- Résumé d'abonnement du club : sans réduction ni montant à payer distinct.
CREATE OR REPLACE FUNCTION private.club_subscription_summary()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_sub public.club_subscriptions;
  v_players integer := private.club_billable_players();
  v_state text;
begin
  select * into v_sub
  from public.club_subscriptions sub
  where sub.club_id = private.current_club_id();

  if not found then
    return null;
  end if;

  v_state := case
    when v_sub.status = 'trialing' and v_sub.trial_ends_at > now() + interval '7 days' then 'trial'
    when v_sub.status = 'trialing' and v_sub.trial_ends_at > now() then 'trial_ending'
    when v_sub.status = 'trialing' then 'to_pay'
    else v_sub.status
  end;

  return jsonb_build_object(
    'state', v_state,
    'status', v_sub.status,
    'trial_ends_at', v_sub.trial_ends_at,
    'trial_days_left', greatest(0, ceil(extract(epoch from v_sub.trial_ends_at - now()) / 86400))::integer,
    'current_period_end', v_sub.current_period_end,
    'billable_players', v_players,
    'base_price_cents', v_sub.base_price_cents,
    'yearly_amount_cents', v_sub.base_price_cents,
    'suspension_on', private.club_suspension_due_at(
      v_sub.status, v_sub.trial_ends_at, v_sub.current_period_end)
  );
end;
$function$;

-- Fiche de facturation d'un club (console éditeur) : sans réduction.
create or replace function public.platform_club_billing(p_club_id uuid) returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_sub public.club_subscriptions;
  v_settings public.club_settings;
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;

  select * into v_sub
  from public.club_subscriptions sub
  where sub.club_id = p_club_id;
  if not found then
    raise exception 'Club inconnu.' using errcode = 'PT404';
  end if;
  select * into v_settings from public.club_settings where club_id = p_club_id;

  return jsonb_build_object(
    'subscription_status', v_sub.status,
    'trial_ends_at', v_sub.trial_ends_at,
    'current_period_end', v_sub.current_period_end,
    'notes', v_sub.notes,
    'base_price_cents', v_sub.base_price_cents,
    'amount_due_cents', private.club_amount_due_cents(p_club_id),
    'suspension_on', private.club_suspension_due_at(
      v_sub.status, v_sub.trial_ends_at, v_sub.current_period_end),
    'auto_suspended_at', v_sub.auto_suspended_at,
    'billing_name', v_sub.billing_name,
    'billing_address', v_sub.billing_address,
    'contact', jsonb_build_object(
      'name', v_settings.contact_name,
      'email', v_settings.contact_email,
      'phone', v_settings.contact_phone,
      'postal_address', v_settings.postal_address,
      'website', v_settings.website,
      'registration_number', v_settings.registration_number
    ),
    'admins', coalesce((
      select jsonb_agg(jsonb_build_object(
        'name', btrim(profile.first_name || ' ' || profile.last_name),
        'email', profile.contact_email
      ) order by profile.first_name, profile.last_name)
      from public.profiles profile
      where profile.club_id = p_club_id
        and profile.role = 'admin'
        and profile.status = 'active'
    ), '[]'::jsonb),
    'payments', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', payment.id,
        'amount_cents', payment.amount_cents,
        'method', payment.method,
        'received_on', payment.received_on,
        'period_end', payment.period_end,
        'note', payment.note,
        'reference', payment.reference,
        'stripe_fee_cents', payment.stripe_fee_cents,
        'stripe_receipt_url', payment.stripe_receipt_url,
        'refunded_cents', payment.refunded_cents,
        'refundable_by_card', payment.method = 'carte'
          and payment.stripe_payment_intent_id is not null,
        'invoice_number', invoice.number,
        'invoice_status', invoice.status
      ) order by payment.received_on desc, payment.created_at desc)
      from (
        select * from public.club_payments
        where club_id = p_club_id
        order by received_on desc, created_at desc
        limit 50
      ) payment
      left join public.club_invoices invoice on invoice.payment_id = payment.id
    ), '[]'::jsonb),
    'refunds', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', refund.id,
        'payment_id', refund.payment_id,
        'amount_cents', refund.amount_cents,
        'method', refund.method,
        'reason', refund.reason,
        'refunded_on', refund.refunded_on,
        'credit_note_number', refund.credit_note_number
      ) order by refund.created_at desc)
      from private.club_refunds refund
      where refund.club_id = p_club_id
    ), '[]'::jsonb),
    'grants', coalesce((
      select jsonb_agg(jsonb_build_object(
        'kind', grant_row.kind,
        'months', grant_row.months,
        'days', grant_row.days,
        'period_start', grant_row.period_start,
        'period_end', grant_row.period_end,
        'reason', grant_row.reason,
        'created_at', grant_row.created_at
      ) order by grant_row.created_at desc)
      from private.club_grants grant_row
      where grant_row.club_id = p_club_id
    ), '[]'::jsonb)
  );
end;
$$;

-- Vue d'ensemble de la console éditeur : sans colonnes de parrainage.
create or replace function public.platform_control_overview() returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_today date := (now() at time zone 'Europe/Paris')::date;
  v_clubs jsonb;
  v_totals jsonb;
  v_daily jsonb;
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;

  with members as (
    select profile.club_id, count(*) as members
    from public.profiles profile
    where profile.status = 'active'
    group by profile.club_id
  ),
  players as (
    select season_player.club_id, count(distinct season_player.player_id) as players
    from public.season_players season_player
    join public.seasons season on season.id = season_player.season_id
    where season.status = 'open' and season_player.is_active
    group by season_player.club_id
  ),
  visits as (
    select visit.club_id,
           count(*) filter (where visit.day > v_today - 30) as visits_30d,
           count(distinct visit.profile_id) filter (where visit.day > v_today - 7) as people_7d,
           count(*) filter (where visit.day = v_today) as visits_today,
           max(visit.day) as last_visit_on
    from private.profile_daily_visits visit
    group by visit.club_id
  ),
  matches as (
    select match.club_id, count(*) as matches
    from public.matches match
    group by match.club_id
  ),
  payments as (
    select payment.club_id,
           sum(payment.amount_cents) as paid_cents,
           max(payment.received_on) as last_payment_on
    from public.club_payments payment
    group by payment.club_id
  ),
  rows as (
    select
      club.id, club.name, club.status, club.created_at,
      sub.status as subscription_status, sub.trial_ends_at, sub.current_period_end,
      sub.auto_suspended_at,
      case sub.status
        when 'trialing' then sub.trial_ends_at
        when 'active' then sub.current_period_end
      end as next_due_at,
      coalesce(members.members, 0) as members,
      coalesce(players.players, 0) as players,
      coalesce(visits.visits_30d, 0) as visits_30d,
      round(
        coalesce(visits.visits_30d, 0)::numeric
          / least(30, greatest(1, v_today - (club.created_at at time zone 'Europe/Paris')::date + 1)),
        1
      ) as visits_per_day,
      coalesce(visits.people_7d, 0) as people_7d,
      coalesce(visits.visits_today, 0) as visits_today,
      visits.last_visit_on,
      coalesce(matches.matches, 0) as matches,
      coalesce(payments.paid_cents, 0) as paid_cents,
      payments.last_payment_on,
      sub.base_price_cents,
      private.club_amount_due_cents(club.id) as amount_due_cents,
      case when club.status = 'suspended' and sub.auto_suspended_at is not null
        then sub.auto_suspended_at + private.unpaid_data_retention()
      end as deletion_at
    from public.clubs club
    left join public.club_subscriptions sub on sub.club_id = club.id
    left join members on members.club_id = club.id
    left join players on players.club_id = club.id
    left join visits on visits.club_id = club.id
    left join matches on matches.club_id = club.id
    left join payments on payments.club_id = club.id
  )
  select
    coalesce(jsonb_agg(jsonb_build_object(
      'id', r.id,
      'name', r.name,
      'status', r.status,
      'created_at', r.created_at,
      'subscription_status', r.subscription_status,
      'trial_ends_at', r.trial_ends_at,
      'current_period_end', r.current_period_end,
      'next_due_at', r.next_due_at,
      'members', r.members,
      'players', r.players,
      'visits_30d', r.visits_30d,
      'visits_per_day', r.visits_per_day,
      'people_7d', r.people_7d,
      'visits_today', r.visits_today,
      'last_visit_on', r.last_visit_on,
      'matches', r.matches,
      'paid_cents', r.paid_cents,
      'last_payment_on', r.last_payment_on,
      'base_price_cents', r.base_price_cents,
      'amount_due_cents', r.amount_due_cents,
      'deletion_at', r.deletion_at
    ) order by r.created_at desc), '[]'::jsonb),
    jsonb_build_object(
      'clubs', count(*),
      'trialing', count(*) filter (where r.status = 'active' and r.subscription_status = 'trialing'),
      'paying', count(*) filter (where r.status = 'active' and r.subscription_status = 'active'),
      'suspended', count(*) filter (where r.status = 'suspended'),
      'new_30d', count(*) filter (where r.created_at > now() - interval '30 days'),
      'trials_ending_7d', count(*) filter (
        where r.status = 'active' and r.subscription_status = 'trialing'
          and r.trial_ends_at between now() and now() + interval '7 days'),
      'due_30d', count(*) filter (
        where r.status = 'active' and r.next_due_at < now() + interval '30 days'),
      'due_30d_cents', coalesce(sum(r.amount_due_cents) filter (
        where r.status = 'active' and r.next_due_at < now() + interval '30 days'), 0),
      'expected_12m_cents', coalesce(sum(r.amount_due_cents) filter (
        where r.status = 'active' and r.next_due_at < now() + interval '1 year'), 0),
      'members', coalesce(sum(r.members), 0),
      'players', coalesce(sum(r.players), 0),
      'visits_today', coalesce(sum(r.visits_today), 0),
      'people_7d', coalesce(sum(r.people_7d), 0),
      'collected_total_cents', (select coalesce(sum(amount_cents), 0) from public.club_payments),
      'collected_year_cents', (
        select coalesce(sum(amount_cents), 0) from public.club_payments
        where extract(year from received_on) = extract(year from v_today)),
      'to_delete_90d', count(*) filter (where r.deletion_at < now() + interval '90 days')
    )
  into v_clubs, v_totals
  from rows r;

  select jsonb_agg(jsonb_build_object('day', series.day::date, 'visits', coalesce(daily.visits, 0))
                   order by series.day)
  into v_daily
  from generate_series(v_today - 29, v_today, interval '1 day') as series(day)
  left join (
    select visit.day, count(*) as visits
    from private.profile_daily_visits visit
    where visit.day > v_today - 30
    group by visit.day
  ) daily on daily.day = series.day::date;

  return jsonb_build_object(
    'generated_at', now(),
    'clubs', v_clubs,
    'totals', v_totals,
    'daily_visits', v_daily
  );
end;
$$;

-- Effacement d'un club : plus de registre de parrainage à nettoyer.
create or replace function private.erase_clubs(p_clubs uuid[]) returns integer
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
    and sub.auto_suspended_at + private.unpaid_data_retention() <= p_now
    and exists (
      select 1 from private.club_purge_warnings warning
      where warning.club_id = club.id
        and warning.delivered_at is not null
        and warning.delivered_at <= p_now - interval '7 days'
    );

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
  delete from public.clubs where id = any(v_clubs);
  set local session_replication_role = origin;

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

-- Copie publique de l'offre : prix et essai seulement.
create or replace function private.sync_public_offer_terms() returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  insert into public.public_offer_terms as t (
    singleton, base_price_cents, trial_days
  ) values (
    true, new.base_price_cents, new.trial_days
  )
  on conflict (singleton) do update set
    base_price_cents = excluded.base_price_cents,
    trial_days = excluded.trial_days;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 3. Réglages de l'offre : prix et essai seulement
-- ---------------------------------------------------------------------------

drop function public.platform_save_billing_settings(integer, integer, integer, integer);

create or replace function public.platform_billing_settings() returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_settings private.billing_settings;
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;
  select * into v_settings from private.billing_settings;
  return jsonb_build_object(
    'base_price_cents', v_settings.base_price_cents,
    'trial_days', v_settings.trial_days,
    'updated_at', v_settings.updated_at
  );
end;
$$;

create function public.platform_save_billing_settings(
  p_base_price_cents integer,
  p_trial_days integer
) returns jsonb
language plpgsql security definer
set search_path to ''
as $$
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;
  if p_base_price_cents is null or p_base_price_cents not between 0 and 1000000
     or p_trial_days is null or p_trial_days not between 0 and 365 then
    raise exception 'Réglages invalides.' using errcode = '22023';
  end if;
  update private.billing_settings
  set base_price_cents = p_base_price_cents,
      trial_days = p_trial_days,
      updated_at = now();
  return public.platform_billing_settings();
end;
$$;

alter function public.platform_save_billing_settings(integer, integer) owner to postgres;
revoke all on function public.platform_save_billing_settings(integer, integer) from public, anon;
grant execute on function public.platform_save_billing_settings(integer, integer) to authenticated;

alter table private.billing_settings
  drop column referral_rate_percent,
  drop column referral_cap_percent;
alter table public.public_offer_terms
  drop column referral_rate_percent,
  drop column referral_cap_percent;
comment on table private.billing_settings is
  'Offre commerciale (ligne unique) : tarif des nouveaux clubs, durée de l''essai.';
comment on table public.public_offer_terms is
  'Copie publique (lecture seule) du prix et de l''essai, pour les conditions d''abonnement.';

-- ---------------------------------------------------------------------------
-- 4. Suppression du parrainage lui-même
-- ---------------------------------------------------------------------------

drop trigger clubs_set_referral_code on public.clubs;
drop function public.admin_get_club_referrals();
drop function private.club_referral_overview(uuid);
drop function public.attach_club_referral(uuid, text);
drop function public.club_for_referral_code(text);
drop function private.club_referral_discount_percent(uuid);
drop function private.club_referral_welcome_percent(uuid);
drop function private.referral_rate_percent();
drop function private.referral_cap_percent();
drop function private.set_club_referral_code();
drop function private.generate_referral_code();
drop function private.normalize_referral_code(text);
drop table private.club_referrals;
alter table public.clubs drop column referral_code;
