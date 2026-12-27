begin;

set local search_path = public, extensions, pg_catalog;
select plan(6);

-- La politique de confidentialité dit que l'appli compte les jours où chacun
-- l'ouvre, et que « Télécharger mes données » donne tout ce qui le concerne :
-- ces jours et l'avatar doivent donc y être, et partir avec le compte.
create temporary table test_club (id uuid not null) on commit drop;
insert into test_club
select (public.create_club('Club Ouvertures', 'OUVRE', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.id || '@example.invalid',
  jsonb_build_object('first_name', 'Membre', 'last_name', v.nom),
  jsonb_build_object('club_id', (select id from test_club))
from (values
  ('6d000000-0000-0000-0000-00000000000a', 'A'),
  ('6d000000-0000-0000-0000-00000000000b', 'B')
) as v(id, nom);
update public.profiles set status = 'active' where id::text like '6d000000-%';

insert into private.profile_daily_visits (club_id, profile_id, day)
select (select id from test_club), v.profil::uuid, v.jour::date
from (values
  ('6d000000-0000-0000-0000-00000000000a', '2096-03-09'),
  ('6d000000-0000-0000-0000-00000000000a', '2096-03-02'),
  ('6d000000-0000-0000-0000-00000000000b', '2096-03-05')
) as v(profil, jour);
insert into public.profile_avatars (club_id, profile_id, skin, haircut, hair_color, beard)
select id, '6d000000-0000-0000-0000-00000000000a', 3, 5, 2, 1 from test_club;

select set_config('request.jwt.claims',
  '{"sub":"6d000000-0000-0000-0000-00000000000a","role":"authenticated","aud":"authenticated"}', true)
is not null;
set local role authenticated;
select is(
  public.export_my_data() -> 'app_opening_days',
  '["2096-03-02", "2096-03-09"]'::jsonb,
  'l’export donne ses jours d’ouverture, dans l’ordre, et seulement les siens'
);
select is(
  public.export_my_data() -> 'profile_avatars' -> 0 ->> 'haircut', '5',
  'l’export donne son avatar'
);
select ok(
  public.export_my_data() ? 'notification_history',
  'le reste de l’export est toujours là'
);
reset role;

select set_config('request.jwt.claims',
  '{"sub":"6d000000-0000-0000-0000-00000000000b","role":"authenticated","aud":"authenticated"}', true)
is not null;
set local role authenticated;
select is(
  public.export_my_data() -> 'app_opening_days', '["2096-03-05"]'::jsonb,
  'un autre membre du club n’a que les siens'
);
reset role;
select set_config('request.jwt.claims', '', true) is not null;

delete from auth.users where id = '6d000000-0000-0000-0000-00000000000a';
select is(
  (select count(*)::int from private.profile_daily_visits
   where profile_id = '6d000000-0000-0000-0000-00000000000a'),
  0, 'les jours d’ouverture partent avec le compte'
);
select is(
  (select count(*)::int from public.profile_avatars
   where profile_id = '6d000000-0000-0000-0000-00000000000a'),
  0, 'l’avatar part avec le compte'
);

select * from finish();
rollback;
