begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Une année payée ne se paie pas deux fois ; une année remboursée est
-- retirée, quoi qui la suive ; un paiement par carte porte la date de Paris ;
-- une fermeture décidée à la main résiste à une contestation de carte.

update private.invoice_settings
set seller_name = 'Éditeur Test', seller_address = '1 rue Test, Paris',
    siret = '12345678900012', contact_email = 'editeur@example.invalid';

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs select 'a', (public.create_club('Club Année Une', 'CAU', null, null, null, null)).id;
insert into test_clubs select 'b', (public.create_club('Club Année Deux', 'CAD', null, null, null, null)).id;
insert into test_clubs select 'c', (public.create_club('Club Fermé Main', 'CFM', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.id || '@example.invalid',
  jsonb_build_object('first_name', 'Test', 'last_name', v.label),
  jsonb_build_object('club_id', (select id from test_clubs where label = v.club))
from (values
  ('7d000000-0000-0000-0000-000000000001', 'AdminUn', 'a'),
  ('7d000000-0000-0000-0000-000000000002', 'AdminDeux', 'a'),
  ('7d000000-0000-0000-0000-000000000003', 'AdminTrois', 'c'),
  ('7d000000-0000-0000-0000-0000000000e1', 'Editeur', 'b')
) as v(id, label, club);
update public.profiles set status = 'active', role = 'admin' where id::text like '7d000000-%';
insert into private.platform_operators (user_id) values ('7d000000-0000-0000-0000-0000000000e1');

create function pg_temp.act_as(p_id text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"%s","role":"authenticated","aud":"authenticated"}', p_id), true);
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '{"role":"service_role"}', true);
$$;
create function pg_temp.club(p_label text) returns uuid language sql as $$
  select id from test_clubs where label = p_label;
$$;
create function pg_temp.fin(p_label text) returns timestamptz language sql as $$
  select current_period_end from public.club_subscriptions where club_id = pg_temp.club(p_label);
$$;

-- 1. Deux administrateurs, deux écrans ouverts : le deuxième paiement est refusé.
create temporary table achat (payload jsonb) on commit drop;
select pg_temp.act_as('7d000000-0000-0000-0000-000000000001');
insert into achat select public.admin_prepare_card_payment();
select pg_temp.as_server();
select public.stripe_record_card_payment(
  (select (payload ->> 'checkout_id')::uuid from achat), 'cs_annee_1', 7900, 'eur');
select public.stripe_attach_card_details('cs_annee_1', 'pi_annee_1', 144, null);
select pg_temp.act_as('7d000000-0000-0000-0000-000000000002');
select throws_like($$select public.admin_prepare_card_payment()$$,
  'Ton abonnement est déjà réglé jusqu''au %',
  'un autre administrateur ne paie pas l''année une deuxième fois');
update public.club_subscriptions set current_period_end = now() + interval '29 days'
where club_id = pg_temp.club('a');
select lives_ok($$select public.admin_prepare_card_payment()$$,
  'le renouvellement s''ouvre 30 jours avant l''échéance');

-- 2. Un club suspendu pour une contestation peut toujours payer pour rouvrir.
update public.club_subscriptions set current_period_end = now() + interval '300 days'
where club_id = pg_temp.club('a');
select pg_temp.as_server();
select public.stripe_record_dispute('dp_annee_1', 'pi_annee_1', 7900, 'fraudulent', 'needs_response');
select pg_temp.act_as('7d000000-0000-0000-0000-000000000001');
select lives_ok($$select public.admin_prepare_card_payment()$$,
  'club suspendu par une contestation : il peut payer');

-- 3. Une année remboursée est retirée, même suivie d'une autre période.
select pg_temp.act_as('7d000000-0000-0000-0000-0000000000e1');
update public.club_subscriptions
set status = 'active', current_period_end = now() + interval '1 day' where club_id = pg_temp.club('b');
select public.platform_record_manual_payment(pg_temp.club('b'), 7900, 'virement', current_date, null, 'REF-1');
update public.club_payments set created_at = created_at - interval '1 hour' where reference = 'REF-1';
select public.platform_record_manual_payment(pg_temp.club('b'), 7900, 'cheque', current_date, null, 'REF-2');
select public.platform_grant_free_period(pg_temp.club('b'), 0, 10, 'geste');
select public.platform_record_refund(
  (select id from public.club_payments where reference = 'REF-1'), 7900, 'virement', 'doublon');
select is(pg_temp.fin('b'), now() + interval '1 day' + interval '1 year' + interval '10 days',
  'rembourser le premier de deux paiements retire une année, la période offerte reste');
select public.platform_record_refund(
  (select id from public.club_payments where reference = 'REF-2'), 4000, 'virement', 'geste');
select is(pg_temp.fin('b'), now() + interval '1 day' + interval '1 year' + interval '10 days',
  'un remboursement partiel ne retire rien');
select public.platform_record_refund(
  (select id from public.club_payments where reference = 'REF-2'), 3900, 'virement', 'reste');
select is(pg_temp.fin('b'), now() + interval '1 day' + interval '10 days',
  'rembourser le second retire la seconde année');

-- 4. Une année déjà finie et suivie d'une autre ne change plus rien.
update public.club_payments set refunded_cents = 0, period_end = now() - interval '2 days'
where reference = 'REF-1';
update public.club_subscriptions set current_period_end = now() + interval '363 days'
where club_id = pg_temp.club('b');
select public.platform_record_refund(
  (select id from public.club_payments where reference = 'REF-1'), 7900, 'virement', 'geste');
select is(pg_temp.fin('b'), now() + interval '363 days',
  'rembourser une année passée ne raccourcit pas l''année en cours');

-- 5. Date de Paris, quelle que soit l'heure (deux fuseaux opposés : l'un des
-- deux est toujours à une autre date que Paris).
select pg_temp.as_server();
insert into private.card_checkouts (id, club_id, amount_cents, discount_percent, welcome_percent, created_by)
values ('7d000000-0000-0000-0000-00000000c001', pg_temp.club('b'), 7900, 0, 0, '7d000000-0000-0000-0000-0000000000e1'),
       ('7d000000-0000-0000-0000-00000000c002', pg_temp.club('b'), 7900, 0, 0, '7d000000-0000-0000-0000-0000000000e1');
