-- Audit NE6 : un envoi de notification « une seule fois » (rappel pronostic,
-- vote HDM, composition, annulation, nouveau compte, badges…) était perdu sans
-- trace si le service d'envoi avait un raté : la base notait « envoyé » avant
-- l'appel et ne relisait jamais la réponse.
--
-- Désormais chaque appel à la fonction d'envoi (send-push) est inscrit dans un
-- journal ; une tâche relit les réponses toutes les 2 minutes :
--  - réponse 2xx : réglé ;
--  - échec sûr (500/502/503 : la fonction n'a rien envoyé, ou impossible de
--    la joindre) : nouvel essai, 3 au plus, pendant 2 heures ;
--  - échec définitif : alerte « À faire » pour l'éditeur.
-- Pas de nouvel essai après un délai dépassé (504, expiration) : la fonction a
-- pu envoyer en partie, mieux vaut manquer une notification qu'en doubler une.

create table private.push_request_log (
  id bigint generated always as identity primary key,
  club_id uuid references public.clubs(id) on delete cascade,
  request_id bigint,
  url text not null,
  body jsonb not null,
  sent_at timestamptz not null default now(),
  attempts integer not null default 1,
  settled boolean not null default false
);

create index push_request_log_club_idx on private.push_request_log (club_id);
create index push_request_log_open_idx on private.push_request_log (sent_at) where not settled;

comment on table private.push_request_log is
  'Appels à la fonction d''envoi de notifications, relus pour réessayer les échecs sûrs.';

alter table private.push_request_log enable row level security;
revoke all on private.push_request_log from public, anon, authenticated;
create policy club_isolation on private.push_request_log
  as restrictive for all to public
  using (club_id is null or club_id = (select private.current_club_id()))
  with check (club_id is null or club_id = (select private.current_club_id()));
create policy club_scope_access on private.push_request_log
  for all to club_scope using (true) with check (true);

create or replace function private.http_post(
  url text,
  body jsonb default '{}'::jsonb,
  params jsonb default '{}'::jsonb,
  headers jsonb default '{"Content-Type": "application/json"}'::jsonb,
  timeout_milliseconds integer default 5000
) returns bigint
language plpgsql security definer
set search_path to ''
as $$
declare
  v_headers jsonb := coalesce(headers, '{}'::jsonb);
  v_club uuid := private.current_club_id();
  v_function text;
  v_timestamp bigint := floor(extract(epoch from clock_timestamp()))::bigint;
  v_request bigint;
  v_club_text text;
begin
  -- Un en-tête déjà fourni par l'appelant est conservé tel quel.
  if v_club is not null and not (v_headers ? 'x-club-id') then
    v_headers := v_headers || jsonb_build_object('x-club-id', v_club::text);
  end if;

  if coalesce(v_headers ->> 'x-push-token', '') <> '' then
    v_function := substring(url from '/functions/v1/([A-Za-z0-9_-]+)');
    if v_function is not null then
      v_headers := v_headers || jsonb_build_object(
        'x-push-timestamp', v_timestamp::text,
        'x-push-signature-v2',
        private.internal_call_signature_v2(
          v_headers ->> 'x-push-token',
          v_function,
          v_headers ->> 'x-club-id',
          v_timestamp,
          -- Même texte que celui qu'envoie pg_net (vérifié par le test).
          encode(
            sha256(case when body is null then ''::bytea else convert_to(body::text, 'UTF8') end),
            'hex'
          )
        )
      );
    end if;
  end if;

  -- Le mot de passe brut ne part jamais, même vers une adresse inattendue.
  v_headers := v_headers - 'x-push-token';

  v_request := net.http_post(
    url := url,
    body := body,
    params := params,
    headers := v_headers,
    timeout_milliseconds := timeout_milliseconds
  );

  -- Appels à send-push : inscrits pour être relus (jamais bloquant).
  if v_function = 'send-push' then
    begin
      v_club_text := v_headers ->> 'x-club-id';
      insert into private.push_request_log (club_id, request_id, url, body)
      values (
        case when v_club_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
          then v_club_text::uuid end,
        v_request, url, coalesce(body, '{}'::jsonb)
      );
    exception when others then
      raise warning 'push_request_log : %', sqlerrm;
    end;
  end if;

  return v_request;
