-- Argent : trois trous du paiement par carte.
--
-- 1. Un remboursement TOTAL du dernier paiement arrête l'année payée : la fin
--    d'abonnement revient à ce qu'elle était avant ce paiement (la suspension
--    de nuit fait le reste). Une alerte prévient l'éditeur.
-- 2. Une contestation de carte suspend le club (suspension « automatique » :
--    un paiement ou une contestation gagnée la lève).
-- 3. Un paiement qui échoue (virement SEPA) ou dont le montant ne correspond
--    pas laisse une alerte « À faire » au lieu de rester silencieux.
-- Reprises par CREATE OR REPLACE : propriétaire et droits sont conservés.

-- 1. Remboursement total -----------------------------------------------------

create or replace function private.apply_refund(
  p_payment_id uuid,
  p_amount_cents integer,
  p_method text,
  p_reason text,
  p_stripe_refund_id text,
  p_recorded_by uuid
) returns jsonb
language plpgsql security definer
set search_path to ''
as $$
declare
  v_payment public.club_payments;
  v_existing private.club_refunds;
  v_id uuid;
  v_note text;
  v_stopped boolean := false;
  v_back timestamptz;
begin
  if p_stripe_refund_id is not null then
    select * into v_existing from private.club_refunds
    where stripe_refund_id = p_stripe_refund_id;
    if found then
      return jsonb_build_object('refund_id', v_existing.id, 'already_recorded', true,
        'credit_note_number', v_existing.credit_note_number);
    end if;
  end if;

  select * into v_payment from public.club_payments where id = p_payment_id for update;
  if not found then
    raise exception 'Paiement inconnu.' using errcode = 'P0002';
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

  -- Remboursement total du paiement qui porte la fin d'abonnement actuelle :
  -- l'année payée s'arrête.
  if v_payment.refunded_cents + p_amount_cents >= v_payment.amount_cents
     and v_payment.amount_cents > 0 then
    v_back := v_payment.period_end - interval '1 year';
    update public.club_subscriptions
    set current_period_end = v_back,
        updated_at = now()
    where club_id = v_payment.club_id
      and status = 'active'
      and current_period_end = v_payment.period_end;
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
$$;

-- 2. Contestation de carte ---------------------------------------------------

create or replace function public.stripe_record_dispute(
  p_dispute_id text,
  p_payment_intent_id text,
  p_amount_cents integer,
  p_reason text,
  p_status text
) returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  v_club text;
  v_club_id uuid;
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
    -- Contestation gagnée : on rouvre un club suspendu par cette voie.
    update public.club_subscriptions
    set auto_suspended_at = null, updated_at = now()
    where club_id = v_club_id and auto_suspended_at is not null;
    if found then
      update public.clubs set status = 'active'
      where id = v_club_id and status = 'suspended';
    end if;
  else
    -- Contestation ouverte ou perdue : le club est suspendu en attendant.
    update public.club_subscriptions
    set auto_suspended_at = coalesce(auto_suspended_at, now()), updated_at = now()
    where club_id = v_club_id;
    update public.clubs set status = 'suspended'
    where id = v_club_id and status = 'active';
  end if;
end;
$$;

-- 3. Paiement en échec ou montant différent -----------------------------------

create or replace function public.stripe_record_payment_problem(
  p_object_id text,
  p_checkout_id uuid,
  p_message text
) returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  v_club text;
  v_amount integer;
begin
  if coalesce(private.jwt() ->> 'role', '') <> 'service_role' then
    raise exception 'Réservé au serveur.' using errcode = '42501';
  end if;
  if p_object_id is null or btrim(p_object_id) = '' then
    raise exception 'Identifiant manquant.' using errcode = '22023';
  end if;
  select club.name, checkout.amount_cents into v_club, v_amount
  from private.card_checkouts checkout
  join public.clubs club on club.id = checkout.club_id
  where checkout.id = p_checkout_id;

  insert into private.payment_alerts (kind, stripe_object_id, club_name, amount_cents, message)
  values ('payment_failed', left(p_object_id, 200), v_club, v_amount,
          left(coalesce(nullif(btrim(p_message), ''), 'Paiement par carte en échec.'), 500))
  on conflict (stripe_object_id) do nothing;
end;
$$;

alter function public.stripe_record_payment_problem(text, uuid, text) owner to postgres;
revoke all on function public.stripe_record_payment_problem(text, uuid, text)
  from public, anon, authenticated;
grant execute on function public.stripe_record_payment_problem(text, uuid, text)
  to service_role;