set local timezone = 'Pacific/Kiritimati';
select public.stripe_record_card_payment('7d000000-0000-0000-0000-00000000c001', 'cs_annee_2', 7900, 'eur');
set local timezone = 'Pacific/Pago_Pago';
select public.stripe_record_card_payment('7d000000-0000-0000-0000-00000000c002', 'cs_annee_3', 7900, 'eur');
reset timezone;
select is(
  (select array_agg(distinct received_on) from public.club_payments
   where stripe_checkout_session_id in ('cs_annee_2', 'cs_annee_3')),
  array[(now() at time zone 'Europe/Paris')::date],
  'un paiement par carte porte la date de Paris');

-- 6. Club fermé à la main, puis contestation : il reste fermé à la main.
insert into private.card_checkouts (id, club_id, amount_cents, discount_percent, welcome_percent, created_by)
values ('7d000000-0000-0000-0000-00000000c003', pg_temp.club('c'), 7900, 0, 0, '7d000000-0000-0000-0000-000000000003');
select public.stripe_record_card_payment('7d000000-0000-0000-0000-00000000c003', 'cs_annee_4', 7900, 'eur');
select public.stripe_attach_card_details('cs_annee_4', 'pi_annee_4', 144, null);
select pg_temp.act_as('7d000000-0000-0000-0000-0000000000e1');
select public.platform_set_club_access(pg_temp.club('c'), true);
select pg_temp.as_server();
select public.stripe_record_dispute('dp_annee_4', 'pi_annee_4', 7900, 'fraudulent', 'needs_response');
select pg_temp.act_as('7d000000-0000-0000-0000-000000000003');
select throws_ok($$select public.admin_prepare_card_payment()$$, '42501', null,
  'une contestation ne transforme pas une fermeture à la main en impayé');
select pg_temp.as_server();
select public.stripe_record_dispute('dp_annee_4', 'pi_annee_4', 7900, 'fraudulent', 'won');
select is((select status from public.clubs where id = pg_temp.club('c')), 'suspended',
  'contestation gagnée : le club fermé à la main le reste');

select * from finish();
rollback;
