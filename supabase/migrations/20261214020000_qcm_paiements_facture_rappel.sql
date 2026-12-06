-- QCM paiements : PAY-01 (carte bloquée tant que le SIRET de l'éditeur manque,
-- factures en attente émises dès qu'il est saisi), PAY-02 (rappel noté
-- seulement après succès, 7 jours de grâce), PAY-03 (montant réellement dû
-- dans l'e-mail de rappel).

-- ---------------------------------------------------------------------------
-- PAY-01
-- ---------------------------------------------------------------------------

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
  v_discount integer;
  v_welcome integer;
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

  v_discount := private.club_referral_discount_percent(v_club_id);
  v_welcome := private.club_referral_welcome_percent(v_club_id);
  v_amount := private.club_amount_due_cents(v_club_id);
  if v_amount is null or v_amount <= 0 then
    if v_discount >= 100 then
      raise exception 'Rien à payer : active ton année offerte.' using errcode = '22023';
    elsif v_sub.status = 'active' and v_sub.current_period_end > now() then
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
    and checkout.discount_percent = v_discount
    and checkout.welcome_percent = v_welcome
    and checkout.created_at > now() - interval '30 minutes'
  order by checkout.created_at desc
  limit 1;

  if v_id is null then
    insert into private.card_checkouts (
      club_id, amount_cents, discount_percent, welcome_percent, created_by
    ) values (
      v_club_id, v_amount, v_discount, v_welcome, private.uid()
    )
    returning id, created_at into v_id, v_created_at;
  end if;

  return jsonb_build_object(
    'checkout_id', v_id,
    'club_id', v_club_id,
    'club_name', v_club.name,
    'amount_cents', v_amount,
    'discount_percent', v_discount,
    'created_at_epoch', floor(extract(epoch from v_created_at))::bigint
  );
end;
$function$;

-- Dès que les coordonnées de l'éditeur sont complètes, les factures en attente
-- (paiements reçus avant) sont émises dans l'ordre des paiements.
create or replace function public.platform_save_invoice_settings(
  p_seller_name text,
  p_seller_address text,
  p_siret text,
  p_contact_email text
) returns jsonb
language plpgsql security definer
set search_path to ''
as $$
declare
  v_siret text := regexp_replace(coalesce(p_siret, ''), '\s', '', 'g');
  v_id uuid;
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;
  if v_siret <> '' and v_siret !~ '^[0-9]{14}$' then
    raise exception 'Le SIRET compte 14 chiffres.' using errcode = '22023';
  end if;
  update private.invoice_settings
  set seller_name = btrim(coalesce(p_seller_name, '')),
      seller_address = btrim(coalesce(p_seller_address, '')),
      siret = v_siret,
      contact_email = btrim(coalesce(p_contact_email, '')),
      updated_at = now();

  if private.invoice_settings_ready() then
    for v_id in
      select id from public.club_invoices
      where status = 'pending'
      order by received_on, created_at
    loop
      perform private.issue_invoice(v_id);
    end loop;
  end if;

  return public.platform_invoice_settings();
end;
$$;

-- ---------------------------------------------------------------------------
-- PAY-02 : 7 jours de grâce, rappel noté après succès
-- ---------------------------------------------------------------------------

create or replace function private.unpaid_grace_period() returns interval
language sql immutable
set search_path to ''
as $$ select interval '7 days' $$;

alter table private.club_subscription_reminders
  add column request_id bigint,
  add column delivered_at timestamptz;

comment on column private.club_subscription_reminders.request_id is
  'Numéro de la requête d''envoi (pg_net) ; sert à vérifier le succès de l''envoi.';
comment on column private.club_subscription_reminders.delivered_at is
  'Date à laquelle la fonction d''e-mails a répondu avec succès ; vide tant que non confirmé.';

-- Lancée chaque matin. Renvoie le nombre de clubs prévenus aujourd'hui.
--  - Un rappel dont l'envoi a échoué (réponse en erreur) est oublié et sera
--    renvoyé, tant que l'échéance reste dans la fenêtre.
--  - La date annoncée est la fin de l'essai ou de l'année payée ; la
--    suspension a lieu 7 jours après (PAY-02).
--  - Le montant est celui réellement dû, parrainage compris (PAY-03).
create or replace function private.send_subscription_due_reminders(p_now timestamptz default now())
returns integer
language plpgsql
set search_path to ''
as $$
declare
  v_token text;
  v_club record;
  v_emails text[];
  v_count integer := 0;
  v_end_at timestamptz;
  v_request bigint;
begin
  select secret.decrypted_secret into v_token
  from private.vault_secrets() secret
  where secret.name = 'push_internal_token';
  -- Envoi non configuré : rien n'est noté, le rappel partira dès qu'il le sera.
  if v_token is null then
    return 0;
  end if;

  -- Contrôle des envois précédents.
  update private.club_subscription_reminders reminder
  set delivered_at = p_now
  from net._http_response response
  where reminder.request_id = response.id
    and reminder.delivered_at is null
    and response.status_code between 200 and 299;

  delete from private.club_subscription_reminders reminder
  using net._http_response response
  where reminder.request_id = response.id
    and reminder.delivered_at is null
    and reminder.recipients > 0
    and (response.status_code is null or response.status_code not between 200 and 299);

  for v_club in
    select club.id, club.name, sub.status, sub.base_price_cents,
      private.club_amount_due_cents(club.id) as amount_due_cents,
      private.club_suspension_due_at(
        sub.status, sub.trial_ends_at, sub.current_period_end) as due_at
    from public.clubs club
    join public.club_subscriptions sub on sub.club_id = club.id
    where club.status = 'active'
  loop
    continue when v_club.due_at is null;
    v_end_at := v_club.due_at - private.unpaid_grace_period();
    continue when v_end_at <= p_now
      or v_end_at > p_now + private.subscription_reminder_lead();
    continue when exists (
      select 1 from private.club_subscription_reminders reminder
      where reminder.club_id = v_club.id and reminder.due_at = v_end_at
    );

    v_emails := private.club_admin_billing_emails(v_club.id);
    v_request := null;
    if coalesce(array_length(v_emails, 1), 0) > 0 then
      v_request := private.http_post(
        url := private.edge_function_url('account-email'),
        body := jsonb_build_object(
          'action', 'subscription-reminder',
          'recipients', to_jsonb(v_emails),
          'club_name', v_club.name,
          'trial', v_club.status = 'trialing',
          'due_on', to_char(v_end_at at time zone 'Europe/Paris', 'DD/MM/YYYY'),
          'amount_cents', coalesce(v_club.amount_due_cents, v_club.base_price_cents)
        ),
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'x-push-token', v_token,
          'x-club-id', v_club.id::text
        ),
        timeout_milliseconds := 10000
      );
    end if;
    -- Noté après la demande d'envoi (et non avant) ; la réponse est vérifiée
    -- au passage suivant.
    insert into private.club_subscription_reminders (
      club_id, due_at, recipients, sent_at, request_id
    ) values (
      v_club.id, v_end_at, coalesce(array_length(v_emails, 1), 0), p_now, v_request
    );
    v_count := v_count + 1;
  end loop;

  return v_count;
end;
$$;
