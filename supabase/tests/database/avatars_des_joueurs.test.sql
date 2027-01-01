begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- L'avatar de chaque joueur (accueil du nouveau design) : chacun règle le
-- sien, les membres du club voient ceux d'un match, personne ne lit la table,
-- et le nombre de jours d'ouverture ne sort jamais du serveur.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'alpha', (public.create_club('Club Avatar Alpha', 'AVALPHA', null, null, null, null)).id;
insert into test_clubs
select 'bravo', (public.create_club('Club Avatar Bravo', 'AVBRAVO', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.id || '@example.invalid',
  jsonb_build_object('first_name', 'Test', 'last_name', v.label),
  jsonb_build_object('club_id', (select id from test_clubs where label = v.club))
from (values
  ('7b000000-0000-0000-0000-000000000001', 'Un', 'alpha'),
  ('7b000000-0000-0000-0000-000000000002', 'Deux', 'alpha'),
  ('7b000000-0000-0000-0000-000000000003', 'Archive', 'alpha'),
  ('7b000000-0000-0000-0000-000000000004', 'Quatre', 'bravo')
) as v(id, label, club);
update public.profiles set status = 'active' where id::text like '7b000000-%';
update public.profiles set status = 'archived' where id = '7b000000-0000-0000-0000-000000000003';

create function pg_temp.deviens(p_id text) returns void language sql as $f$
  select set_config('request.jwt.claims',
    json_build_object('sub', p_id, 'role', 'authenticated', 'aud', 'authenticated')::text, true);
$f$;

-- Mon avatar
select pg_temp.deviens('7b000000-0000-0000-0000-000000000001');
set local role authenticated;
select is(public.get_my_avatar(), null, 'aucun changement sans choix du joueur');
select lives_ok($$ select public.set_my_avatar(4, 11, 0, 4) $$, 'on enregistre son avatar');
select lives_ok($$ select public.set_my_avatar(5, 3, 2, 1) $$, 'et on peut en changer');
select is(
  public.get_my_avatar() - 'look',
  '{"peau": 5, "coupe": 3, "cheveux": 2, "barbe": 1, "taille": 2, "corpulence": 2, "epaules": 1, "traits": [0,0,0,0,0,0,0]}'::jsonb,
  'un ancien client peut encore créer son avatar'
);
select lives_ok($$ select public.set_my_avatar(3, 2, 1, 0, 4, 0, 2) $$, 'choix du corps et du visage');
select lives_ok(
  $$ select public.set_my_avatar(3,2,1,0,4,0,2,array[1,2,3,4,0,2,1]) $$,
  'choix de chaque trait du visage'
);
select lives_ok($$ select public.set_my_avatar(2,2,1,0,4,0,2) $$, 'la version à sept choix conserve les traits');
select lives_ok($$ select public.set_my_avatar(5, 3, 2, 1) $$, 'ancien client après un nouveau');
select is(
  public.get_my_avatar(),
  '{"peau": 5, "coupe": 3, "cheveux": 2, "barbe": 1, "taille": 4, "corpulence": 0, "epaules": 2, "traits": [1,2,3,4,0,2,1],
    "look": [5,0,1,0,1,0,3,3,0,0,0,2,4,0,2,0,1,0,1,0,4,0,2]}'::jsonb,
  'les anciens clients conservent la silhouette et les traits, convertis pour le nouveau personnage'
);
select lives_ok($$ select public.set_my_avatar(0,11,7,4,0,4,1,array[0,0,0,0,0,0,4]) $$, 'bandeau et lunettes dorées');
select is(
  public.get_my_avatar() -> 'look',
  '[0,0,0,0,2,0,0,0,0,0,0,0,3,0,8,1,6,0,1,2,0,4,1]'::jsonb,
  'le bandeau et la monture dorée sont gardés'
);
select lives_ok($$ select public.set_my_avatar(5,3,2,1,4,0,2,array[1,2,3,4,0,2,1]) $$, 'retour au premier choix');
select throws_ok($$ select public.set_my_avatar(0,0,0,0,0,0,0,array[1]) $$, '23514', null, 'liste incomplète');
select throws_ok($$ select public.set_my_avatar(0,0,0,0,0,0,0,array[]::int[]) $$, '23514', null, 'liste vide');
select throws_ok($$ select public.set_my_avatar(0,0,0,0,0,0,0,array[0,0,0,5,0,0,0]) $$, '23514', null, 'nez inconnu');
select throws_ok($$ select public.set_my_avatar(0,0,0,0,0,0,0,array[0,0,0,0,0,null,0]) $$, '23514', null, 'trait manquant');
select throws_ok($$ select public.set_my_avatar(0,0,0,0,5,0,0) $$, '23514', null, 'taille hors limites');
select throws_ok($$ select public.set_my_avatar(0,0,0,0,0,-1,0) $$, '23514', null, 'corpulence hors limites');
select throws_ok($$ select public.set_my_avatar(0,0,0,0,0,0,3) $$, '23514', null, 'épaules hors limites');
select throws_ok(
  $$ select public.set_my_avatar(8, 0, 0, 0) $$, '23514', null,
  'un choix qui n''existe pas est refusé'
);
select throws_ok(
  $$ select public.set_my_avatar(0, null, 0, 0) $$, '23502', null,
  'un choix manquant est refusé'
);
select throws_ok(
  $$ select 1 from public.profile_avatars $$, '42501', null,
  'la table ne se lit pas directement'
);
select throws_ok($$ select public.set_my_avatar(array[1,2]) $$, '23514', null, 'nouvelle liste trop courte');
select throws_ok($$ select public.set_my_avatar(array[]::int[]) $$, '23514', null, 'nouvelle liste vide');
select throws_ok($$ select public.set_my_avatar(array_fill(0, array[65])) $$, '23514', null, 'nouvelle liste trop longue');
select throws_ok($$ select public.set_my_avatar(array_fill(64, array[23])) $$, '23514', null, 'rang trop grand');
select throws_ok($$ select public.set_my_avatar(array_fill(-1, array[23])) $$, '23514', null, 'rang négatif');
select throws_ok($$ select public.set_my_avatar(array_fill(null::int, array[23])) $$, '23514', null, 'rang manquant');
select throws_ok($$ select public.set_my_avatar(array_fill(0, array[1,23])) $$, '23514', null, 'liste de listes');
select throws_ok($$ select public.set_my_avatar(null::int[]) $$, '23502', null, 'aucune liste');
reset role;

select pg_temp.deviens('7b000000-0000-0000-0000-000000000003');
set local role authenticated;
select throws_ok(
  $$ select public.set_my_avatar(0, 0, 0, 0) $$, '42501', null,
  'un compte archivé ne change plus rien'
);
select is(public.get_my_avatar(), null, 'pas de proposition pour un compte archivé');
select throws_ok(
  $$ select public.set_my_avatar(0,0,0,0,0,0,0) $$, '42501', null,
  'un compte archivé ne change pas sa silhouette'
);
select throws_ok(
  $$ select public.set_my_avatar(0,0,0,0,0,0,0,array[0,0,0,0,0,0,0]) $$, '42501', null,
  'un compte archivé ne change pas ses traits'
);
select throws_ok(
  $$ select public.set_my_avatar(array_fill(0, array[23])) $$, '42501', null,
  'un compte archivé ne change pas son nouveau personnage'
);
reset role;

select ok(
  not has_function_privilege('anon', 'public.get_my_avatar()', 'execute')
  and not has_function_privilege('anon', 'public.set_my_avatar(integer,integer,integer,integer)', 'execute')
  and not has_function_privilege('anon', 'public.set_my_avatar(integer,integer,integer,integer,integer,integer,integer)', 'execute')
  and not has_function_privilege('anon', 'public.set_my_avatar(integer,integer,integer,integer,integer,integer,integer,integer[])', 'execute')
  and not has_function_privilege('anon', 'public.set_my_avatar(integer[])', 'execute')
  and not has_function_privilege('anon', 'public.get_member_avatar(uuid)', 'execute')
  and not has_function_privilege('anon', 'public.get_match_avatars(uuid)', 'execute'),
  'rien n''est ouvert sans être connecté'
);

-- Les avatars d'un match
create temporary table test_match on commit drop as
select gen_random_uuid() as id, gen_random_uuid() as season_id, gen_random_uuid() as opponent_id;
grant select on test_match to authenticated;

select set_config('request.jwt.claims', '', true);
do $prepare$
declare
  v_club uuid := (select id from test_clubs where label = 'alpha');
  v_match record;
begin
  select * into v_match from test_match;
  -- Une affiche minimale : seules les clés comptent ici.
  set local session_replication_role = replica;
  insert into public.matches (id, club_id, season_id, opponent_id, kickoff_at, match_date, match_time, location, planned_duration_minutes)
  values (v_match.id, v_club, v_match.season_id, v_match.opponent_id, now() + interval '2 days', current_date + 2, '20:00', 'domicile', 90);
  insert into public.season_players (id, club_id, season_id, player_id, profile_id, first_name, last_name)
  select ('7c' || substr(p.id::text, 3))::uuid, v_club, v_match.season_id, gen_random_uuid(), p.id,
    p.first_name, p.last_name
  from public.profiles p where p.id::text like '7b000000-%' and p.club_id = v_club;
  insert into public.match_sport_participants (id, club_id, match_id, season_player_id)
  select ('7d' || substr(sp.id::text, 3))::uuid, v_club, v_match.id, sp.id
  from public.season_players sp where sp.season_id = v_match.season_id;
  set local session_replication_role = origin;
  insert into private.profile_daily_visits (club_id, profile_id, day)
  select v_club, '7b000000-0000-0000-0000-000000000002', current_date - n from generate_series(1, 20) n;
  -- Cent vingt jours notés avant la mise en ligne de la refonte : ils ne comptent pas.
  insert into private.profile_daily_visits (club_id, profile_id, day, counts_for_badges)
  select v_club, '7b000000-0000-0000-0000-000000000001', current_date - n, false from generate_series(1, 120) n;
end
$prepare$;

select pg_temp.deviens('7b000000-0000-0000-0000-000000000001');
set local role authenticated;
select is(
  (select e -> 'avatar' from jsonb_array_elements(public.get_match_avatars((select id from test_match))) e
   where e ->> 'participant_id' = '7d000000-0000-0000-0000-000000000001'),
  '{"peau": 5, "coupe": 3, "cheveux": 2, "barbe": 1, "taille": 4, "corpulence": 0, "epaules": 2, "traits": [1,2,3,4,0,2,1],
    "look": [5,0,1,0,1,0,3,3,0,0,0,2,4,0,2,0,1,0,1,0,4,0,2]}'::jsonb,
  'l''avatar choisi est montré'
);
select is(
  (select e -> 'niveau' from jsonb_array_elements(public.get_match_avatars((select id from test_match))) e
   where e ->> 'participant_id' = '7d000000-0000-0000-0000-000000000001'),
  '0'::jsonb,
  'les jours d''avant la mise en ligne n''apprennent aucun geste'
);
reset role;
select pg_temp.deviens('7b000000-0000-0000-0000-000000000002');
set local role authenticated;
select is(
  (select e from jsonb_array_elements(public.get_match_avatars((select id from test_match))) e
   where e ->> 'participant_id' = '7d000000-0000-0000-0000-000000000002'),
  jsonb_build_object('participant_id', '7d000000-0000-0000-0000-000000000002',
    'avatar', null, 'niveau', 2),
  'avatar inchangé et niveau 2, sans dire le compte'
);
reset role;
select is(
  (select count(*)::int from public.profile_avatars where profile_id = '7b000000-0000-0000-0000-000000000002'),
  0, 'aucune écriture pour un joueur sans choix'
);

