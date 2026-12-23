begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Un historique tapé sans accents, en capitales ou sans tiret désigne les
-- mêmes joueurs et les mêmes clubs que ceux de l'application.

insert into public.clubs (id, name, short_name, invite_code, status)
values ('acce0000-0000-0000-0000-0000000000c1', 'Club Accents', 'ACC', 'ACCENTSS', 'active'),
       ('acce0000-0000-0000-0000-0000000000c2', 'Club Voisin', 'VOI', 'VDXSXNAC', 'active');
select set_config('app.club_id', 'acce0000-0000-0000-0000-0000000000c1', true);

insert into auth.users(id, email, raw_user_meta_data)
values ('acce0000-0000-0000-0000-000000000001', 'acc-admin@example.invalid', '{"first_name":"Ada","last_name":"Admin"}'::jsonb);
update public.profiles
set club_id = 'acce0000-0000-0000-0000-0000000000c1', role = 'admin', status = 'active'
where id = 'acce0000-0000-0000-0000-000000000001';

create or replace function pg_temp.as_admin() returns text language sql as $function$
  select set_config('request.jwt.claims',
    '{"sub":"acce0000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
$function$;

create or replace function pg_temp.past(p_date date, p_opponent text, p_for int, p_against int, p_present text[], p_scorer text default null, p_goals int default null)
returns jsonb language sql stable as $function$
  select jsonb_strip_nulls(jsonb_build_object(
    'date', p_date, 'opponent', p_opponent, 'score_for', p_for, 'score_against', p_against,
    'is_home', true, 'match_type', 'championnat',
    'present', (select jsonb_agg(jsonb_build_object('name', n)) from unnest(p_present) n),
    'scorers', case when p_scorer is not null then jsonb_build_array(jsonb_build_object('name', p_scorer, 'goals', p_goals)) end));
$function$;

-- « Nom jX bY » de chaque ligne du période dont le nom ressemble à p_like.
create or replace function pg_temp.lines(p_period text, p_like text)
returns text language sql stable as $function$
  select string_agg(format('%s j%s b%s', player_name, matches_played, goals), ' + ' order by player_name)
  from public.v_statistics_players where period_key = p_period and private.fold_name(player_name) like p_like;
$function$;

create or replace function pg_temp.import(variadic p_matches jsonb[])
returns jsonb language sql as $function$
  select public.admin_import_historical_matches(jsonb_build_object(
    'format', 'petit-filet-historique', 'version', 1, 'matches', to_jsonb(p_matches)));
$function$;

-- ---------------------------------------------------------------------------
-- 1. La règle : casse, accents, tirets, apostrophes et espaces ne comptent pas
-- ---------------------------------------------------------------------------
select is(
  (select array_agg(private.fold_name(n) order by rang) from unnest(array[
    '  Théo   MARTIN ', 'Jean-Philippe Roux', 'L’Union Œuvre', E'Re\u0301mi Noe\u0308l',
    'Łukasz Şahin', E'Karim\u00a0Ben–Ali']) with ordinality as x(n, rang)),
  array['theo martin', 'jean philippe roux', 'l''union oeuvre', 'remi noel',
    'lukasz sahin', 'karim ben ali'],
  'accents, casse, tirets, apostrophes et espaces insécables sont ignorés');

-- ---------------------------------------------------------------------------
-- 2. L'effectif existe déjà, le fichier arrive sans accents
-- ---------------------------------------------------------------------------
select pg_temp.as_admin();
set local role authenticated;
select set_config('test.season', public.open_or_create_season('2026-2027')::text, true);
reset role;
insert into public.season_players(season_id, first_name, last_name, is_goalkeeper, is_active, position, club_id)
values (current_setting('test.season')::uuid, 'Théo', 'Martin', false, true, 11, 'acce0000-0000-0000-0000-0000000000c1'),
       (current_setting('test.season')::uuid, 'Jean-Philippe', 'Roux', false, true, 12, 'acce0000-0000-0000-0000-0000000000c1');

select pg_temp.as_admin();
set local role authenticated;
select is(pg_temp.import(
    pg_temp.past('2026-09-06', 'Étoile Rouge', 3, 0, array['THEO MARTIN', 'Jean Philippe Roux'], 'Theo Martin', 2),
    pg_temp.past('2026-09-13', 'ETOILE ROUGE', 1, 1, array['Theo Martin', 'JEAN-PHILIPPE ROUX', 'Jeremy Leger', 'Remi Noel'], 'Jérémy Léger', 1)),
  '{"imported": 2, "skipped": 0}'::jsonb, 'le fichier sans accents est importé');
select is(pg_temp.lines('current', 'theo martin'), 'Théo Martin j2 b2',
  'Actuelle : « THEO MARTIN » et « Theo Martin » comptent pour Théo Martin');
select is(pg_temp.lines('all_time', 'theo martin'), 'Théo Martin j2 b2',
  'Toutes : une seule ligne, au nom de l’effectif');
select is(pg_temp.lines('all_time', 'jean philippe roux'), 'Jean-Philippe Roux j2 b0',
  'avec ou sans tiret : une seule personne');
select is(pg_temp.lines('all_time', 'jeremy leger'), 'Jeremy Leger j1 b1',
  'deux orthographes dans le même match : une seule personne');
select is(
  (select count(*)::int from public.opponents where private.fold_name(name) = 'etoile rouge'),
  1, 'l’adversaire écrit de deux façons n’est créé qu’une fois');
select is(
  public.get_or_create_opponent('etoile-rouge'),
  (select id from public.opponents where name = 'Étoile Rouge'),
  'un adversaire tapé sans accent retrouve le club existant');
select is(pg_temp.import(
    pg_temp.past('2026-09-06', 'etoile rouge', 3, 0, array['Théo Martin'])),
  '{"imported": 0, "skipped": 1}'::jsonb, 'le même match n’est pas importé deux fois');
select throws_ok(
  $$select pg_temp.import(
    pg_temp.past('2026-10-04', 'Etoile Rouge', 2, 0, array['Théo Martin']),
    pg_temp.past('2026-10-04', 'Étoile Rouge', 0, 2, array['Théo Martin']))$$,
  '22023', null, 'deux résultats contradictoires le même jour restent refusés');
reset role;

-- ---------------------------------------------------------------------------
-- 3. Le joueur s'inscrit après l'import, avec ses accents
-- ---------------------------------------------------------------------------
insert into auth.users(id, email, raw_user_meta_data)
values ('acce0000-0000-0000-0000-000000000002', 'acc-jeremy@example.invalid', '{"first_name":"Jérémy","last_name":"Léger"}'::jsonb);
update public.profiles
set club_id = 'acce0000-0000-0000-0000-0000000000c1', status = 'active'
where id = 'acce0000-0000-0000-0000-000000000002';
select is(
  (select player_id from public.profiles where id = 'acce0000-0000-0000-0000-000000000002'),
  (select distinct player_id from public.historical_match_players
   where private.fold_name(source_name) = 'jeremy leger'),
  'Jérémy retrouve ses anciens matchs à l’inscription');
-- Rémi est ajouté à l'effectif par l'administrateur, sans compte.
insert into public.season_players(season_id, first_name, last_name, is_goalkeeper, is_active, position, club_id, profile_id)
values (current_setting('test.season')::uuid, 'Jérémy', 'Léger', false, true, 16, 'acce0000-0000-0000-0000-0000000000c1', 'acce0000-0000-0000-0000-000000000002'),
       (current_setting('test.season')::uuid, 'Rémi', 'Noël', false, true, 13, 'acce0000-0000-0000-0000-0000000000c1', null);
select pg_temp.as_admin();
set local role authenticated;
select is(pg_temp.lines('current', 'remi noel'), 'Rémi Noël j1 b0',
  'un joueur ajouté après l’import retrouve son match de la saison');
select is(pg_temp.lines('all_time', 'remi noel'), 'Rémi Noël j1 b0',
  'et une seule ligne dans « Toutes », avec ses accents');
select is(
  (select string_agg(season_name || ' j' || matches_played, ', ')
   from public.get_player_season_statistics('Rémi Noël', false, null)),
  '2026-2027 j1', 'sa fiche montre sa saison');
select is(pg_temp.lines('current', 'jeremy leger'), 'Jérémy Léger j1 b1',
  'Actuelle : Jérémy a son match et son but');
reset role;

-- ---------------------------------------------------------------------------
-- 4. Deux personnes possibles : on ne devine pas, le nom exact reste prioritaire
-- ---------------------------------------------------------------------------
insert into public.season_players(season_id, first_name, last_name, is_goalkeeper, is_active, position, club_id)
values (current_setting('test.season')::uuid, 'René', 'Petit', false, true, 14, 'acce0000-0000-0000-0000-0000000000c1'),
       (current_setting('test.season')::uuid, 'Rene', 'Petit', false, true, 15, 'acce0000-0000-0000-0000-0000000000c1');
select is(private.known_player_spelling('RENÉ-PETIT'), null, 'deux joueurs possibles : aucun choix');
select is(private.known_player_spelling('Rene Petit'), null, 'nom déjà connu tel quel : rien à rapprocher');
select is(private.known_player_spelling('Inconnu Total'), null, 'nom inconnu : rien à rapprocher');
select is(private.known_player_spelling('THEO  MARTIN'), 'Théo Martin', 'un seul joueur possible : son nom actuel');

-- Un autre club n'est jamais consulté.
select set_config('request.jwt.claims', '', true);
select set_config('app.club_id', 'acce0000-0000-0000-0000-0000000000c2', true);
set local role club_scope;
select is(private.known_player_spelling('THEO MARTIN'), null, 'les joueurs d’un autre club restent invisibles');
reset role;

-- ---------------------------------------------------------------------------
-- 5. Historique importé avant la création de l'effectif
-- ---------------------------------------------------------------------------
select set_config('app.club_id', 'acce0000-0000-0000-0000-0000000000c1', true);
select pg_temp.as_admin();
set local role authenticated;
select is(pg_temp.import(
    pg_temp.past('2026-10-11', 'Rivale A', 1, 0, array['Noé Avant', 'LEA AVANT', 'Hugo Double']),
    pg_temp.past('2026-10-18', 'Rivale B', 0, 0, array['Paul Copie', 'Paul Côpie', 'Zed Seul'])),
  '{"imported": 2, "skipped": 0}'::jsonb, 'un historique arrive avant l’effectif');
reset role;
insert into public.season_players(season_id, first_name, last_name, is_goalkeeper, is_active, position, club_id)
select current_setting('test.season')::uuid, v.first_name, v.last_name, false, true, v.pos, 'acce0000-0000-0000-0000-0000000000c1'
from (values ('Noé', 'Avant', 20), ('Léa', 'Avant', 21), ('Hugo', 'Double', 22), ('Hugo', 'Double', 23)) as v(first_name, last_name, pos);
create temporary table fiche on commit drop as
select position, player_id, concat_ws(' ', first_name, last_name) as nom
from public.season_players where season_id = current_setting('test.season')::uuid and position between 20 and 23;
grant select on fiche to authenticated;

select pg_temp.as_admin();
set local role authenticated;
select lives_ok(
  $$select public.admin_add_historical_match(pg_temp.past('2026-10-25', 'Rivale C', 2, 0, array['x'])
      || jsonb_build_object('present', (select jsonb_agg(jsonb_build_object('name', nom, 'player_id', player_id)) from fiche where position in (20, 21))))$$,
  'cocher un joueur de l’effectif déjà nommé dans l’historique est accepté');
select is(pg_temp.lines('all_time', '% avant'), 'Léa Avant j2 b0 + Noé Avant j2 b0',
  'ses matchs d’avant et d’après l’effectif font une seule ligne');
select is(pg_temp.import(
    pg_temp.past('2026-11-01', 'Rivale D', 2, 0, array['x'])
      || jsonb_build_object('present', (select jsonb_agg(jsonb_build_object('name', upper(nom), 'player_id', player_id)) from fiche where position = 20))),
  '{"imported": 1, "skipped": 0}'::jsonb, 'un deuxième fichier est accepté');
select is(pg_temp.lines('all_time', 'noe avant'), 'Noé Avant j3 b0', 'et compte pour le même joueur');
select throws_ok(
  $$select public.admin_add_historical_match(pg_temp.past('2026-11-08', 'Rivale E', 2, 0, array['x'])
      || jsonb_build_object('present', (select jsonb_agg(jsonb_build_object('name', nom, 'player_id', player_id)) from fiche where position = 22)))$$,
  '22023', null, 'deux « Hugo Double » dans l’effectif : l’ancien n’est attribué à aucun');
reset role;
select is(
  (select count(*)::int from public.players where private.fold_name(display_name) in ('noe avant', 'lea avant')),
  2, 'une seule fiche par personne');
select is(
  (select count(distinct player_id)::int from public.historical_match_players where private.fold_name(source_name) = 'paul copie'),
  1, 'deux orthographes nouvelles dans un même match restent une seule personne');

-- L'ancien joueur et le membre du même nom ont joué ensemble : deux personnes.
insert into public.season_players(season_id, first_name, last_name, is_goalkeeper, is_active, position, club_id)
values (current_setting('test.season')::uuid, 'Zed', 'Seul', false, true, 24, 'acce0000-0000-0000-0000-0000000000c1');
insert into public.historical_match_players(match_id, player_id, source_name, is_present, goals, is_motm)
select played.match_id, sp.player_id, 'Zed Seul', true, 0, false
from public.historical_match_players played, public.season_players sp
where played.source_name = 'Zed Seul' and sp.position = 24 and sp.season_id = current_setting('test.season')::uuid;
select private.adopt_archived_namesakes();
select is(
  (select count(*)::int from public.players where display_name = 'Zed Seul'),
  2, 'présents dans le même match : les deux fiches restent séparées');

-- L'orthographe du fichier est retenue : elle n'est cherchée qu'une fois.
select is(
  (select source_name from public.historical_player_name_links
   where normalized_name = 'theo martin' and club_id = 'acce0000-0000-0000-0000-0000000000c1'),
  'Théo Martin', 'l’orthographe rapprochée est mémorisée');

select * from finish();
rollback;
