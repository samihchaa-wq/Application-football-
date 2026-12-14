begin;

-- Fonction retirée aux comptes connectés par la migration 20261125000000 :
-- ce test s'en sert, le droit est rendu le temps du test (annulé à la fin).
grant execute on function public.staff_revoke_badge(uuid, text) to authenticated;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Texte, seuil, attribution et retrait de badge : un admin n'agit que sur les
-- badges et les joueurs de son propre club.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'a', (public.create_club('Club Scope A', 'SCPA', '#112233', '#FFFFFF', 'Europe/Paris', null)).id;
insert into test_clubs
select 'b', (public.create_club('Club Scope B', 'SCPB', '#332211', '#000000', 'Europe/Paris', null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select '4d000000-0000-0000-0000-00000000000a', 'scope-admin-a@example.invalid',
  jsonb_build_object('first_name', 'Ada', 'last_name', 'Scope'),
  jsonb_build_object('club_id', id) from test_clubs where label = 'a';
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select '4d000000-0000-0000-0000-0000000000a1', 'scope-joueur-a@example.invalid',
  jsonb_build_object('first_name', 'Jo', 'last_name', 'ScopeA'),
  jsonb_build_object('club_id', id) from test_clubs where label = 'a';
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select '4d000000-0000-0000-0000-0000000000b1', 'scope-joueur-b@example.invalid',
  jsonb_build_object('first_name', 'Jo', 'last_name', 'ScopeB'),
  jsonb_build_object('club_id', id) from test_clubs where label = 'b';
update public.profiles set role = 'admin', status = 'active'
where id = '4d000000-0000-0000-0000-00000000000a';
update public.profiles set status = 'active'
where id in ('4d000000-0000-0000-0000-0000000000a1', '4d000000-0000-0000-0000-0000000000b1');

-- Un badge déjà attribué au joueur du club B.
insert into public.profile_badges (profile_id, badge_id, source)
select '4d000000-0000-0000-0000-0000000000b1', id, 'manual'
from public.badges
where code = 'goals__50' and club_id = (select id from test_clubs where label = 'b');

select set_config('request.jwt.claims',
  '{"sub":"4d000000-0000-0000-0000-00000000000a","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;

select is(public.staff_update_badge_text('goals__50', 'Nom du club A', 'Texte A'), true,
  'l’admin A change le texte d’un badge de son club');
select is(public.staff_update_badge_threshold('goals__50', 40) ->> 'threshold', '40',
  'l’admin A change le seuil d’un badge de son club');
select is(public.staff_award_badge('4d000000-0000-0000-0000-0000000000a1', 'goals__50'), true,
  'l’admin A attribue un badge à un joueur de son club');
select throws_ok(
  $$select public.staff_award_badge('4d000000-0000-0000-0000-0000000000b1', 'goals__75')$$,
  '22023', null, 'l’admin A ne peut pas attribuer un badge à un joueur du club B');
select is(public.staff_revoke_badge('4d000000-0000-0000-0000-0000000000b1', 'goals__50'), true,
  'le retrait visant un joueur du club B ne plante pas');
reset role;

select is(
  (select name from public.badges
   where code = 'goals__50' and club_id = (select id from test_clubs where label = 'a')),
  'Nom du club A', 'le texte du club A est modifié');
select isnt(
  (select name from public.badges
   where code = 'goals__50' and club_id = (select id from test_clubs where label = 'b')),
  'Nom du club A', 'le texte du club B n’a pas bougé');
select is(
  (select threshold from public.badges
   where code = 'goals__50' and club_id = (select id from test_clubs where label = 'a')),
  40, 'le seuil du club A est modifié');
select is(
  (select threshold from public.badges
   where code = 'goals__50' and club_id = (select id from test_clubs where label = 'b')),
  50, 'le seuil du club B n’a pas bougé');
select is(
  (select count(*) from public.profile_badges pb
   join public.badges b on b.id = pb.badge_id
   where pb.profile_id = '4d000000-0000-0000-0000-0000000000b1' and b.code = 'goals__50'),
  1::bigint, 'le badge du joueur B n’est pas retiré par l’admin A');
select is(
  (select count(*) from public.profile_badges pb
   join public.badges b on b.id = pb.badge_id
   where pb.profile_id = '4d000000-0000-0000-0000-0000000000a1' and b.code = 'goals__50'),
  1::bigint, 'le joueur A a reçu son badge');

select * from finish();
rollback;
