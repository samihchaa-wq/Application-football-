-- Abonnement : quatre cas d'argent mal traités.
--
-- 1. Un club déjà réglé pouvait payer une deuxième fois : il suffisait qu'un
--    autre administrateur ait gardé l'écran Abonnement ouvert. Le serveur
--    refuse maintenant tant que l'échéance est à plus de 30 jours.
-- 2. Une année remboursée en entier restait acquise au club quand un autre
--    paiement ou une période offerte la suivait. Elle est retirée.
-- 3. Un paiement par carte reçu entre minuit et 2 h était daté de la veille
--    dans la caisse et sur la facture. C'est maintenant la date de Paris.
-- 4. Une contestation de carte transformait une fermeture décidée à la main en
--    simple impayé, qu'un paiement levait.
--
-- Mêmes fonctions qu'avant, seuls ces passages changent.

-- 1.
CREATE OR REPLACE FUNCTION public.admin_prepare_card_payment()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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

  -- Écran resté ouvert, ou autre administrateur qui vient de payer : l'année
  -- est déjà réglée, on ne l'encaisse pas deux fois. Le renouvellement s'ouvre
  -- 30 jours avant l'échéance, comme le bouton de l'appli. Un club suspendu
  -- (paiement contesté) peut toujours payer pour rouvrir.
  if v_club.status = 'active'
     and v_sub.status = 'active'
     and v_sub.current_period_end >= now() + interval '30 days' then
    raise exception 'Ton abonnement est déjà réglé jusqu''au %.',
      pg_catalog.to_char(v_sub.current_period_end at time zone 'Europe/Paris', 'DD/MM/YYYY')
      using errcode = '22023';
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

-- 2.
CREATE OR REPLACE FUNCTION private.apply_refund(p_payment_id uuid, p_amount_cents integer, p_method text, p_reason text, p_stripe_refund_id text, p_recorded_by uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_payment public.club_payments;
  v_existing private.club_refunds;
  v_id uuid;
  v_note text;
  v_stopped boolean := false;
  v_back timestamptz;
begin
  select * into v_payment from public.club_payments where id = p_payment_id for update;
  if not found then
    raise exception 'Paiement inconnu.' using errcode = 'PT404';
  end if;
  -- Après le verrou : la console et le message de Stripe peuvent arriver en
  -- même temps pour le même remboursement.
  if p_stripe_refund_id is not null then
    select * into v_existing from private.club_refunds
    where stripe_refund_id = p_stripe_refund_id;
    if found then
      return jsonb_build_object('refund_id', v_existing.id, 'already_recorded', true,
        'credit_note_number', v_existing.credit_note_number);
    end if;
  end if;

  if p_amount_cents is null or p_amount_cents < 1
     or p_amount_cents > v_payment.amount_cents - v_payment.refunded_cents then
    raise exception 'Montant à rembourser invalide (au plus % centimes).',
      v_payment.amount_cents - v_payment.refunded_cents using errcode = '22023';
  end if;
  if p_method is null or p_method not in ('carte', 'virement', 'cheque', 'especes', 'autre') then
    raise exception 'Moyen de remboursement invalide.' using errcode = '22023';
  end if;
  if p_reason is not null and char_length(p_reason) > 300 then
    raise exception 'Motif trop long (300 caractères au plus).' using errcode = '22023';
  end if;

  insert into private.club_refunds (
    club_id, payment_id, invoice_id, amount_cents, method, reason,
    stripe_refund_id, recorded_by
  ) values (
    v_payment.club_id, v_payment.id,
    (select id from public.club_invoices where payment_id = v_payment.id limit 1),
    p_amount_cents, p_method, nullif(btrim(coalesce(p_reason, '')), ''),
    p_stripe_refund_id, p_recorded_by
  )
  returning id into v_id;

  update public.club_payments
  set refunded_cents = refunded_cents + p_amount_cents
  where id = v_payment.id;

  v_note := private.issue_credit_note(v_id);

  -- Remboursement total : l'année payée est retirée, même si un autre paiement
  -- ou une période offerte la suit (l'échéance recule d'un an). Une année déjà
  -- finie et suivie d'une autre ne change plus rien.
  if v_payment.refunded_cents + p_amount_cents >= v_payment.amount_cents
     and v_payment.amount_cents > 0 then
    update public.club_subscriptions
    set current_period_end = current_period_end - interval '1 year',
        updated_at = now()
    where club_id = v_payment.club_id
      and status = 'active'
      and (v_payment.period_end > now()
           or current_period_end = v_payment.period_end)
    returning current_period_end into v_back;
    v_stopped := found;
    if v_stopped then
      insert into private.payment_alerts (kind, stripe_object_id, club_name, amount_cents, message)
      values ('other', 'refund-stop:' || v_id::text,
              (select name from public.clubs where id = v_payment.club_id),
              v_payment.amount_cents,
              left('Remboursement total : abonnement ramené au '
                   || pg_catalog.to_char(v_back at time zone 'Europe/Paris', 'DD/MM/YYYY')
                   || '. Le club sera suspendu si cette date est passée.', 500))
      on conflict (stripe_object_id) do nothing;
    end if;
  end if;

  return jsonb_build_object('refund_id', v_id, 'already_recorded', false,
    'credit_note_number', v_note, 'subscription_stopped', v_stopped);
end;
$function$;

-- 3.
CREATE OR REPLACE FUNCTION public.stripe_record_card_payment(p_checkout_id uuid, p_session_id text, p_amount_cents integer, p_currency text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
    v_checkout.club_id, v_checkout.amount_cents, 'carte', private.paris_day(now()),
    'Paiement par carte (Stripe)', v_checkout.created_by, p_session_id
  );

  update private.card_checkouts
  set status = 'paid', stripe_session_id = p_session_id, paid_at = now()
  where id = v_checkout.id;

  return v_result || jsonb_build_object('already_recorded', false);
end;
$function$;

-- 4.
CREATE OR REPLACE FUNCTION public.stripe_record_dispute(p_dispute_id text, p_payment_intent_id text, p_amount_cents integer, p_reason text, p_status text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
          private.dispute_alert_message(p_reason, p_status))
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
    -- Contestation ouverte ou perdue : le club est suspendu en attendant. Un
    -- club déjà fermé à la main le reste : ni un paiement ni la fin de la
    -- contestation ne doivent le rouvrir.
    update public.club_subscriptions sub
    set auto_suspended_at = coalesce(sub.auto_suspended_at, now()),
        dispute_suspended_at = coalesce(sub.dispute_suspended_at, now()),
        updated_at = now()
    from public.clubs club
    where sub.club_id = v_club_id
      and club.id = sub.club_id
      and (club.status = 'active' or sub.auto_suspended_at is not null);
    update public.clubs set status = 'suspended'
    where id = v_club_id and status = 'active';
  end if;
end;
$function$;

