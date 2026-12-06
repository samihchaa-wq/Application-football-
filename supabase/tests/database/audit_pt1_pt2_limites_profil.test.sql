begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into auth.users (id, email) values ('00000000-0000-4000-8000-0000000000a1', 'pt1@example.test');
-- le profil est créé par le déclencheur d'inscription

select throws_ok(
  $$update public.profiles set first_name = repeat('a', 101) where id = '00000000-0000-4000-8000-0000000000a1'$$,
  '23514', null, 'prénom de 101 caractères refusé');
select throws_ok(
  $$update public.profiles set last_name = repeat('a', 101) where id = '00000000-0000-4000-8000-0000000000a1'$$,
  '23514', null, 'nom de 101 caractères refusé');
select throws_ok(
  $$update public.profiles set surnom = repeat('a', 101) where id = '00000000-0000-4000-8000-0000000000a1'$$,
  '23514', null, 'surnom de 101 caractères refusé');
select throws_ok(
  $$update public.profiles set photo_url = 'javascript:alert(1)' where id = '00000000-0000-4000-8000-0000000000a1'$$,
  '23514', null, 'photo javascript: refusée');
select throws_ok(
  $$update public.profiles set photo_url = 'https://evil.example/x.png' where id = '00000000-0000-4000-8000-0000000000a1'$$,
  '23514', null, 'photo externe refusée');
select throws_ok(
  $$update public.profiles set photo_url = repeat('a', 301) where id = '00000000-0000-4000-8000-0000000000a1'$$,
  '23514', null, 'chemin de 301 caractères refusé');
select lives_ok(
  $$update public.profiles set photo_url = '00000000-0000-4000-8000-0000000000a1/photo.jpg', surnom = 'Dédé' where id = '00000000-0000-4000-8000-0000000000a1'$$,
  'chemin relatif et surnom ordinaires acceptés');

select * from finish();
rollback;
