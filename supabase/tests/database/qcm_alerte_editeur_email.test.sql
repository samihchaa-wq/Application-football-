begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- PAY-06 : l'éditeur reçoit un e-mail pour un litige, un remboursement sans
-- paiement connu et un événement Stripe en échec.

select vault.create_secret('test-token', 'push_internal_token')
where not exists (
  select 1 from vault.secrets secret where secret.name = 'push_internal_token'
);

update private.invoice_settings
set seller_name = 'Éditeur Test', seller_address = '1 rue Test, Paris',
    siret = '12345678900012', contact_email = 'editeur@example.invalid';

select set_config('test.marker',
  (select coalesce(max(id), 0) from net.http_request_queue)::text, true);

create function pg_temp.alerts() returns jsonb
language sql as $function$
  select coalesce(jsonb_agg(convert_from(queue.body, 'UTF8')::jsonb order by queue.id), '[]')
  from net.http_request_queue queue
  where queue.id > current_setting('test.marker')::bigint
    and queue.url like '%/functions/v1/account-email'
    and convert_from(queue.body, 'UTF8')::jsonb ->> 'action' = 'platform-alert';
$function$;

insert into private.payment_alerts (kind, stripe_object_id, club_name, amount_cents, message)
values ('dispute', 'dp_test_1', 'Club Test', 7900, 'Contestation de carte (fraude) : ouverte.');
select is(jsonb_array_length(pg_temp.alerts()), 1, 'un litige envoie un e-mail à l''éditeur');
select is(pg_temp.alerts() -> 0 ->> 'recipient', 'editeur@example.invalid',
  'l''e-mail va à l''adresse de contact de l''éditeur');

insert into private.payment_alerts (kind, stripe_object_id, message)
values ('refund_unmatched', 're_test_1', 'Remboursement Stripe sans paiement correspondant dans l''appli.');
select is(jsonb_array_length(pg_temp.alerts()), 2, 'un remboursement orphelin envoie un e-mail');

insert into private.stripe_events (id, type, livemode, ok, error)
values ('evt_ok_1', 'checkout.session.completed', false, true, null);
select is(jsonb_array_length(pg_temp.alerts()), 2, 'un événement réussi n''envoie rien');

insert into private.stripe_events (id, type, livemode, ok, error)
values ('evt_ko_1', 'checkout.session.completed', false, false, 'Paiement non enregistré');
select is(jsonb_array_length(pg_temp.alerts()), 3, 'un événement en échec envoie un e-mail');

update private.stripe_events set error = 'Paiement non enregistré (2)' where id = 'evt_ko_1';
select is(jsonb_array_length(pg_temp.alerts()), 3, 'la relance de Stripe n''envoie pas un second e-mail');

update private.invoice_settings set contact_email = '';
insert into private.payment_alerts (kind, stripe_object_id, message)
values ('other', 'x_test_1', 'Autre alerte');
select is(jsonb_array_length(pg_temp.alerts()), 3, 'sans adresse de contact, aucun e-mail ne part');

-- EXP-01 : plusieurs adresses d'alerte, sans doublon avec l'adresse de contact.
update private.invoice_settings
set contact_email = 'a@example.invalid',
    alert_emails = array['a@example.invalid', 'b@example.invalid'];
insert into private.payment_alerts (kind, stripe_object_id, message)
values ('other', 'x_test_2', 'Autre alerte 2');
select is(jsonb_array_length(pg_temp.alerts()), 5,
  'deux adresses distinctes reçoivent chacune un e-mail (sans doublon)');

select * from finish();
rollback;
