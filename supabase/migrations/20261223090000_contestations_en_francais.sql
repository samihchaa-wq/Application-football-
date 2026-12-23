-- L'alerte de contestation affichait à l'éditeur les codes anglais de Stripe
-- (« fraudulent : needs_response »), dans le poste de contrôle et par e-mail.
-- Elle dit maintenant en français ce qui se passe et ce qu'il doit faire.

create function private.dispute_alert_message(p_reason text, p_status text)
returns text
language sql immutable
set search_path to ''
as $$
  select 'Contestation de carte ('
    || case p_reason
         when 'fraudulent' then 'paiement non reconnu'
         when 'unrecognized' then 'paiement non reconnu'
         when 'duplicate' then 'payé deux fois'
         when 'product_not_received' then 'service non reçu'
         when 'product_unacceptable' then 'service non conforme'
         when 'subscription_canceled' then 'abonnement annulé'
         when 'credit_not_processed' then 'remboursement non reçu'
         else 'motif à lire dans Stripe'
       end
    || ') : '
    || case p_status
         when 'needs_response' then 'réponds dans Stripe avant la date limite'
         when 'warning_needs_response' then 'réponds dans Stripe avant la date limite'
         when 'under_review' then 'en cours d''examen par la banque'
         when 'warning_under_review' then 'en cours d''examen par la banque'
         when 'won' then 'gagnée'
         when 'warning_closed' then 'classée sans suite'
         when 'lost' then 'perdue'
         else 'à suivre dans Stripe'
       end
    || '.'
$$;

revoke all on function private.dispute_alert_message(text, text)
  from public, anon, authenticated;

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
$$;
