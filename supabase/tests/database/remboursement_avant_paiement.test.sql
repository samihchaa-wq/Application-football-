begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Tous les appels concernent un club jetable. Les deux administrateurs
-- demandent une session avant la première confirmation.
update private.invoice_settings
set seller_name = 'Éditeur Test', seller_address = '1 rue Test, Paris',
    siret = '12345678900012', contact_email = 'editeur@example.invalid';

create temporary table club on commit drop as
select (public.create_club('Club Chronologie', 'CHRO', null, null, null, null)).id;
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select uid::uuid, uid || '@example.invalid',
       jsonb_build_object('first_name', 'Test', 'last_name', nom),
       jsonb_build_object('club_id', club.id)
from club cross join (values
  ('7d220000-0000-0000-0000-000000000001', 'Un'),
  ('7d220000-0000-0000-0000-000000000002', 'Deux')
) as admins(uid, nom);
update public.profiles set status = 'active', role = 'admin' where id::text like '7d220000-%';
update public.club_subscriptions set status = 'active', current_period_end = now() + interval '10 days'
where club_id = (select id from club);

select set_config('request.jwt.claims',
  '{"sub":"7d220000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
select public.admin_set_club_contact('Camille Dupont', null, null,
  '12 rue du Stade, 31650 Auzielle', null, null);
create temporary table achat on commit drop as
select (public.admin_prepare_card_payment() ->> 'checkout_id')::uuid as id;
select set_config('request.jwt.claims',
  '{"sub":"7d220000-0000-0000-0000-000000000002","role":"authenticated","aud":"authenticated"}', true);
select is(public.admin_prepare_card_payment() ->> 'checkout_id', (select id::text from achat),
          'les deux administrateurs retrouvent la même opération');

select set_config('request.jwt.claims', '{"role":"service_role"}', true);
select is(public.stripe_record_refund('pi_ordre', 're_part', 2000, 'Partiel') ->> 'matched',
          'false', 'sans référence du paiement, le remboursement reste à rapprocher');
select is((select count(*) from private.club_refunds where stripe_refund_id = 're_part'),
          0::bigint, 'aucun avoir prématuré');
select public.stripe_record_card_payment((select id from achat), 'cs_ordre', 7900, 'eur');
select public.stripe_attach_card_details('cs_ordre', 'pi_ordre', 125, null);
select is(public.stripe_record_card_payment((select id from achat), 'cs_ordre', 7900, 'eur')
          ->> 'already_recorded', 'true', 'la confirmation répétée est reconnue');
select is((select count(*) from public.club_invoices
           where club_id = (select id from club) and status = 'issued'),
          1::bigint, 'une seule facture émise');

select is(public.stripe_record_refund('pi_ordre', 're_part', 2000, 'Partiel') ->> 'already_recorded',
          'false', 'la nouvelle livraison enregistre les 20 euros');
select is(public.stripe_record_refund('pi_ordre', 're_part', 2000, 'Partiel') ->> 'already_recorded',
          'true', 'une répétition ne recrée pas le remboursement');
select is((select current_period_end from public.club_subscriptions where club_id = (select id from club)),
          now() + interval '10 days' + interval '1 year', 'l’année payée reste après un remboursement partiel');
select public.stripe_record_refund('pi_ordre', 're_solde', 5900, 'Solde');
select public.stripe_record_refund('pi_ordre', 're_solde', 5900, 'Solde');
select is((select refunded_cents from public.club_payments where stripe_checkout_session_id = 'cs_ordre'),
          7900, '20 et 59 euros, comptés chacun une fois');
select is((select count(distinct r.credit_note_number) from private.club_refunds r
           join public.club_invoices i on i.id = r.invoice_id and i.number = r.invoice_number
           where i.club_id = (select id from club)),
          2::bigint, 'deux avoirs distincts rattachés à la même facture');
select is((select current_period_end from public.club_subscriptions where club_id = (select id from club)),
          now() + interval '10 days', 'le remboursement intégral retire exactement une année');
select * from finish();
rollback;
