begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- SEC-05 : champs internes des paiements fermés à l'API.
select ok(not has_column_privilege('authenticated', 'public.club_payments', 'note', 'SELECT'),
  'un compte connecté ne lit pas la note interne d''un paiement');
select ok(not has_column_privilege('authenticated', 'public.club_payments', 'recorded_by', 'SELECT'),
  'un compte connecté ne lit pas l''auteur de l''écriture');
select ok(not has_column_privilege('authenticated', 'public.club_payments', 'stripe_fee_cents', 'SELECT'),
  'un compte connecté ne lit pas les frais Stripe');
select ok(not has_column_privilege('authenticated', 'public.club_payments', 'stripe_receipt_url', 'SELECT'),
  'un compte connecté ne lit pas le lien du reçu Stripe');
select ok(has_column_privilege('authenticated', 'public.club_payments', 'amount_cents', 'SELECT'),
  'le montant d''un paiement reste lisible');

-- SQL-04 : dernier administrateur actif protégé.
create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
insert into test_clubs
select 'a', (public.create_club('Club Dernier Admin', 'DADMIN', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select u.id, u.email,
  jsonb_build_object('first_name', 'Admin', 'last_name', u.n),
  jsonb_build_object('club_id', c.id)
from test_clubs c,
  (values ('7c000000-0000-0000-0000-000000000001'::uuid, 'dernier-admin-1@example.invalid', 'Un'),
          ('7c000000-0000-0000-0000-000000000002'::uuid, 'dernier-admin-2@example.invalid', 'Deux')) u(id, email, n)
where c.label = 'a';
update public.profiles set status = 'active', role = 'admin'
where id = '7c000000-0000-0000-0000-000000000001';
update public.profiles set status = 'active', role = 'pronostiqueur'
where id = '7c000000-0000-0000-0000-000000000002';

select throws_ok(
  $$update public.profiles set role = 'pronostiqueur' where id = '7c000000-0000-0000-0000-000000000001'$$,
  '23514', 'Un club doit garder au moins un administrateur actif.',
  'le dernier administrateur ne peut pas être rétrogradé');
select throws_ok(
  $$update public.profiles set status = 'archived' where id = '7c000000-0000-0000-0000-000000000001'$$,
  '23514', 'Un club doit garder au moins un administrateur actif.',
  'le dernier administrateur ne peut pas être archivé');
select throws_ok(
  $$delete from public.profiles where id = '7c000000-0000-0000-0000-000000000001'$$,
  '23514', 'Un club doit garder au moins un administrateur actif.',
  'le dernier administrateur ne peut pas être supprimé');

update public.profiles set role = 'admin' where id = '7c000000-0000-0000-0000-000000000002';
select lives_ok(
  $$update public.profiles set role = 'pronostiqueur' where id = '7c000000-0000-0000-0000-000000000001'$$,
  'avec un second administrateur actif, le premier peut être rétrogradé');

-- Deux administrateurs au même instant : chacun voyait l'autre encore en place
-- et le club n'en avait plus. Le départ retient le verrou du club jusqu'à la
-- fin de l'opération ; le suivant attend, relit, et tombe sur le refus ci-après.
select ok(
  exists (
    select 1 from pg_locks l
    where l.pid = pg_backend_pid() and l.locktype = 'advisory' and l.granted
      and l.mode = 'ExclusiveLock' and l.objsubid = 1
      and (l.classid::bigint << 32) | l.objid::bigint = hashtextextended(
        'club_admins:' || (select club_id::text from public.profiles
          where id = '7c000000-0000-0000-0000-000000000001'), 0)
  ),
  'les départs d''administrateurs d''un même club passent un par un');
select throws_ok(
  $$update public.profiles set role = 'pronostiqueur' where id = '7c000000-0000-0000-0000-000000000002'$$,
  '23514', 'Un club doit garder au moins un administrateur actif.',
  'le second devient le dernier : il est protégé à son tour');

select * from finish();
rollback;
