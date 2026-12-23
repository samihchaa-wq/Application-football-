begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Fin de saison automatique : une saison ouverte dont le 30 juin est passé
-- est finie, sauf s'il reste un match à venir après cette date.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
insert into test_clubs
select 'a', (public.create_club('Club Fin Saison', 'CFS', null, null, null, null)).id;

select set_config('app.club_id', (select id::text from test_clubs where label = 'a'), true);

-- Saison terminée sans match à venir : elle est finie.
insert into public.seasons (id, name, status)
values ('9c000000-0000-0000-0000-0000000000a1', '2019-2020', 'open');
select is(private.archive_ended_seasons(), 1, 'une saison dont le 30 juin est passé est finie');
select is(
  (select status from public.seasons where id = '9c000000-0000-0000-0000-0000000000a1'),
  'archived', 'elle est archivée');

-- Saison terminée mais avec un match à venir après le 30 juin : elle attend.
insert into public.seasons (id, name, status)
values ('9c000000-0000-0000-0000-0000000000a3', '2018-2019', 'open');
insert into public.matches (season_id, match_date, match_time, location, planned_duration_minutes, status, club_id)
values ('9c000000-0000-0000-0000-0000000000a3', date '2019-07-10', '20:00', 'domicile', 90, 'a_venir',
        (select id from test_clubs where label = 'a'));
select is(private.archive_ended_seasons(), 0, 'un match à venir après la fin retient la saison');
select is(
  (select status from public.seasons where id = '9c000000-0000-0000-0000-0000000000a3'),
  'open', 'elle reste ouverte');

-- Une seule saison ouverte par club : on la ferme à la main avant la suivante.
update public.seasons set status = 'archived' where id = '9c000000-0000-0000-0000-0000000000a3';

-- Saison en cours : rien ne bouge.
insert into public.seasons (id, name, status)
values ('9c000000-0000-0000-0000-0000000000a2', '2095-2096', 'open');
select is(private.archive_ended_seasons(), 0, 'une saison en cours n''est pas touchée');
select is(
  (select status from public.seasons where id = '9c000000-0000-0000-0000-0000000000a2'),
  'open', 'elle reste ouverte');

-- Dernier match joué le 30 juin au soir, résultat pas encore saisi : la saison
-- l'attend. Au bout de 14 jours, il est annulé et la saison se finit.
insert into public.matches (id, season_id, match_date, match_time, location, planned_duration_minutes, status, club_id)
values ('9c000000-0000-0000-0000-0000000000b4', '9c000000-0000-0000-0000-0000000000a2', date '2096-06-30', '21:00',
        'domicile', 90, 'a_venir', (select id from test_clubs where label = 'a'));
select is(private.archive_ended_seasons('2096-07-01 04:10+00'), 0,
  'le 1er juillet, la saison attend le résultat du match de la veille');
select is(
  (select status from public.matches where id = '9c000000-0000-0000-0000-0000000000b4'),
  'a_venir', 'ce match n''est pas annulé, son résultat reste à saisir');
select is(private.archive_ended_seasons('2096-07-15 04:10+00'), 1, 'deux semaines après, elle n''attend plus');
select is(
  (select status from public.matches where id = '9c000000-0000-0000-0000-0000000000b4'),
  'annule', 'le match jamais validé est annulé');

select is(
  (select count(*)::int from cron.job where jobname = 'archive-ended-seasons'),
  1, 'la tâche de nuit est planifiée');

select * from finish();
rollback;
