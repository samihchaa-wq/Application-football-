-- Décision Samih (06/12) : un club suspendu pour impayé est effacé après 3 ans
-- (private.unpaid_data_retention, inchangé), mais ses administrateurs sont
-- prévenus par e-mail 30 jours avant. Même mécanique que le rappel d'échéance :
-- la base demande l'envoi à account-email (action club-purge-warning), note
-- chaque avertissement, vérifie la réponse au passage suivant et relance si
-- l'envoi a échoué. Aucune adresse d'administrateur : alerte « À faire » pour
-- l'éditeur, une seule par club.

create function private.club_purge_notice() returns interval
language sql immutable
set search_path to ''
as $$ select interval '30 days' $$;

revoke all on function private.club_purge_notice() from public, anon, authenticated;

create table private.club_purge_warnings (
  club_id uuid primary key references public.clubs(id) on delete cascade,
  purge_at timestamptz not null,
  recipients integer not null check (recipients >= 0),
  sent_at timestamptz not null default now(),
  request_id bigint,
  delivered_at timestamptz
);

comment on table private.club_purge_warnings is
  'Avertissements « ton club va être effacé faute de paiement » envoyés aux administrateurs, un par club.';

alter table private.club_purge_warnings enable row level security;
revoke all on private.club_purge_warnings from public, anon, authenticated;
create policy club_isolation on private.club_purge_warnings
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on private.club_purge_warnings
  for all to club_scope using (true) with check (true);

create function private.send_club_purge_warnings(p_now timestamptz default now())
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

  for v_club in
    select club.id, club.name,
      sub.auto_suspended_at + private.unpaid_data_retention() as purge_at
    from public.clubs club
    join public.club_subscriptions sub on sub.club_id = club.id
    where club.status = 'suspended'
      and sub.auto_suspended_at is not null
      and sub.auto_suspended_at + private.unpaid_data_retention() > p_now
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
        'Effacement du club « ' || v_club.name || ' » le '
          || to_char(v_club.purge_at at time zone 'Europe/Paris', 'DD/MM/YYYY')
          || ' : aucun administrateur avec une adresse e-mail, personne n''a pu être prévenu.'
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

-- Chaque jour à 8 h 17 UTC.
select cron.schedule(
  'club-purge-warnings',
  '17 8 * * *',
  $cron$select private.send_club_purge_warnings(now());$cron$
);