-- Le nouveau personnage : une liste de rangs, enregistrée telle quelle.
create temporary table test_look on commit drop as
select array[1,2,3,4,0,1,5,6,1,2,3,4,25,3,8,6,9,9,6,5,4,3,2] as look;
grant select on test_look to authenticated;
set local role authenticated;
select lives_ok($$ select public.set_my_avatar((select look from test_look)) $$, 'premier enregistrement du nouveau personnage');
select is(
  public.get_my_avatar() -> 'look', (select to_jsonb(look) from test_look),
  'il revient tel quel'
);
select lives_ok($$ select public.set_my_avatar(5,3,2,1,4,0,2,array[1,2,3,4,0,2,1]) $$, 'une appli pas encore à jour enregistre l''ancien');
select is(
  public.get_my_avatar() -> 'look', (select to_jsonb(look) from test_look),
  'elle ne remplace pas le nouveau personnage'
);
select is(
  (select e -> 'avatar' -> 'look' from jsonb_array_elements(public.get_match_avatars((select id from test_match))) e
   where e ->> 'participant_id' = '7d000000-0000-0000-0000-000000000002'),
  (select to_jsonb(look) from test_look),
  'les autres joueurs du match le voient'
);
reset role;

-- Sur la fiche joueur : celui d'un membre de son club, et de personne d'autre.
select pg_temp.deviens('7b000000-0000-0000-0000-000000000001');
set local role authenticated;
select is(
  public.get_member_avatar('7b000000-0000-0000-0000-000000000002') -> 'look',
  (select to_jsonb(look) from test_look),
  'un membre du club le voit sur sa fiche'
);
select is(
  public.get_member_avatar('7b000000-0000-0000-0000-000000000003'), null,
  'rien pour un membre qui n''a pas choisi'
);
reset role;
select pg_temp.deviens('7b000000-0000-0000-0000-000000000003');
set local role authenticated;
select throws_ok(
  $$ select public.get_member_avatar('7b000000-0000-0000-0000-000000000002') $$, '42501', null,
  'un compte archivé ne le voit pas'
);
reset role;

select pg_temp.deviens('7b000000-0000-0000-0000-000000000004');
set local role authenticated;
select is(
  public.get_match_avatars((select id from test_match)), '[]'::jsonb,
  'un autre club ne voit rien'
);
select is(
  public.get_member_avatar('7b000000-0000-0000-0000-000000000002'), null,
  'ni sur une fiche joueur'
);
select lives_ok($$ select public.set_my_avatar(1, 1, 1, 1) $$, 'il a aussi le sien');
reset role;

-- L'avatar part avec le compte, et il est dans « Télécharger mes données ».
select ok(
  exists (select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'profile_avatars' and column_name = 'profile_id'),
  'la table suit la règle de l''export des données'
);
delete from public.profiles where id = '7b000000-0000-0000-0000-000000000004';
select is(
  (select count(*)::int from public.profile_avatars
   where profile_id = '7b000000-0000-0000-0000-000000000004'),
  0, 'l''avatar est effacé avec le compte'
);

select * from finish();
rollback;
