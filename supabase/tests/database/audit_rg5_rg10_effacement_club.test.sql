begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- RG5/RG10 : effacement d'un club vide ou à la demande, alerte Stripe.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
insert into test_clubs
select 'a', (public.create_club('Club Solo Alpha', 'CSA', null, null, null, null)).id;
insert into test_clubs
select 'b', (public.create_club('Club Solo Bravo', 'CSB', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
values
  ('9b000000-0000-0000-0000-00000000000a', 'solo-a@example.invalid', '{"first_name":"Solo","last_name":"A"}',
   jsonb_build_object('club_id', (select id from test_clubs where label = 'a'))),
  ('9b000000-0000-0000-0000-0000000000b1', 'solo-b@example.invalid', '{"first_name":"Solo","last_name":"B"}',
   jsonb_build_object('club_id', (select id from test_clubs where label = 'b')));
update public.profiles set status = 'active' where id::text like '9b000000-%';

update public.club_subscriptions set stripe_customer_id = 'cus_TEST123'
where club_id = (select id from test_clubs where label = 'a');

-- Un club qui a encore un membre ne s'efface pas.
select throws_ok(
  format($$select public.erase_empty_club(%L)$$, (select id from test_clubs where label = 'a')),
  '23514', null, 'un club avec un membre n''est pas effacé');

delete from public.profiles where id = '9b000000-0000-0000-0000-00000000000a';
delete from auth.users where id = '9b000000-0000-0000-0000-00000000000a';

select is(
  public.erase_empty_club((select id from test_clubs where label = 'a')), true,
  'le club vide est effacé');
select is((select count(*)::int from public.clubs where name = 'Club Solo Alpha'), 0, 'le club a disparu');
select is((select count(*)::int from public.clubs where name = 'Club Solo Bravo'), 1, 'le club voisin reste');
select is(
  (select count(*)::int from private.payment_alerts
   where stripe_object_id = 'erase-stripe:' || (select id::text from test_clubs where label = 'a')),
  1, 'une alerte demande de supprimer le client Stripe');

-- Effacement à la demande.
select is(private.erase_club_on_request((select id from test_clubs where label = 'b')), true,
  'effacement à la demande');
select is((select count(*)::int from public.clubs where name = 'Club Solo Bravo'), 0, 'club effacé à la demande');
select is((select count(*)::int from auth.users where id = '9b000000-0000-0000-0000-0000000000b1'), 0,
  'ses comptes aussi');

select * from finish();
rollback;
