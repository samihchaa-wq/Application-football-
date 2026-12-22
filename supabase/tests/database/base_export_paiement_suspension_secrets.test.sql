begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Catégorie 7 de la liste du 21/12 : export complet, confirmations orphelines,
-- paiement à 0 €, suspension, secrets du coffre, remboursement en attente.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'a', (public.create_club('Club Base Alpha', 'BASEA', null, null, null, null)).id;
insert into test_clubs
select 'b', (public.create_club('Club Base Bravo', 'BASEB', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.email, jsonb_build_object('first_name', v.first_name, 'last_name', 'Base'),
       jsonb_build_object('club_id', club.id)
from (values
  ('7b000000-0000-0000-0000-00000000000a', 'base-admin@example.invalid', 'Admin', 'a'),
  ('7b000000-0000-0000-0000-0000000000e1', 'base-operator@example.invalid', 'Editeur', 'b')
) as v(id, email, first_name, label)
join test_clubs club on club.label = v.label;
update public.profiles set status = 'active' where id::text like '7b000000-%';
update public.profiles set role = 'admin' where id = '7b000000-0000-0000-0000-00000000000a';
insert into private.platform_operators (user_id) values ('7b000000-0000-0000-0000-0000000000e1');

-- 1. Export : plus aucune table du club oubliée -------------------------------

select set_config('request.jwt.claims',
  '{"sub":"7b000000-0000-0000-0000-00000000000a","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select ok(
  public.admin_export_club_data() ? 'year_ceremony'
  and public.admin_export_club_data() ? 'match_live_sessions'
  and public.admin_export_club_data() ? 'season_player_licenses'
  and public.admin_export_club_data() ? 'profiles',
  'l''export contient la cérémonie, le Live et les licences'
);
select ok(
  not (public.admin_export_club_data() ? 'push_subscriptions')
  and not (public.admin_export_club_data() ? 'calendar_subscriptions'),
  'l''export ne contient ni clés push ni jetons d''agenda'
);
reset role;

-- 2. Confirmations d'e-mail orphelines ----------------------------------------

insert into private.email_confirmations (profile_id, email, token_hash)
values ('7b000000-0000-0000-0000-00000000000a', 'ok@example.invalid', repeat('a', 64));
set local session_replication_role = replica;
insert into private.email_confirmations (profile_id, email, token_hash)
values ('7b000000-0000-0000-0000-0000000000ff', 'orphan@example.invalid', repeat('b', 64));
set local session_replication_role = origin;

select is(private.purge_email_confirmations(), 1,
  'une confirmation dont le profil n''existe plus est purgée');
select is((select count(*)::int from private.email_confirmations where email = 'ok@example.invalid'), 1,
  'celle d''un profil existant reste');

-- 3. Paiement hors ligne à 0 € ------------------------------------------------

select set_config('request.jwt.claims',
  '{"sub":"7b000000-0000-0000-0000-0000000000e1","role":"authenticated","aud":"authenticated"}', true);
do $grant$ declare r record; begin
  for r in select p.oid::regprocedure as sig from pg_proc p
    where (p.pronamespace::regnamespace::text, p.proname) in (('public','platform_record_offline_payment'))
  loop execute format('grant execute on function %s to authenticated', r.sig); end loop;
end $grant$;
set local role authenticated;
select throws_ok(
  $$select public.platform_record_offline_payment((select id from test_clubs where label = 'a'), 0, 'virement')$$,
  '22023', null,
  'un paiement hors ligne à 0 € est refusé'
);
reset role;

-- 4. Suspension --------------------------------------------------------------

-- Club en retard, suspendu la nuit, puis rouvert à la main : pas re-suspendu.
update public.club_subscriptions
set status = 'trialing', trial_ends_at = now() - interval '20 days'
where club_id = (select id from test_clubs where label = 'a');
select is(private.suspend_unpaid_clubs(now()), 1, 'le club en retard est suspendu');

set local role authenticated;
select lives_ok(
  $$select public.platform_set_club_access((select id from test_clubs where label = 'a'), false)$$,
  'l''éditeur rouvre le club à la main'
);
reset role;
select is(private.suspend_unpaid_clubs(now()), 0,
  'un club rouvert à la main n''est pas re-suspendu la nuit suivante');
select is((select status from public.clubs where id = (select id from test_clubs where label = 'a')),
  'active', 'il reste ouvert');

-- Contestation : ouverte puis gagnée sur un club en retard : reste suspendu.
update public.club_subscriptions
set access_reopened_at = null, auto_suspended_at = null
where club_id = (select id from test_clubs where label = 'a');
update public.clubs set status = 'active' where id = (select id from test_clubs where label = 'a');
select is(private.suspend_unpaid_clubs(now()), 1, 'suspendu pour impayé');
select set_config('request.jwt.claims', '{"role":"service_role"}', true);
insert into public.club_payments (club_id, amount_cents, method, received_on, period_end, stripe_payment_intent_id)
select id, 7900, 'virement', current_date, now(), 'pi_base_test'
from test_clubs where label = 'a';
select public.stripe_record_dispute('dp_base_1', 'pi_base_test', 7900, 'fraudulent', 'won');
select is((select status from public.clubs where id = (select id from test_clubs where label = 'a')),
  'suspended', 'une contestation gagnée ne rouvre pas un club suspendu pour impayé');

-- 5. Secrets du coffre -------------------------------------------------------

select vault.create_secret('test-sync', 'sync_as_grinta_token')
where not exists (select 1 from vault.secrets s where s.name = 'sync_as_grinta_token');
select is((select count(*)::int from private.vault_secrets() where name = 'sync_as_grinta_token'), 0,
  'la clé de la copie AS Grinta n''est pas lisible par les fonctions du rôle de cloisonnement');

-- 6. Remboursement en attente ------------------------------------------------

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"7b000000-0000-0000-0000-0000000000e1","role":"authenticated","aud":"authenticated"}', true);
select lives_ok(
  $$select public.platform_note_pending_refund(gen_random_uuid(), 're_base_1', 7900)$$,
  'l''éditeur note un remboursement en attente'
);
reset role;
select is(private.check_pending_refunds(now()), 0, 'pas d''alerte avant 48 h');
select is(private.check_pending_refunds(now() + interval '49 hours'), 1,
  'alerte après 48 h sans confirmation');
select is((select count(*)::int from private.payment_alerts
  where stripe_object_id = 'refund-pending:re_base_1'), 1,
  'l''alerte est enregistrée pour l''éditeur');
select is(private.check_pending_refunds(now() + interval '50 hours'), 0,
  'une seule alerte par remboursement');

select * from finish();
rollback;
