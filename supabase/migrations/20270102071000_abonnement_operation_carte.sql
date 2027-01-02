-- Une référence et une seule échéance partagées par la base et Checkout.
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
  v_pending_amount integer;
  v_lifetime constant integer := 32 * 60;
  v_id uuid;
  v_created_at timestamptz;
  v_checked_at timestamptz;
begin
  if v_club_id is null then
    raise exception 'Réservé aux administrateurs du club.' using errcode = '42501';
  end if;
  -- Un seul appel à la fois par club.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('card_checkout:' || v_club_id::text, 0)
  );

  -- Le traitement du paiement verrouille aussi cet abonnement avant
  -- de modifier l'échéance. Relire le club après l'attente éventuelle.
  select * into strict v_sub from public.club_subscriptions
  where club_id = v_club_id for update;
  select * into strict v_club from public.clubs where id = v_club_id;
  if private.billing_admin_club_id() is distinct from v_club_id then
    raise exception 'Accès au club indisponible.' using errcode = '42501';
  end if;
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

  -- now() reste figé au début de la transaction, même si les verrous
  -- ont fait attendre cet appel. Comparer à la seconde envoyée à Stripe.
  v_checked_at := pg_catalog.clock_timestamp();
  select checkout.id, checkout.created_at, checkout.amount_cents
  into v_id, v_created_at, v_pending_amount
  from private.card_checkouts checkout
  where checkout.club_id = v_club_id
    and checkout.status = 'pending'
    and pg_catalog.date_trunc('second', checkout.created_at)
        > v_checked_at - pg_catalog.make_interval(secs => v_lifetime)
  order by checkout.created_at desc, checkout.id desc
  limit 1;

  if v_id is not null and v_pending_amount is distinct from v_amount then
    raise exception 'Le tarif a changé. Attends la fin du paiement en cours avant de réessayer.'
      using errcode = '22023';
  end if;
  if v_id is null then
    insert into private.card_checkouts (
      club_id, amount_cents, discount_percent, welcome_percent, created_by, created_at
    ) values (
      v_club_id, v_amount, 0, 0, private.uid(), v_checked_at
    )
    returning id, created_at into v_id, v_created_at;
  end if;

  return jsonb_build_object(
    'checkout_id', v_id,
    'club_id', v_club_id,
    'club_name', v_club.name,
    'amount_cents', v_amount,
    'created_at_epoch', floor(extract(epoch from v_created_at))::bigint,
    'expires_at_epoch', floor(extract(epoch from v_created_at))::bigint + v_lifetime
  );
end;
$function$;

-- L'administrateur peut rapprocher le retour de la dernière opération
-- réglée par son club. Aucune référence Stripe ne sort de la base.
create or replace function public.admin_get_club_subscription()
returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_last_id uuid;
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs du club.' using errcode = '42501';
  end if;

  select c.id into v_last_id
  from private.card_checkouts c
  join public.club_payments p
    on p.club_id = c.club_id and p.stripe_checkout_session_id = c.stripe_session_id
  where c.club_id = (select private.current_club_id())
    and c.status = 'paid' and p.method = 'carte'
    and p.refunded_cents = 0
  order by c.paid_at desc nulls last, c.id desc
  limit 1;

  return private.club_subscription_summary()
    || jsonb_build_object('last_paid_checkout_id', v_last_id);
end;
$$;
