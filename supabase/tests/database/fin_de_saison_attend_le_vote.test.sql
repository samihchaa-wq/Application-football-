-- La saison ne se finit pas pendant un vote de l'Homme du match : le titre
-- « Roi de l'Homme du match » compte la dernière élection.
begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

create temporary table vote_club on commit drop as
select (public.create_club('Club du vote long', 'CVL', null, null, null, null)).id;
select set_config('app.club_id', (select id::text from vote_club), true);

insert into public.seasons(id, name, status) values
  ('fe810000-0000-0000-0000-000000000001', '2085-2086', 'open');
insert into public.opponents(id, name) values
  ('fe820000-0000-0000-0000-000000000001', 'Vote FC');

set local session_replication_role = replica;
insert into public.matches(id, season_id, opponent_id, match_date, match_time, kickoff_at, location,
  planned_duration_minutes, status, score_as_grinta, score_adverse, result_validated_at, club_id)
values ('fe830000-0000-0000-0000-000000000001', 'fe810000-0000-0000-0000-000000000001',
  'fe820000-0000-0000-0000-000000000001', current_date - 2, '15:00', now() - interval '32 hours',
  'domicile', 90, 'termine', 1, 0, now() - interval '30 hours', (select id from vote_club));
insert into public.match_sport_workflows(match_id, availability_opens_at, vote_state, club_id)
values ('fe830000-0000-0000-0000-000000000001', now() - interval '9 days', 'open', (select id from vote_club));
insert into public.match_sport_motm_elections(match_id, finalization_version, state, opens_at, closes_at, club_id)
values ('fe830000-0000-0000-0000-000000000001', 1, 'open', now() - interval '30 hours',
  now() + interval '18 hours', (select id from vote_club));
set local session_replication_role = origin;

select throws_ok(
  $$update public.seasons set status = 'archived' where id = 'fe810000-0000-0000-0000-000000000001'$$,
  '22023',
  'Le vote de l’Homme du match est encore ouvert. Tu pourras finir la saison une fois le vote clos.',
  'la saison attend la fin du vote');

-- Le vote est échu mais la tâche de la minute n'est pas encore passée : la fin
-- de saison le clôt elle-même avant de calculer les titres.
update public.match_sport_motm_elections set closes_at = now() - interval '1 second'
where match_id = 'fe830000-0000-0000-0000-000000000001';
select lives_ok(
  $$update public.seasons set status = 'archived' where id = 'fe810000-0000-0000-0000-000000000001'$$,
  'vote échu : la saison se finit');
select is(
  (select state::text from public.match_sport_motm_elections
   where match_id = 'fe830000-0000-0000-0000-000000000001'),
  'closed', 'le vote échu est clos avant les titres');

select * from finish();
rollback;
