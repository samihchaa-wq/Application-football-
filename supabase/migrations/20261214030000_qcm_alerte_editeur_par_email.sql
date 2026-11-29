-- PAY-06 : l'éditeur est prévenu par e-mail, tout de suite, d'un échec de
-- webhook Stripe, d'un litige (contestation de carte) ou d'un remboursement
-- sans paiement connu. Avant, il fallait ouvrir l'écran « À faire ».
--
-- L'e-mail part vers l'adresse de contact de l'éditeur
-- (private.invoice_settings.contact_email), par la fonction account-email
-- (signature interne). Sans adresse ou sans envoi configuré, rien ne part et
-- l'alerte reste visible dans « À faire ».

create or replace function private.notify_publisher(p_subject text, p_text text)
returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  v_token text;
  v_to text;
begin
  select btrim(contact_email) into v_to from private.invoice_settings;
  if v_to is null or v_to = '' then
    return;
  end if;
  select secret.decrypted_secret into v_token
  from private.vault_secrets() secret
  where secret.name = 'push_internal_token';
  if v_token is null then
    return;
  end if;
  perform private.http_post(
    url := private.edge_function_url('account-email'),
    body := jsonb_build_object(
      'action', 'platform-alert',
      'recipient', v_to,
      'subject', p_subject,
      'text', p_text
    ),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-token', v_token
    ),
    timeout_milliseconds := 10000
  );
exception when others then
  -- Une alerte ne doit jamais faire échouer l'enregistrement du paiement.
  raise warning 'notify_publisher: %', sqlerrm;
end;
$$;

alter function private.notify_publisher(text, text) owner to postgres;
revoke all on function private.notify_publisher(text, text) from public, anon, authenticated;

-- Alerte de paiement (litige, remboursement orphelin…) : e-mail à l'insertion
-- et quand une contestation évolue.
create or replace function private.email_payment_alert() returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  if new.kind = 'sync_failed' then
    return new;
  end if;
  if tg_op = 'UPDATE' and new.message is not distinct from old.message then
    return new;
  end if;
  perform private.notify_publisher(
    case new.kind
      when 'dispute' then 'Contestation de paiement par carte'
      when 'refund_unmatched' then 'Remboursement Stripe sans paiement connu'
      when 'payment_failed' then 'Paiement par carte échoué'
      else 'Alerte de paiement'
    end,
    new.message
      || case when new.club_name is not null then E'\nClub : ' || new.club_name else '' end
      || case when new.amount_cents is not null
           then E'\nMontant : ' || to_char(new.amount_cents / 100.0, 'FM999990D00') || ' €'
           else '' end
  );
  return new;
end;
$$;

alter function private.email_payment_alert() owner to postgres;
revoke all on function private.email_payment_alert() from public, anon, authenticated;

create trigger payment_alerts_email_publisher
  after insert or update of message on private.payment_alerts
  for each row execute function private.email_payment_alert();

-- Événement Stripe dont le traitement a échoué (paiement non enregistré…) :
-- e-mail au premier échec seulement (Stripe relance pendant plusieurs jours).
create or replace function private.email_failed_stripe_event() returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  if new.ok then
    return new;
  end if;
  if tg_op = 'UPDATE' and old.ok is not true then
    return new;
  end if;
  perform private.notify_publisher(
    'Événement Stripe non traité',
    'Stripe a envoyé un événement (' || new.type || ') que l''application n''a pas pu traiter.'
      || E'\nErreur : ' || coalesce(new.error, 'inconnue')
      || E'\nIdentifiant : ' || new.id
      || E'\nUn client a peut-être payé sans que son abonnement soit activé.'
  );
  return new;
end;
$$;

alter function private.email_failed_stripe_event() owner to postgres;
revoke all on function private.email_failed_stripe_event() from public, anon, authenticated;

create trigger stripe_events_email_publisher
  after insert or update of ok on private.stripe_events
  for each row execute function private.email_failed_stripe_event();
