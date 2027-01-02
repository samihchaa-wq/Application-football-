begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Coordonnées de l'éditeur complètes : le paiement par carte est ouvert (PAY-01).
update private.invoice_settings
set seller_name = 'Éditeur Test', seller_address = '1 rue Test, Paris',
    siret = '12345678900012', contact_email = 'editeur@example.invalid';

-- Paiement par carte (Stripe) : montant figé au clic (tarif du club),
-- confirmation réservée au serveur, idempotente, club suspendu qui rouvre,
-- rien à payer quand le tarif est nul.

select ok(
  not has_function_privilege('anon', 'public.admin_prepare_card_payment()', 'EXECUTE'),
  'un visiteur anonyme ne prépare pas de paiement'
);
select ok(
  not has_function_privilege('authenticated', 'public.stripe_record_card_payment(uuid,text,integer,text)', 'EXECUTE'),
  'un compte connecté ne peut pas confirmer un paiement à la place de Stripe'
);
select ok(
  not has_function_privilege('authenticated',
    'private.apply_club_payment(uuid,integer,text,date,text,uuid,text)', 'EXECUTE'),
  'l’enregistrement commun d’un paiement reste interne'
);

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'gratuit', (public.create_club('Club Carte Gratuit', 'CGRA', null, null, null, null)).id;
insert into test_clubs
select 'payeur', (public.create_club('Club Carte Payeur', 'CPAY', null, null, null, null)).id;
insert into test_clubs
select 'autre', (public.create_club('Club Carte Autre', 'CAUT', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.id || '@example.invalid',
  jsonb_build_object('first_name', 'Test', 'last_name', v.label),
  jsonb_build_object('club_id', (select id from test_clubs where label = v.club))
from (values
  ('7a000000-0000-0000-0000-000000000001', 'AdminGratuit', 'gratuit'),
  ('7a000000-0000-0000-0000-000000000002', 'AdminPayeur', 'payeur'),
  ('7a000000-0000-0000-0000-000000000003', 'Membre', 'payeur'),
  ('7a000000-0000-0000-0000-000000000004', 'AdminAutre', 'autre')
) as v(id, label, club);
update public.profiles set status = 'active' where id::text like '7a000000-%';
update public.profiles set role = 'admin'
where id in ('7a000000-0000-0000-0000-000000000001', '7a000000-0000-0000-0000-000000000002',
             '7a000000-0000-0000-0000-000000000004');

create function pg_temp.act_as(p_id text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"%s","role":"authenticated","aud":"authenticated"}', p_id), true);
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '{"role":"service_role"}', true);
$$;
create temporary table checkouts (label text primary key, payload jsonb) on commit drop;
grant all on checkouts to authenticated, service_role;

-- Un simple membre ne prépare rien.
select pg_temp.act_as('7a000000-0000-0000-0000-000000000003');
set local role authenticated;
select throws_ok($$select public.admin_prepare_card_payment()$$, '42501', null,
  'un simple membre ne peut pas payer pour le club');
reset role;

-- L'admin du club payeur : montant = tarif du club, figé au clic.
select pg_temp.act_as('7a000000-0000-0000-0000-000000000002');
set local role authenticated;
insert into checkouts select 'payeur', public.admin_prepare_card_payment();
reset role;
select is((select (payload ->> 'amount_cents')::int from checkouts where label = 'payeur'), 7900,
  'le club paie 79 € par carte');

-- Un appui répété ne crée pas un second paiement à régler.
select pg_temp.act_as('7a000000-0000-0000-0000-000000000002');
set local role authenticated;
select is(
  (public.admin_prepare_card_payment() ->> 'checkout_id'),
  (select payload ->> 'checkout_id' from checkouts where label = 'payeur'),
  'un second appui réutilise le paiement en attente'
);
reset role;
select is(
  (select count(*)::int from private.card_checkouts
   where club_id = (select id from test_clubs where label = 'payeur')),
  1, 'un seul paiement en attente par club'
);
select ok(
  (select payload ? 'created_at_epoch' from checkouts where label = 'payeur'),
  'l’heure de création est fournie pour l’expiration de la page'
);

select is(
  (select (payload ->> 'expires_at_epoch')::bigint - (payload ->> 'created_at_epoch')::bigint
   from checkouts where label = 'payeur'), 1920::bigint,
  'la durée est fournie à la page de paiement'
);
select is(public.admin_get_club_subscription() ->> 'last_paid_checkout_id', null::text,
  'une préparation seule ne confirme rien');

-- Déplacer uniquement les horodatages des fixtures de cette transaction.
update private.card_checkouts set created_at = clock_timestamp() - interval '31 minutes'
where id = (select (payload ->> 'checkout_id')::uuid from checkouts where label = 'payeur');
select is(public.admin_prepare_card_payment() ->> 'checkout_id',
  (select payload ->> 'checkout_id' from checkouts where label = 'payeur'),
  'une page encore valable conserve sa référence');
update public.club_subscriptions set base_price_cents = 8400
where club_id = (select id from test_clubs where label = 'payeur');
select throws_ok($$select public.admin_prepare_card_payment()$$, '22023', null,
  'un nouveau tarif attend la fin de la page en cours');
update public.club_subscriptions set base_price_cents = 7900
where club_id = (select id from test_clubs where label = 'payeur');
-- À l'ouverture de la transaction, cette page était encore valable.
-- Elle expire pendant la transaction, comme lors d'une attente de verrou.
update private.card_checkouts set created_at = clock_timestamp() - interval '32 minutes'
where id = (select (payload ->> 'checkout_id')::uuid from checkouts where label = 'payeur');
update checkouts set label = 'expire' where label = 'payeur';
insert into checkouts select 'payeur', public.admin_prepare_card_payment();
select isnt((select payload ->> 'checkout_id' from checkouts where label = 'payeur'),
  (select payload ->> 'checkout_id' from checkouts where label = 'expire'),
  'la page expirée pendant la transaction est remplacée');
select ok(
  (select created_at > now() from private.card_checkouts
   where id = (select (payload ->> 'checkout_id')::uuid from checkouts where label = 'payeur')),
  'la nouvelle page est datée après l’attente et conserve sa durée complète'
);

-- Un autre admin connecté ne peut pas confirmer ; le serveur oui.
select pg_temp.act_as('7a000000-0000-0000-0000-000000000004');
select throws_ok(
  format($$select public.stripe_record_card_payment(%L, 'cs_test_x', 7900, 'eur')$$,
         (select payload ->> 'checkout_id' from checkouts where label = 'payeur')),
  '42501', null, 'seul le serveur confirme un paiement'
);

select pg_temp.as_server();
select throws_ok(
  format($$select public.stripe_record_card_payment(%L, 'cs_test_1', 100, 'eur')$$,
         (select payload ->> 'checkout_id' from checkouts where label = 'payeur')),
  '22023', null, 'un montant différent du montant figé est refusé'
);
select is(
  (public.stripe_record_card_payment(
     (select (payload ->> 'checkout_id')::uuid from checkouts where label = 'payeur'),
     'cs_test_1', 7900, 'EUR') ->> 'already_recorded'),
  'false', 'le paiement confirmé par Stripe est enregistré'
);
select is(
  (public.stripe_record_card_payment(
     (select (payload ->> 'checkout_id')::uuid from checkouts where label = 'payeur'),
     'cs_test_1', 7900, 'eur') ->> 'already_recorded'),
  'true', 'une confirmation reçue deux fois ne crée pas un second paiement'
);
select is(
  (select count(*)::int from public.club_payments
   where club_id = (select id from test_clubs where label = 'payeur') and method = 'carte'),
  1, 'un seul paiement par carte noté'
);
select is(
  (select status from public.club_subscriptions where club_id = (select id from test_clubs where label = 'payeur')),
  'active', 'l’abonnement du club est actif'
);
select is(private.club_amount_due_cents((select id from test_clubs where label = 'payeur')), 7900,
  'le montant dû reste le tarif du club');
select is(
  (select count(*)::int from public.club_invoices
   where club_id = (select id from test_clubs where label = 'payeur') and payment_method = 'carte'),
  1, 'une facture (émise ou en attente) suit le paiement par carte'
);

select pg_temp.act_as('7a000000-0000-0000-0000-000000000002');
set local role authenticated;
select is(public.admin_get_club_subscription() ->> 'last_paid_checkout_id',
  (select payload ->> 'checkout_id' from checkouts where label = 'payeur'),
  'le club retrouve sa référence confirmée');
reset role;
select pg_temp.act_as('7a000000-0000-0000-0000-000000000004');
set local role authenticated;
select is(public.admin_get_club_subscription() ->> 'last_paid_checkout_id', null::text,
  'un autre club ne reçoit pas cette référence');
reset role;

-- Club suspendu pour impayé : son admin peut payer pour rouvrir.
update public.club_subscriptions
set auto_suspended_at = now(), status = 'trialing', trial_ends_at = now() - interval '20 days'
where club_id = (select id from test_clubs where label = 'autre');
update public.clubs set status = 'suspended' where id = (select id from test_clubs where label = 'autre');

select pg_temp.act_as('7a000000-0000-0000-0000-000000000004');
set local role authenticated;
insert into checkouts select 'autre', public.admin_prepare_card_payment();
reset role;
select is((select (payload ->> 'amount_cents')::int from checkouts where label = 'autre'), 7900,
  'l’admin d’un club suspendu pour impayé peut payer');
select pg_temp.as_server();
select is(
  (public.stripe_record_card_payment(
     (select (payload ->> 'checkout_id')::uuid from checkouts where label = 'autre'),
     'cs_test_3', 7900, 'eur') ->> 'reopened'),
  'true', 'le paiement par carte rouvre le club'
);
select is((select status from public.clubs where id = (select id from test_clubs where label = 'autre')),
  'active', 'le club est de nouveau actif');

-- Tarif nul : rien à payer par carte.
update public.club_subscriptions set base_price_cents = 0
where club_id = (select id from test_clubs where label = 'gratuit');
select pg_temp.act_as('7a000000-0000-0000-0000-000000000001');
set local role authenticated;
select throws_ok($$select public.admin_prepare_card_payment()$$, '22023', null,
  'rien à payer : pas de paiement par carte');
reset role;

-- PAY-01 : sans SIRET de l'éditeur, le paiement par carte reste fermé.
update private.invoice_settings set siret = '';
select pg_temp.act_as('7a000000-0000-0000-0000-000000000004');
set local role authenticated;
select throws_ok($$select public.admin_prepare_card_payment()$$, '22023', null,
  'sans SIRET de l''éditeur, pas de paiement par carte');
reset role;

-- Le paiement noté à la main refuse la carte.
select ok(
  not exists (select 1 from public.club_payments where method = 'carte' and stripe_checkout_session_id is null),
  'tout paiement par carte porte son identifiant Stripe'
);

select * from finish();
rollback;
