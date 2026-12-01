-- Audit P03 : un club sans adresse e-mail d'administrateur recevait la mention
-- « prévenu » sans que personne ne le sache. Désormais une alerte « À faire »
-- prévient l'éditeur (une seule par club et par échéance). Le reste de la
-- fonction est identique à la version en production.

create or replace function private.send_subscription_due_reminders(p_now timestamp with time zone default now())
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
    else
      -- Personne à prévenir : l'éditeur doit contacter le club autrement.
      insert into private.payment_alerts (kind, stripe_object_id, message)
      values (
        'other',
        'reminder-no-email:' || v_club.id::text || ':' || to_char(v_end_at, 'YYYY-MM-DD'),
        'Rappel d''échéance impossible : le club « ' || v_club.name
          || ' » n''a aucun administrateur avec une adresse e-mail.'
      )
      on conflict (stripe_object_id) do nothing;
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
