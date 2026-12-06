begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into auth.users(id, email, raw_user_meta_data) values
('4f000000-0000-0000-0000-000000000001','lg3-admin@example.invalid','{"first_name":"Lg","last_name":"Trois"}'::jsonb);
update public.profiles set role = 'admin', status = 'active', updated_at = now()
where id = '4f000000-0000-0000-0000-000000000001';

-- LG3 : un match joué il y a 3 jours, résultat validé il y a 1 heure.
insert into public.seasons(id, name, status)
values ('4f000000-0000-0000-0000-000000000010', '2098-2099', 'open');
insert into public.opponents(id, name) values ('4f000000-0000-0000-0000-000000000011','Adversaire LG3');
insert into public.matches(
  id, season_id, opponent_id, match_date, match_time, location,
  planned_duration_minutes, status, match_type, created_by
) values (
  '4f000000-0000-0000-0000-000000000020',
  '4f000000-0000-0000-0000-000000000010',
  '4f000000-0000-0000-0000-000000000011',
  (now() at time zone 'Europe/Paris')::date - 3, '20:00'::time,
  'domicile', 90, 'a_venir', 'championnat',
  '4f000000-0000-0000-0000-000000000001'
);
insert into public.match_sport_workflows(match_id, availability_opens_at, created_by, updated_by)
values ('4f000000-0000-0000-0000-000000000020', now() - interval '10 days',
  '4f000000-0000-0000-0000-000000000001', '4f000000-0000-0000-0000-000000000001');
insert into public.match_sport_finalizations(match_id, score_as_grinta, score_adverse, validated_at)
values ('4f000000-0000-0000-0000-000000000020', 1, 0, now() - interval '1 hour');

select ok(
  private.match_motm_closes_at('4f000000-0000-0000-0000-000000000020') > now(),
  'LG3 : le vote reste ouvert 24 h après la validation, même 3 jours après le match'
);
select is(
  private.match_motm_closes_at('4f000000-0000-0000-0000-000000000020'),
  private.match_motm_opens_at('4f000000-0000-0000-0000-000000000020') + interval '24 hours',
  'LG3 : fermeture = validation + 24 h'
);

-- LG4 : le coach est recopié à l'ouverture de la saison suivante.
update public.seasons set created_at = now() - interval '1 year' where id = '4f000000-0000-0000-0000-000000000010';
select private.seed_roster_for_season('4f000000-0000-0000-0000-000000000010');
update public.season_players set is_coach = true
where season_id = '4f000000-0000-0000-0000-000000000010'
  and profile_id = '4f000000-0000-0000-0000-000000000001';
select is(
  (select count(*) from public.season_players
   where season_id = '4f000000-0000-0000-0000-000000000010' and is_coach),
  1::bigint, 'préparation : un coach dans la saison précédente');
insert into public.seasons(id, name, status)
values ('4f000000-0000-0000-0000-000000000012', '2099-2100', 'archived');
select private.seed_roster_for_season('4f000000-0000-0000-0000-000000000012');
select is(
  (select is_coach from public.season_players
   where season_id = '4f000000-0000-0000-0000-000000000012'
     and profile_id = '4f000000-0000-0000-0000-000000000001'),
  true,
  'LG4 : le coach de la saison précédente reste coach'
);

select * from finish();
rollback;
