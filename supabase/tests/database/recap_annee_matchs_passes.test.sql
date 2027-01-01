begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Récap de l'année d'un club arrivé en cours d'année : ses matchs passés
-- suffisent à l'ouvrir, et il suit tout ce qui change ensuite. Tout se passe en
-- décembre 2026, quel que soit le jour où l'essai tourne : ouvert en janvier ou
-- février, le récap raconterait l'année d'avant.
create temporary table recap_club as
select (public.create_club('Club du récap', 'REC')).id as id, 2026 as annee;
grant select on recap_club to authenticated;
select set_config('app.club_id', (select id::text from recap_club), true);

insert into auth.users(id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.mail, jsonb_build_object('first_name', v.prenom, 'last_name', v.nom),
  jsonb_build_object('club_id', (select id from recap_club))
from (values
  ('7e010000-0000-0000-0000-000000000001', 'recap-ada@example.invalid', 'Ada', 'Admin'),
  ('7e010000-0000-0000-0000-000000000002', 'recap-bob@example.invalid', 'Bob', 'Buteur'),
  ('7e010000-0000-0000-0000-000000000003', 'recap-zoe@example.invalid', 'Zoé', 'Tardive')
) v(id, mail, prenom, nom);
update public.profiles set status = 'active', is_test_account = false,
  role = case when id = '7e010000-0000-0000-0000-000000000001' then 'admin' else 'pronostiqueur' end
where id::text like '7e010000-%';

insert into public.players(id, display_name, club_id)
select v.id::uuid, v.nom, (select id from recap_club)
from (values
  ('7e020000-0000-0000-0000-000000000002', 'Bob Buteur'),
  ('7e020000-0000-0000-0000-000000000003', 'Zoé Tardive')) v(id, nom);
-- Bob est relié à ses anciens matchs ; Zoé ne le sera que plus tard.
update public.profiles set player_id = '7e020000-0000-0000-0000-000000000002'
where id = '7e010000-0000-0000-0000-000000000002';
update public.profiles set player_id = null
where id = '7e010000-0000-0000-0000-000000000003';

insert into public.opponents(id, name, club_id)
select '7e030000-0000-0000-0000-000000000001', 'Rivale', id from recap_club;

create function pg_temp.ancien_match(p_no integer, p_date date, p_type text,
  p_pour integer, p_contre integer, p_buts_bob integer)
returns void language sql as $function$
  insert into public.historical_match_scores(id, opponent_id, match_date,
    score_as_grinta, score_adverse, match_type)
  values (('7e040000-0000-0000-0000-' || lpad(p_no::text, 12, '0'))::uuid,
    '7e030000-0000-0000-0000-000000000001', p_date, p_pour, p_contre, p_type);
  insert into public.historical_match_players(match_id, player_id, source_name,
    is_present, goals)
  values
    (('7e040000-0000-0000-0000-' || lpad(p_no::text, 12, '0'))::uuid,
     '7e020000-0000-0000-0000-000000000002', 'Bob Buteur', true, p_buts_bob),
    (('7e040000-0000-0000-0000-' || lpad(p_no::text, 12, '0'))::uuid,
     '7e020000-0000-0000-0000-000000000003', 'Zoé Tardive', true, 0);
$function$;

create function pg_temp.moi(p_no integer) returns void language sql as $function$
  select set_config('request.jwt.claims', format(
    '{"sub":"7e010000-0000-0000-0000-00000000000%s","role":"authenticated"}', p_no), true);
$function$;

-- Le même traitement que la tâche planifiée ; rend l'heure du dernier calcul.
create function pg_temp.tache() returns void language plpgsql as $function$
begin
  perform set_config('request.jwt.claims', '', true);
  perform private.process_year_wrapped();
end;
$function$;

-- Le récap lit toujours ce jour-là, hors de son ouverture automatique.
create or replace function private.year_wrapped_now()
returns timestamptz language sql stable security definer set search_path to ''
as $function$ select '2026-12-19 21:00+01'::timestamptz $function$;

-- 1. Récap ouvert sans aucun match : rien à montrer, aucune erreur.
insert into private.club_rules(club_id, key, value, updated_at)
select id, 'year_wrapped_open_now', 1, '2026-12-19 20:00+01' from recap_club;
select pg_temp.tache();
select pg_temp.moi(2);
set local role authenticated;
select is(public.get_season_wrapped_state()->>'available', 'false',
  'sans aucun match, pas de récap');
reset role;

-- Seulement un match entre nous : toujours rien.
select pg_temp.ancien_match(1, make_date(annee, 1, 5), 'entre_nous', 4, 3, 2) from recap_club;
select pg_temp.tache();
select pg_temp.moi(2);
set local role authenticated;
select is(public.get_season_wrapped_state()->>'available', 'false',
  'un match entre nous n’ouvre pas le récap');
reset role;

-- 2. Matchs passés du club, sans aucun match joué dans l'application.
select pg_temp.ancien_match(2, make_date(annee, 2, 1), 'championnat', 2, 0, 0) from recap_club;
select pg_temp.ancien_match(3, make_date(annee - 1, 10, 4), 'championnat', 3, 1, 3) from recap_club;
select pg_temp.tache();
select pg_temp.moi(2);
set local role authenticated;
select is(public.get_season_wrapped_state()->>'available', 'true',
  'les matchs passés suffisent à ouvrir le récap');
select is(public.get_season_wrapped_state()->>'season_name', (select annee::text from recap_club),
  'le récap porte l’année des matchs');
select is(
  (select format('%s/%s b%s avant%s', j->>'matches_played', j->>'club_matches',
     j->>'goals', j->>'goals_before') from public.get_my_season_wrapped() j),
  '1/1 b0 avant3',
  'sans les matchs entre nous, et avec les buts des années précédentes');
select is(
  (select format('app%s compos%s', j->>'app_matches', j->>'lineups')
   from public.get_my_season_wrapped() j),
  'app0 compos0',
  'aucun match suivi ni composition : pas d’écran sur le poste ni le délai');
reset role;

-- 3. Rien n'a changé : pas de nouveau calcul.
update public.year_wrapped set roster_size = 99;
select pg_temp.tache();
select is((select max(roster_size) from public.year_wrapped), 99,
  'rien n’a changé : le récap n’est pas recalculé');

-- 4. Un match passé ajouté après coup, puis corrigé, puis retiré.
select pg_temp.ancien_match(4, make_date(annee, 3, 1), 'championnat', 0, 1, 0) from recap_club;
select pg_temp.tache();
select is((select matches_played from public.year_wrapped
  where profile_id = '7e010000-0000-0000-0000-000000000002'), 2,
  'un match passé ajouté après coup entre dans le récap');
update public.historical_match_players set goals = 1
where match_id = '7e040000-0000-0000-0000-000000000004'
  and player_id = '7e020000-0000-0000-0000-000000000002';
select pg_temp.tache();
select is((select goals from public.year_wrapped
  where profile_id = '7e010000-0000-0000-0000-000000000002'), 1,
  'un but corrigé entre dans le récap');
delete from public.historical_match_scores
where id = '7e040000-0000-0000-0000-000000000004';
select pg_temp.tache();
select is((select matches_played from public.year_wrapped
  where profile_id = '7e010000-0000-0000-0000-000000000002'), 1,
  'un match passé retiré sort du récap');

-- 5. Un compte relié à ses anciens matchs après l'ouverture a son récap.
select is((select count(*)::integer from public.year_wrapped), 1,
  'un compte non relié n’a pas de récap');
update public.profiles set player_id = '7e020000-0000-0000-0000-000000000003'
where id = '7e010000-0000-0000-0000-000000000003';
select pg_temp.tache();
select is((select count(*)::integer from public.year_wrapped), 2,
  'une fois relié à ses anciens matchs, il a le sien');

-- 6. L'Homme du match est élu le lendemain du compte rendu : la fiche du match
-- ne change pas, le récap doit suivre quand même.
set local session_replication_role = replica;
insert into public.seasons(id, name, status, club_id)
select '7e050000-0000-0000-0000-000000000001', '2090-2091', 'open', id from recap_club;
insert into public.season_players(id, season_id, profile_id, player_id, first_name,
  last_name, is_active, club_id)
select '7e060000-0000-0000-0000-000000000002', '7e050000-0000-0000-0000-000000000001',
  '7e010000-0000-0000-0000-000000000002', '7e020000-0000-0000-0000-000000000002',
  'Bob', 'Buteur', true, id from recap_club;
insert into public.matches(id, season_id, match_date, match_time, kickoff_at, location,
  planned_duration_minutes, status, score_as_grinta, score_adverse, created_by,
  match_type, competition, club_id, updated_at)
select v.id::uuid, '7e050000-0000-0000-0000-000000000001', make_date(annee, 1, v.jour),
  '20:00', (make_date(annee, 1, v.jour) + time '20:00') at time zone 'Europe/Paris',
  'domicile', 90, 'termine', 3, 1, '7e010000-0000-0000-0000-000000000001', v.genre,
  'championnat', recap_club.id, now() - interval '1 day'
from recap_club, (values
  ('7e070000-0000-0000-0000-000000000001', 10, 'amical'),
  ('7e070000-0000-0000-0000-000000000002', 20, 'entre_nous')) v(id, jour, genre);
insert into public.match_attendance(match_id, season_player_id, club_id)
select match.id, '7e060000-0000-0000-0000-000000000002', match.club_id
from public.matches match where match.id::text like '7e070000-%';
-- Match créé la veille : ouvert dix-huit heures avant le coup d'envoi, Bob
-- arrive une heure plus tard dans l'effectif et répond trois heures après.
insert into public.match_sport_workflows(match_id, availability_opens_at,
  availability_opened_at, club_id)
select match.id, match.kickoff_at - interval '6 days', match.kickoff_at - interval '18 hours',
  match.club_id
from public.matches match where match.id = '7e070000-0000-0000-0000-000000000001';
insert into public.match_sport_participants(id, match_id, season_player_id,
  availability_status, availability_updated_at, created_at, club_id)
select '7e080000-0000-0000-0000-000000000001', match.id, '7e060000-0000-0000-0000-000000000002',
  'available', match.kickoff_at - interval '14 hours', match.kickoff_at - interval '17 hours',
  match.club_id
from public.matches match where match.id = '7e070000-0000-0000-0000-000000000001';
insert into public.match_composition_entries(match_id, participant_id, zone, x, y, club_id)
select match.id, '7e080000-0000-0000-0000-000000000001', 'field', 0.5, 0.1, match.club_id
from public.matches match where match.id = '7e070000-0000-0000-0000-000000000001';
set local session_replication_role = origin;
select pg_temp.tache();
select is((select format('j%s hdm%s', matches_played, motm) from public.year_wrapped
  where profile_id = '7e010000-0000-0000-0000-000000000002'), 'j2 hdm0',
  'le match validé dans l’application s’ajoute aux matchs passés');
select is((select avg_response_hours from public.year_wrapped
  where profile_id = '7e010000-0000-0000-0000-000000000002'), 3.00,
  'le délai part de l’ouverture réelle, ou de l’arrivée du joueur');
set local session_replication_role = replica;
insert into public.match_man_of_match(match_id, season_player_id, club_id)
select '7e070000-0000-0000-0000-000000000001', '7e060000-0000-0000-0000-000000000002', id
from recap_club;
set local session_replication_role = origin;
select pg_temp.tache();
select is((select motm from public.year_wrapped
  where profile_id = '7e010000-0000-0000-0000-000000000002'), 1,
  'l’Homme du match élu le lendemain entre dans le récap');
select pg_temp.moi(2);
set local role authenticated;
select is(public.get_my_season_wrapped()->>'club_matches', '2',
  'la présence ne compte pas le match entre nous joué dans l’application');
select is(
  (select format('app%s compos%s', j->>'app_matches', j->>'lineups')
   from public.get_my_season_wrapped() j),
  'app1 compos1', 'un match suivi, une composition connue');
reset role;

select ok(not has_function_privilege('authenticated',
  'private.year_wrapped_source_key(integer)', 'execute'),
  'l’empreinte reste interne');
select * from finish();
rollback;
