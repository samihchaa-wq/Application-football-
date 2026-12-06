begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();
set local pf.skip_last_admin_guard = 'on';

-- Audit NE2/NE4 : e-mails de facturation vers adresses confirmées seulement ;
-- un club n'est effacé que s'il a été prévenu.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
insert into test_clubs select 'a', (public.create_club('Club NE Alpha', 'NEA', null, null, null, null)).id;
insert into test_clubs select 'b', (public.create_club('Club NE Bravo', 'NEB', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.id || '@example.invalid',
  jsonb_build_object('first_name', 'Test', 'last_name', v.label),
  jsonb_build_object('club_id', (select id from test_clubs where label = v.club))
from (values
  ('ae000000-0000-0000-0000-000000000001', 'Confirme', 'a'),
  ('ae000000-0000-0000-0000-000000000002', 'Attente', 'a'),
  ('ae000000-0000-0000-0000-000000000003', 'Attentebis', 'b')
) as v(id, label, club);
update public.profiles set status = 'active', role = 'admin' where id::text like 'ae000000-%';
update public.profiles set contact_email = 'ok@club.test', contact_email_confirmed_at = now()
where id = 'ae000000-0000-0000-0000-000000000001';
update public.profiles set pending_contact_email = 'attente@club.test'
where id in ('ae000000-0000-0000-0000-000000000002', 'ae000000-0000-0000-0000-000000000003');

select is(private.club_admin_billing_emails((select id from test_clubs where label = 'a')),
  array['ok@club.test'], 'seule l''adresse confirmée reçoit les e-mails de facturation');
select is(private.club_admin_billing_emails((select id from test_clubs where label = 'b')),
  '{}'::text[], 'une adresse seulement « en attente » ne reçoit rien');

-- Effacement : club B impayé depuis plus de 3 ans.
update public.club_subscriptions set auto_suspended_at = now() - interval '4 years'
where club_id in (select id from test_clubs);
update public.clubs set status = 'suspended' where id in (select id from test_clubs);

select is(private.purge_expired_clubs(), 0, 'aucun club non prévenu n''est effacé');

-- Avertissement envoyé il y a 2 jours seulement : trop tôt.
insert into private.club_purge_warnings (club_id, purge_at, recipients, sent_at, delivered_at)
select id, now(), 1, now() - interval '2 days', now() - interval '2 days'
from test_clubs where label = 'a';
select is(private.purge_expired_clubs(), 0, 'prévenu depuis 2 jours : pas encore effacé');

-- Avertissement jamais confirmé livré : pas effacé.
update private.club_purge_warnings set delivered_at = null, sent_at = now() - interval '9 days';
select is(private.purge_expired_clubs(), 0, 'avertissement non confirmé livré : pas effacé');

-- Livré depuis 8 jours : effacé (et seulement ce club).
update private.club_purge_warnings
set delivered_at = now() - interval '8 days';
select is(private.purge_expired_clubs(), 1, 'club prévenu depuis 8 jours : effacé');
select is((select count(*)::int from public.clubs where name = 'Club NE Bravo'), 1,
  'le club jamais prévenu est conservé');

-- Aucun destinataire : la ligne est oubliée pour être réévaluée.
insert into private.club_purge_warnings (club_id, purge_at, recipients, sent_at)
select id, now(), 0, now() from test_clubs where label = 'b';
select private.check_billing_mail_deliveries(now());
select is((select count(*)::int from private.club_purge_warnings
           where club_id = (select id from test_clubs where label = 'b')), 0,
  'un avertissement sans destinataire est réévalué au passage suivant');

select ok(exists (select 1 from cron.job where jobname = 'billing-mail-delivery-check'),
  'la relecture des envois est planifiée');

select * from finish();
rollback;