end;
$$;

revoke all on function private.http_post(text, jsonb, jsonb, jsonb, integer) from public;
grant execute on function private.http_post(text, jsonb, jsonb, jsonb, integer) to club_scope;

create or replace function private.retry_failed_push_requests(p_now timestamptz default now())
returns integer
language plpgsql
set search_path to ''
as $$
declare
  v_token text;
  v_row record;
  v_status integer;
  v_error text;
  v_has_response boolean;
  v_failed boolean;
  v_headers jsonb;
  v_new bigint;
  v_stamp bigint;
  v_retried integer := 0;
begin
  select secret.decrypted_secret into v_token
  from private.vault_secrets() secret
  where secret.name = 'push_internal_token';

  for v_row in
    select * from private.push_request_log
    where not settled
    order by sent_at
    for update skip locked
  loop
    select true, response.status_code, response.error_msg
      into v_has_response, v_status, v_error
    from net._http_response response
    where response.id = v_row.request_id;

    if not coalesce(v_has_response, false) then
      -- Pas encore de réponse : on attend, sauf si l'appel est trop ancien.
      if v_row.sent_at < p_now - interval '2 hours' then
        update private.push_request_log set settled = true where id = v_row.id;
      end if;
      continue;
    end if;

    if v_status between 200 and 299 then
      update private.push_request_log set settled = true where id = v_row.id;
      continue;
    end if;

    v_failed := v_status in (500, 502, 503)
      or (v_status is null and coalesce(v_error, '') ~* 'connect|resolve|refused|unreachable');

    if not v_failed or v_row.sent_at < p_now - interval '2 hours' then
      update private.push_request_log set settled = true where id = v_row.id;
      continue;
    end if;

    if v_row.attempts >= 3 or v_token is null then
      update private.push_request_log set settled = true where id = v_row.id;
      insert into private.payment_alerts (kind, stripe_object_id, message)
      values (
        'other',
        'push-failed:' || v_row.id::text,
        'Notification non envoyée après ' || v_row.attempts || ' essais'
          || coalesce(' (type « ' || (v_row.body ->> 'kind') || ' »)', '')
          || ', le ' || to_char(v_row.sent_at at time zone 'Europe/Paris', 'DD/MM/YYYY HH24:MI') || '.'
      )
      on conflict (stripe_object_id) do nothing;
      continue;
    end if;

    v_headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-token', v_token);
    if v_row.club_id is not null then
      v_headers := v_headers || jsonb_build_object('x-club-id', v_row.club_id::text);
    end if;
    -- Nouvel appel, sans nouvelle ligne de journal : on met la ligne à jour.
    v_stamp := floor(extract(epoch from clock_timestamp()))::bigint;
    v_headers := v_headers || jsonb_build_object(
      'x-push-timestamp', v_stamp::text,
      'x-push-signature-v2',
      private.internal_call_signature_v2(
        v_token,
        'send-push',
        v_row.club_id::text,
        v_stamp,
        encode(sha256(convert_to(v_row.body::text, 'UTF8')), 'hex')
      )
    );
    v_headers := v_headers - 'x-push-token';
    v_new := net.http_post(
      url := v_row.url,
      body := v_row.body,
      headers := v_headers,
      timeout_milliseconds := 10000
    );
    update private.push_request_log
    set request_id = v_new, attempts = attempts + 1, sent_at = p_now
    where id = v_row.id;
    v_retried := v_retried + 1;
  end loop;

  delete from private.push_request_log where settled and sent_at < p_now - interval '2 days';
  return v_retried;
end;
$$;

revoke all on function private.retry_failed_push_requests(timestamptz) from public, anon, authenticated;

select cron.schedule(
  'push-request-retry',
  '*/2 * * * *',
  $cron$select private.retry_failed_push_requests(now());$cron$
);
