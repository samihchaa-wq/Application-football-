begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Un administrateur ne change l'image d'un badge que dans son propre club.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'a', (public.create_club('Club Image A', 'IMGA', '#112233', '#FFFFFF', 'Europe/Paris', null)).id;
insert into test_clubs
select 'b', (public.create_club('Club Image B', 'IMGB', '#332211', '#000000', 'Europe/Paris', null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select '4f000000-0000-0000-0000-00000000000a', 'image-admin-a@example.invalid',
  jsonb_build_object('first_name', 'Ada', 'last_name', 'Image'),
  jsonb_build_object('club_id', id) from test_clubs where label = 'a';
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select '4f000000-0000-0000-0000-00000000000b', 'image-admin-b@example.invalid',
  jsonb_build_object('first_name', 'Bob', 'last_name', 'Image'),
  jsonb_build_object('club_id', id) from test_clubs where label = 'b';
update public.profiles set role = 'admin', status = 'active'
where id in ('4f000000-0000-0000-0000-00000000000a', '4f000000-0000-0000-0000-00000000000b');

-- Hôte d'image autorisé pour ce test (annulé à la fin).
insert into private.allowed_storage_hosts (host) values ('image-test.example.invalid')
on conflict do nothing;

select set_config('request.jwt.claims',
  '{"sub":"4f000000-0000-0000-0000-00000000000a","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select is(
  public.staff_update_badge_image('goals__50',
    'https://image-test.example.invalid/storage/v1/object/public/badge-images/a.png'),
  true, 'l’admin A change l’image d’un badge de son club');
reset role;

select is(
  (select image_url from public.badges
   where code = 'goals__50' and club_id = (select id from test_clubs where label = 'a')),
  'https://image-test.example.invalid/storage/v1/object/public/badge-images/a.png',
  'le badge du club A a la nouvelle image');
select isnt(
  (select image_url from public.badges
   where code = 'goals__50' and club_id = (select id from test_clubs where label = 'b')),
  'https://image-test.example.invalid/storage/v1/object/public/badge-images/a.png',
  'le badge du club B n’a pas bougé');

-- Un code absent du club de l'admin reste refusé.
select set_config('request.jwt.claims',
  '{"sub":"4f000000-0000-0000-0000-00000000000a","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select throws_ok(
  $$select public.staff_update_badge_image('code_inexistant',
    'https://image-test.example.invalid/storage/v1/object/public/badge-images/x.png')$$,
  'PT404', null, 'un badge inexistant dans le club est refusé');
reset role;

select * from finish();
rollback;
