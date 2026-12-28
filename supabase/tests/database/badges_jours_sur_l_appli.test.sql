begin;


-- Ces essais partent de l'ancien design, où ces réglages comptent encore.
alter table public.clubs alter column nouveau_design set default false;
update public.clubs set nouveau_design = false where nouveau_design;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Quatre badges pour 10, 20, 50 et 100 jours où un membre a ouvert l'appli.
-- Ils parlent de l'avatar qui jongle sur l'accueil du nouveau design : un club
-- resté sur l'ancien ne les voit pas.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'neuf', (public.create_club('Club Jours Neuf', 'JRNEUF', null, null, null, null)).id;
insert into test_clubs
select 'ancien', (public.create_club('Club Jours Ancien', 'JRANCIEN', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.id || '@example.invalid',
  jsonb_build_object('first_name', 'Test', 'last_name', v.label),
  jsonb_build_object('club_id', (select id from test_clubs where label = v.club))
from (values
  ('7e000000-0000-0000-0000-000000000001', 'Neuf jours', 'neuf'),
  ('7e000000-0000-0000-0000-000000000002', 'Vingt-trois jours', 'neuf'),
  ('7e000000-0000-0000-0000-000000000003', 'Admin', 'neuf'),
  ('7e000000-0000-0000-0000-000000000004', 'Ancien', 'ancien'),
  ('7e000000-0000-0000-0000-000000000005', 'Jours d''avant', 'neuf')
) as v(id, label, club);
update public.profiles set status = 'active' where id::text like '7e000000-%';
update public.profiles set role = 'admin' where id = '7e000000-0000-0000-0000-000000000003';

insert into private.profile_daily_visits (club_id, profile_id, day)
select profile.club_id, profile.id, (now() at time zone 'Europe/Paris')::date - n
from (values
  ('7e000000-0000-0000-0000-000000000001'::uuid, 9),
  ('7e000000-0000-0000-0000-000000000002'::uuid, 23),
  ('7e000000-0000-0000-0000-000000000004'::uuid, 60)
) as v(id, jours)
join public.profiles profile on profile.id = v.id
cross join lateral generate_series(1, v.jours) n;

-- Les jours notés avant la mise en ligne de la refonte ne comptent pas : lui en a
-- quarante, puis neuf depuis.
select col_not_null('private', 'profile_daily_visits', 'counts_for_badges', 'un jour compte ou ne compte pas');
select col_default_is('private', 'profile_daily_visits', 'counts_for_badges', 'true', 'un nouveau jour compte');
insert into private.profile_daily_visits (club_id, profile_id, day, counts_for_badges)
select profile.club_id, profile.id, (now() at time zone 'Europe/Paris')::date - n, n < 10
from public.profiles profile
cross join lateral generate_series(1, 49) n
where profile.id = '7e000000-0000-0000-0000-000000000005';

-- Créer un club place la transaction dans ce club : on en ressort.
select set_config('app.club_id', '', true);

create function pg_temp.deviens(p_id text) returns void language sql as $f$
  select set_config('request.jwt.claims', case when p_id is null then '' else
    json_build_object('sub', p_id, 'role', 'authenticated', 'aud', 'authenticated')::text end, true);
$f$;

-- Les badges « jours » d'un membre, du plus petit au plus grand.
create function pg_temp.gagnes(p_id text) returns integer[] language sql as $f$
  select coalesce(array_agg(badge.threshold order by badge.threshold), '{}')
  from public.profile_badges owned
  join public.badges badge on badge.id = owned.badge_id
  where owned.profile_id = p_id::uuid and badge.metric = 'app_days';
$f$;

create function pg_temp.annonces(p_id text) returns bigint language sql as $f$
  select count(*)
  from private.badge_unlock_push_queue queue
  join public.badges badge on badge.id = queue.badge_id
  where queue.profile_id = p_id::uuid and badge.metric = 'app_days';
$f$;

-- L'ancien design : rien.
select is(
  (select count(*) from public.badges badge join test_clubs club on club.id = badge.club_id
   where badge.metric = 'app_days'),
  0::bigint,
  'un club neuf garde l''ancien design : il n''a pas ces badges'
);
select pg_temp.deviens('7e000000-0000-0000-0000-000000000004');
set local role authenticated;
select lives_ok($$ select public.log_app_visit() $$, 'dans l''ancien design, ouvrir l''appli compte toujours');
reset role;
select pg_temp.deviens(null);
select is(
  pg_temp.gagnes('7e000000-0000-0000-0000-000000000004'), '{}'::integer[],
  'et ne donne aucun badge, même après soixante et un jours'
);

-- On allume le nouveau design d'un club.
select lives_ok(
  $$ update public.clubs set nouveau_design = true
     where id = (select id from test_clubs where label = 'neuf') $$,
  'on allume le nouveau design'
);
select is(
  (select jsonb_agg(jsonb_build_array(badge.threshold, badge.name, badge.description, badge.color, badge.has_star)
     order by badge.sort_order)
   from public.badges badge
   where badge.metric = 'app_days' and badge.club_id = (select id from test_clubs where label = 'neuf')),
  jsonb_build_array(
    jsonb_build_array(10, 'Apprenti jongleur', 'Ouvrir l’appli 10 jours différents. Ton avatar ne fait plus tomber le ballon.', '#4FA9E8', false),
    jsonb_build_array(20, 'Jongleur', 'Ouvrir l’appli 20 jours différents. Ton avatar jongle aussi de la tête et de la cuisse.', '#1E3A8A', false),
    jsonb_build_array(50, 'Technicien', 'Ouvrir l’appli 50 jours différents. Ton avatar jongle aussi du talon et de l’épaule.', '#7C3AED', false),
    jsonb_build_array(100, 'Magicien du ballon', 'Ouvrir l’appli 100 jours différents. Ton avatar apprend le contrôle de la nuque et le tour du monde.', '#1C1C24', true)
  ),
  'les quatre badges de la maquette arrivent, dans l''ordre'
);
select is(
  (select array_agg(distinct (badge.emoji, badge.family, badge.kind, badge.category, badge.auto, badge.standalone, badge.secret)::text)
   from public.badges badge
   where badge.metric = 'app_days' and badge.club_id = (select id from test_clubs where label = 'neuf')),
  array['(🤹,joueur,tier,joueur_all_time,t,f,f)'],
  'ils se gagnent tout seuls, comme les badges de carrière'
);
select cmp_ok(
  (select max(badge.sort_order) from public.badges badge
   where badge.metric = 'app_days' and badge.club_id = (select id from test_clubs where label = 'neuf')),
  '<',
  (select min(badge.sort_order) from public.badges badge
   where badge.metric is distinct from 'app_days' and badge.club_id = (select id from test_clubs where label = 'neuf')),
  'et passent devant les autres dans « En progression »'
);
select is(
  (select count(*) from public.badges
   where metric = 'app_days' and club_id = (select id from test_clubs where label = 'ancien')),
  0::bigint,
  'l''autre club ne les reçoit pas'
);

-- Les jours déjà comptés donnent tout de suite leurs badges, sans annonce.
select is(
  pg_temp.gagnes('7e000000-0000-0000-0000-000000000002'), '{10,20}'::integer[],
  'vingt-trois jours : les deux premiers badges'
);
select is(
  pg_temp.gagnes('7e000000-0000-0000-0000-000000000001'), '{}'::integer[],
  'neuf jours : pas encore'
);
select is(
  pg_temp.annonces('7e000000-0000-0000-0000-000000000002'), 0::bigint,
  'le rattrapage n''envoie pas de notification'
);
select is(
  pg_temp.gagnes('7e000000-0000-0000-0000-000000000005'), '{}'::integer[],
  'quarante jours avant la mise en ligne et neuf depuis : aucun badge'
);
select is(
  coalesce(current_setting('app.club_id', true), ''), '',
  'allumer un club ne laisse pas la suite de la transaction dans ce club'
);

-- Le dixième jour.
select pg_temp.deviens('7e000000-0000-0000-0000-000000000001');
set local role authenticated;
select lives_ok($$ select public.log_app_visit() $$, 'il ouvre l''appli');
select lives_ok($$ select public.log_app_visit() $$, 'puis encore le même jour');
select results_eq(
  $$ select current_value, display_value
     from public.profile_badge_display_metrics('7e000000-0000-0000-0000-000000000001')
     where metric = 'app_days' $$,
  $$ values (10, 10) $$,
  'son armoire compte dix jours'
);
reset role;
select pg_temp.deviens(null);
select is(
  pg_temp.gagnes('7e000000-0000-0000-0000-000000000001'), '{10}'::integer[],
  'le badge arrive le dixième jour'
);
select is(
  pg_temp.annonces('7e000000-0000-0000-0000-000000000001'), 1::bigint,
  'avec la notification habituelle, une seule fois'
);

-- Le compte part bien de zéro : son dixième jour depuis la mise en ligne, pas le
-- cinquantième en tout.
select pg_temp.deviens('7e000000-0000-0000-0000-000000000005');
set local role authenticated;
select results_eq(
  $$ select current_value, display_value
     from public.profile_badge_display_metrics('7e000000-0000-0000-0000-000000000005')
     where metric = 'app_days' $$,
  $$ values (9, 9) $$,
  'son armoire ne montre que les jours depuis la mise en ligne'
);
select lives_ok($$ select public.log_app_visit() $$, 'il ouvre l''appli un jour de plus');
reset role;
select pg_temp.deviens(null);
select is(
  pg_temp.gagnes('7e000000-0000-0000-0000-000000000005'), '{10}'::integer[],
  'le premier badge arrive au dixième jour depuis la mise en ligne'
);

-- Le nombre exact de jours reste à lui : les autres ne voient que le palier du
-- badge qu'il porte à côté de son nom.
select pg_temp.deviens('7e000000-0000-0000-0000-000000000002');
set local role authenticated;
select lives_ok($$ select public.set_badge_featured('app_days__20', true) $$, 'il porte son badge');
select results_eq(
  $$ select current_value, display_value
     from public.profile_badge_display_metrics('7e000000-0000-0000-0000-000000000002')
     where metric = 'app_days' $$,
  $$ values (23, 23) $$,
  'lui voit ses vingt-trois jours'
);
reset role;
select pg_temp.deviens('7e000000-0000-0000-0000-000000000001');
set local role authenticated;
select results_eq(
  $$ select code, display_value from public.featured_badges()
     where profile_id = '7e000000-0000-0000-0000-000000000002' $$,
  $$ values ('app_days__20', 20) $$,
  'un coéquipier voit vingt à côté de son nom, pas vingt-trois'
);
reset role;
select pg_temp.deviens('7e000000-0000-0000-0000-000000000003');
set local role authenticated;
select results_eq(
  $$ select count(*) filter (where metric = 'app_days'), count(*) filter (where metric = 'goals')
     from public.profile_badge_display_metrics('7e000000-0000-0000-0000-000000000002') $$,
  $$ values (0::bigint, 1::bigint) $$,
  'un admin lit ses autres chiffres, pas celui-là'
);
reset role;

-- Les gestes de l'avatar suivent des paliers fixes : ceux des badges aussi.
select pg_temp.deviens('7e000000-0000-0000-0000-000000000003');
set local role authenticated;
select throws_ok(
  $$ select public.staff_update_badge_threshold('app_days__10', 12) $$, '22023', null,
  'un admin ne change pas le nombre de jours'
);
reset role;
select pg_temp.deviens(null);

-- On éteint : l'ancien design redevient ce qu'il était. On rallume : tout
-- revient, car les jours sont toujours comptés.
update public.clubs set nouveau_design = false
where id = (select id from test_clubs where label = 'neuf');
select is(
  (select count(*) from public.badges
   where metric = 'app_days' and club_id = (select id from test_clubs where label = 'neuf')),
  0::bigint,
  'éteindre retire les quatre badges'
);
select is(
  (select count(*) from public.badges where club_id = (select id from test_clubs where label = 'neuf')),
  (select count(*) from private.badge_templates),
  'et eux seuls'
);
update public.clubs set nouveau_design = true
where id = (select id from test_clubs where label = 'neuf');
select is(
  pg_temp.gagnes('7e000000-0000-0000-0000-000000000002'), '{10,20}'::integer[],
  'rallumer les rend à ceux qui les avaient'
);

-- Le jour où tous les nouveaux clubs auront le nouveau design.
alter table public.clubs alter column nouveau_design set default true;
insert into test_clubs
select 'demain', (public.create_club('Club Jours Demain', 'JRDEMAIN', null, null, null, null)).id;
select is(
  (select count(*) from public.badges
   where metric = 'app_days' and club_id = (select id from test_clubs where label = 'demain')),
  4::bigint,
  'un club créé avec le nouveau design les a dès le départ'
);
select is(
  (select count(*) from public.badges
   where metric is distinct from 'app_days' and club_id = (select id from test_clubs where label = 'demain')),
  (select count(*) from private.badge_templates),
  'en plus de tous les autres'
);

select is(
  (select count(*) from pg_proc p
   where p.pronamespace = 'private'::regnamespace and p.proname like '%app_day%'
     and (has_function_privilege('authenticated', p.oid, 'execute')
       or has_function_privilege('anon', p.oid, 'execute'))),
  0::bigint,
  'rien de tout cela ne s''appelle depuis l''appli'
);

select * from finish();
rollback;
