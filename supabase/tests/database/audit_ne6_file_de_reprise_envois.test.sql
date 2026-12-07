begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Audit NE6 : les appels à send-push sont relus ; échec sûr = nouvel essai.

select vault.create_secret('test-token', 'push_internal_token')
where not exists (
  select 1 from vault.secrets secret where secret.name = 'push_internal_token'
);

delete from private.push_request_log;

create temporary table ids (label text primary key, log_id bigint, req bigint) on commit drop;

-- Un appel réel à send-push est inscrit au journal.
select private.http_post(
  url := 'http://127.0.0.1:1/functions/v1/send-push',
  body := '{"kind":"prediction_reminder"}'::jsonb,
  headers := '{"Content-Type":"application/json","x-push-token":"test-token"}'::jsonb
) is not null as posted \gset
select is((select count(*)::int from private.push_request_log), 1,
  'un appel à send-push est inscrit au journal');
select is(
  (select attempts from private.push_request_log), 1, 'premier essai');

-- Un appel vers une autre fonction n'est pas inscrit.
select private.http_post(
  url := 'http://127.0.0.1:1/functions/v1/account-email',
  body := '{}'::jsonb,
  headers := '{"Content-Type":"application/json","x-push-token":"test-token"}'::jsonb
) is not null as posted2 \gset
select is((select count(*)::int from private.push_request_log), 1,
  'les autres fonctions ne sont pas inscrites');

delete from private.push_request_log;
insert into private.push_request_log (request_id, url, body, sent_at)
values
  (900001, 'http://127.0.0.1:1/functions/v1/send-push', '{"kind":"a"}', now() - interval '5 minutes'),
  (900002, 'http://127.0.0.1:1/functions/v1/send-push', '{"kind":"b"}', now() - interval '5 minutes'),
  (900003, 'http://127.0.0.1:1/functions/v1/send-push', '{"kind":"c"}', now() - interval '5 minutes'),
  (900004, 'http://127.0.0.1:1/functions/v1/send-push', '{"kind":"d"}', now() - interval '5 minutes');
update private.push_request_log set attempts = 3 where request_id = 900004;

insert into net._http_response (id, status_code, content_type, headers, content, timed_out, error_msg, created)
values
  (900001, 503, null, null, null, false, null, now()),
  (900002, 200, null, null, null, false, null, now()),
  (900003, 400, null, null, null, false, null, now()),
  (900004, 500, null, null, null, false, null, now());

select is(private.retry_failed_push_requests(), 1, 'un seul envoi est relancé (le 503)');
select is((select attempts from private.push_request_log where body ->> 'kind' = 'a'), 2,
  'le 503 est réessayé : 2e essai');
select ok((select request_id from private.push_request_log where body ->> 'kind' = 'a') <> 900001,
  'avec une nouvelle requête');
select is((select settled from private.push_request_log where body ->> 'kind' = 'b'), true,
  'un succès est réglé');
select is((select settled from private.push_request_log where body ->> 'kind' = 'c'), true,
  'un refus 400 est réglé sans réessai');
select is((select attempts from private.push_request_log where body ->> 'kind' = 'c'), 1,
  'pas de réessai sur un 400');
select is((select settled from private.push_request_log where body ->> 'kind' = 'd'), true,
  'après 3 essais, la ligne est réglée');
select ok(exists (select 1 from private.payment_alerts where stripe_object_id like 'push-failed:%'),
  'et une alerte « À faire » prévient l''éditeur');

select ok(exists (select 1 from cron.job where jobname = 'push-request-retry'),
  'la relecture est planifiée');

select * from finish();
rollback;
