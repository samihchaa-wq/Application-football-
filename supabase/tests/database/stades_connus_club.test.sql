begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'a', id from public.create_club('Club Stades A', null, null, null, null, null);
insert into test_clubs
select 'b', id from public.create_club('Club Stades B', null, null, null, null, null);

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.email, jsonb_build_object('first_name', v.first_name, 'last_name', 'Tests'),
       jsonb_build_object('club_id', club.id)
from (values
  ('5e000000-0000-0000-0000-00000000000a', 'admin-a-stades@example.invalid', 'Admin', 'a'),
  ('5e000000-0000-0000-0000-00000000000c', 'joueur-a-stades@example.invalid', 'Joueur', 'a'),
  ('5e000000-0000-0000-0000-00000000000b', 'admin-b-stades@example.invalid', 'Admin', 'b')
) as v(id, email, first_name, label)
join test_clubs club on club.label = v.label;

update public.profiles
set status = 'active',
    role = case when first_name = 'Admin' then 'admin' else 'pronostiqueur' end
where id::text like '5e000000-%';

create function pg_temp.act_as(p_id text) returns void language sql as $$
  select set_config(
    'request.jwt.claims',
    format('{"sub":"%s","role":"authenticated","aud":"authenticated"}', p_id),
    true
  );
$$;

-- Les adresses par défaut rejoignent la liste toutes seules (en postgres).
insert into public.opponents (club_id, name, stadium_name, address)
select id, 'Les Aigles', 'Stade des Aigles', '12 rue des Sports, Lyon'
from test_clubs where label = 'a';
insert into public.opponents (club_id, name, address)
select id, 'Les Loups', '12 RUE DES SPORTS, LYON'
from test_clubs where label = 'a';
update public.club_settings set home_address = '1 rue du Stade, Toulouse'
where club_id = (select id from test_clubs where label = 'a');

select is(
  (select count(*) from public.club_venues
   where club_id = (select id from test_clubs where label = 'a')),
  2::bigint,
  'terrain du club + un stade d''adversaire ; la même adresse en majuscules ne crée pas de doublon'
);
select is(
  (select name from public.club_venues
   where club_id = (select id from test_clubs where label = 'a')
     and address = '12 rue des Sports, Lyon'),
  'Stade des Aigles',
  'le stade garde le nom du stade de l''adversaire'
);

-- Joueur du club A : lit, n'écrit pas.
select pg_temp.act_as('5e000000-0000-0000-0000-00000000000c');
set local role authenticated;
select is((select count(*) from public.club_venues), 2::bigint,
  'un joueur voit les stades de son club');
select throws_ok(
  $$insert into public.club_venues (name, address) values ('X', 'Y')$$,
  '42501', null,
  'un joueur ne peut pas ajouter un stade'
);
reset role;

-- Admin du club A : ajoute, modifie, supprime ; adresse obligatoire.
select pg_temp.act_as('5e000000-0000-0000-0000-00000000000a');
set local role authenticated;
select lives_ok(
  $$insert into public.club_venues (name, address) values ('Gymnase Nord', '5 avenue Nord, Lyon')$$,
  'l''admin ajoute un stade'
);
select throws_ok(
  $$insert into public.club_venues (name, address) values ('Sans adresse', '')$$,
  '23514', null,
  'l''adresse est obligatoire'
);
select throws_ok(
  $$insert into public.club_venues (name, address) values ('Doublon', '5 AVENUE NORD, LYON')$$,
  '23505', null,
  'la même adresse ne peut pas être enregistrée deux fois'
);
select lives_ok(
  $$update public.club_venues set name = 'Gymnase du Nord' where address = '5 avenue Nord, Lyon'$$,
  'l''admin renomme un stade'
);
select lives_ok(
  $$delete from public.club_venues where address = '5 avenue Nord, Lyon'$$,
  'l''admin supprime un stade'
);
reset role;

select is(
  (select address from public.opponents where name = 'Les Aigles'),
  '12 rue des Sports, Lyon',
  'supprimer ou modifier un stade ne touche pas l''adversaire'
);

-- Cloisonnement : l'admin du club B ne voit rien du club A.
select pg_temp.act_as('5e000000-0000-0000-0000-00000000000b');
set local role authenticated;
select is((select count(*) from public.club_venues), 0::bigint,
  'un autre club ne voit aucun stade du club A');
select throws_ok(
  $$insert into public.club_venues (club_id, name, address)
    select id, 'Intrus', '9 rue Pirate' from public.clubs where name = 'Club Stades A'$$,
  '42501', null,
  'un admin ne peut pas écrire dans la liste d''un autre club'
);
reset role;

select ok(
  not has_table_privilege('anon', 'public.club_venues', 'SELECT'),
  'un visiteur anonyme ne lit pas la liste'
);

select * from finish();
rollback;
