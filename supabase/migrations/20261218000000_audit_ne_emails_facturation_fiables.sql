-- Audit notifications NE2, NE4, NE5 : e-mails de facturation fiables.
--
-- NE4 : les e-mails de facturation (rappel d'échéance, avertissement
--   d'effacement) ne partent plus qu'à une adresse CONFIRMÉE. Une adresse
--   « en attente » peut être une faute de frappe. Sans adresse confirmée, la
--   fonction existante crée déjà une alerte « À faire » pour l'éditeur.
-- NE2 : l'envoi répond désormais 502 quand personne n'a été joint (voir la
--   fonction serveur) ; ce 502 est relu ici. Les réponses du service d'envoi
--   (pg_net) ne sont gardées que quelques heures : la vérification se fait
--   donc aussi 30 minutes après l'envoi, plus seulement le lendemain.
--   Un club n'est effacé que s'il a été prévenu (avertissement livré depuis
--   au moins 7 jours), et un club déjà échu sans avertissement est prévenu
--   avant d'être effacé.
-- NE5 : l'alerte « plafond d'e-mails » a un objet propre (elle part hors
--   plafond, voir la fonction serveur).

create or replace function private.club_admin_billing_emails(p_club_id uuid)
returns text[]
language sql stable
set search_path to ''
as $$
  select coalesce(array_agg(distinct email order by email), '{}')
  from (
    select profile.contact_email as email
    from public.profiles profile
    where profile.club_id = p_club_id
      and profile.role = 'admin'
      and profile.status = 'active'
  ) admins
  where email is not null
$$;

revoke all on function private.club_admin_billing_emails(uuid) from public, anon, authenticated;

-- Relecture des réponses d'envoi des deux e-mails de facturation.
create or replace function private.check_billing_mail_deliveries(p_now timestamptz default now())
returns void
language plpgsql
set search_path to ''
as $$
begin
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

  update private.club_purge_warnings warning
  set delivered_at = p_now
  from net._http_response response
  where warning.request_id = response.id
    and warning.delivered_at is null
    and response.status_code between 200 and 299;

  -- Envoi échoué : on oublie la ligne, l'avertissement repart au passage suivant.
  delete from private.club_purge_warnings warning
  using net._http_response response
  where warning.request_id = response.id
    and warning.delivered_at is null
    and warning.recipients > 0
    and (response.status_code is null or response.status_code not between 200 and 299);

  -- Réponse perdue (conservée seulement quelques heures) : l'avertissement
  -- n'est pas prouvé livré, on le renvoie plutôt que de bloquer l'effacement.
  delete from private.club_purge_warnings warning
  where warning.delivered_at is null
    and warning.recipients > 0
    and warning.sent_at < p_now - interval '2 days'
    and not exists (
      select 1 from net._http_response response where response.id = warning.request_id
    );

  -- Aucun destinataire au dernier passage : réévalué chaque jour, au cas où
  -- un administrateur aurait confirmé son adresse entre-temps.
  delete from private.club_purge_warnings warning
  where warning.delivered_at is null and warning.recipients = 0;
end;
$$;

revoke all on function private.check_billing_mail_deliveries(timestamptz) from public, anon, authenticated;

select cron.schedule(
  'billing-mail-delivery-check',
  '47 8 * * *',
  $cron$select private.check_billing_mail_deliveries(now());$cron$
);

create or replace function private.send_club_purge_warnings(p_now timestamptz default now())
returns integer
language plpgsql
set search_path to ''
as $$
declare
  v_token text;
  v_club record;
  v_emails text[];
  v_request bigint;
  v_count integer := 0;
begin
  select secret.decrypted_secret into v_token
  from private.vault_secrets() secret
  where secret.name = 'push_internal_token';
  -- Envoi non configuré : rien n'est noté, l'avertissement partira dès qu'il le sera.
  if v_token is null then
    return 0;
  end if;

  perform private.check_billing_mail_deliveries(p_now);

  -- Aussi les clubs déjà échus sans avertissement : ils sont prévenus, puis
  -- effacés 7 jours plus tard au plus tôt.
  for v_club in
    select club.id, club.name,
      greatest(sub.auto_suspended_at + private.unpaid_data_retention(),
               p_now + interval '7 days') as purge_at
    from public.clubs club
    join public.club_subscriptions sub on sub.club_id = club.id
    where club.status = 'suspended'
      and sub.auto_suspended_at is not null
      and sub.auto_suspended_at + private.unpaid_data_retention()
          <= p_now + private.club_purge_notice()
      and not exists (
        select 1 from private.club_purge_warnings warning
        where warning.club_id = club.id
      )
  loop
    v_emails := private.club_admin_billing_emails(v_club.id);
    v_request := null;
    if coalesce(array_length(v_emails, 1), 0) > 0 then
      v_request := private.http_post(
        url := private.edge_function_url('account-email'),
        body := jsonb_build_object(
          'action', 'club-purge-warning',
          'recipients', to_jsonb(v_emails),
          'club_name', v_club.name,
          'purge_on', to_char(v_club.purge_at at time zone 'Europe/Paris', 'DD/MM/YYYY')
        ),
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'x-push-token', v_token,
          'x-club-id', v_club.id::text
        ),
        timeout_milliseconds := 10000
      );
    else
      insert into private.payment_alerts (kind, stripe_object_id, message)
      values (
        'other',
        'purge-no-email:' || v_club.id::text,
        'Effacement du club « ' || v_club.name || ' » : aucun administrateur avec une adresse e-mail confirmée, personne n''a pu être prévenu. Le club ne sera PAS effacé tant qu''il n''a pas été prévenu.'
      )
      on conflict (stripe_object_id) do nothing;
    end if;
    insert into private.club_purge_warnings (club_id, purge_at, recipients, sent_at, request_id)
    values (v_club.id, v_club.purge_at, coalesce(array_length(v_emails, 1), 0), p_now, v_request);
    v_count := v_count + 1;
  end loop;

  return v_count;
end;
$$;

revoke all on function private.send_club_purge_warnings(timestamptz) from public, anon, authenticated;

-- Le rappel d'échéance relit aussi les réponses via la fonction commune.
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
  if v_token is null then
    return 0;
  end if;

  perform private.check_billing_mail_deliveries(p_now);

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
      insert into private.payment_alerts (kind, stripe_object_id, message)
      values (
        'other',
        'reminder-no-email:' || v_club.id::text || ':' || to_char(v_end_at, 'YYYY-MM-DD'),
        'Rappel d''échéance impossible : le club « ' || v_club.name
          || ' » n''a aucun administrateur avec une adresse e-mail confirmée.'
      )
      on conflict (stripe_object_id) do nothing;
    end if;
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

-- Effacement : seulement les clubs prévenus (avertissement livré depuis 7 jours).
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
  delete from private.club_referrals where referrer_club_id = any(v_clubs) or referred_club_id = any(v_clubs);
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

-- NE5 : objet propre pour l'alerte plafond d'e-mails et l'anonymisation.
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
      when 'email_quota' then 'Plafond d''e-mails du jour'
      when 'anonymization_failed' then 'Anonymisation échouée'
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
