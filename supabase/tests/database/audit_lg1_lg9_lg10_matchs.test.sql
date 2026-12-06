begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into auth.users(id, email, raw_user_meta_data) values
('4e000000-0000-0000-0000-000000000001','lg1-admin@example.invalid','{"first_name":"Lg","last_name":"Admin"}'::jsonb);
update public.profiles set role = 'admin', status = 'active', updated_at = now()
where id = '4e000000-0000-0000-0000-000000000001';

insert into public.seasons(id, name, status)
values ('4e000000-0000-0000-0000-000000000010', '2097-2098', 'open');
insert into public.opponents(id, name) values
('4e000000-0000-0000-0000-000000000011','Adversaire LG A'),
('4e000000-0000-0000-0000-000000000012','Adversaire LG B'),
('4e000000-0000-0000-0000-000000000013','Adversaire LG C');

-- Match dans 5 minutes : pronostics fermés, Live ouvrable, pas démarré.
insert into public.matches(
  id, season_id, opponent_id, match_date, match_time, location,
  planned_duration_minutes, status, match_type, created_by
) values (
  '4e000000-0000-0000-0000-000000000020',
  '4e000000-0000-0000-0000-000000000010',
  '4e000000-0000-0000-0000-000000000011',
  ((now() at time zone 'Europe/Paris') + interval '5 minutes')::date,
  ((now() at time zone 'Europe/Paris') + interval '5 minutes')::time,
  'domicile', 90, 'a_venir', 'championnat',
  '4e000000-0000-0000-0000-000000000001'
);

-- Match dont le Live a démarré.
insert into public.matches(
  id, season_id, opponent_id, match_date, match_time, location,
  planned_duration_minutes, status, match_type, created_by
) values (
  '4e000000-0000-0000-0000-000000000021',
  '4e000000-0000-0000-0000-000000000010',
  '4e000000-0000-0000-0000-000000000012',
  ((now() at time zone 'Europe/Paris') - interval '1 hour')::date - 1,
  '20:00'::time,
  'domicile', 90, 'a_venir', 'championnat',
  '4e000000-0000-0000-0000-000000000001'
);
insert into public.match_live_sessions(
  match_id, state, planned_duration_minutes, started_at, updated_by
) values (
  '4e000000-0000-0000-0000-000000000021', 'paused', 90, now() - interval '1 hour',
  '4e000000-0000-0000-0000-000000000001'
);

select set_config('request.jwt.claims',
  '{"sub":"4e000000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;

-- LG1
select is(
  public.cancel_match('4e000000-0000-0000-0000-000000000020'),
  true,
  'LG1 : annulation possible 5 min avant le coup d’envoi, Live non démarré'
);
select throws_ok(
  $$select public.cancel_match('4e000000-0000-0000-0000-000000000021')$$,
  '22023', null, 'LG1 : annulation refusée une fois le Live démarré'
);
reset role;

-- LG10 : le match annulé libère la date
select lives_ok(
  $$insert into public.matches(
      season_id, opponent_id, match_date, match_time, location,
      planned_duration_minutes, status, match_type, created_by)
    select season_id, '4e000000-0000-0000-0000-000000000013', match_date,
      match_time, 'exterieur', 90, 'a_venir', 'amical', created_by
    from public.matches where id = '4e000000-0000-0000-0000-000000000020'$$,
  'LG10 : un nouveau match peut prendre la date d’un match annulé'
);
select throws_ok(
  $$insert into public.matches(
      season_id, opponent_id, match_date, match_time, location,
      planned_duration_minutes, status, match_type, created_by)
    select season_id, '4e000000-0000-0000-0000-000000000012', match_date,
      match_time, 'exterieur', 90, 'a_venir', 'amical', created_by
    from public.matches
    where opponent_id = '4e000000-0000-0000-0000-000000000013'$$,
  '23505', null, 'LG10 : deux matchs non annulés le même jour restent refusés'
);

-- LG9 : minute jusqu'à 130
select is(
  (select pg_get_constraintdef(c.oid) like '%130%'
   from pg_constraint c where c.conname = 'match_sport_goal_actions_minute_check'),
  true, 'LG9 : la minute d’un but va jusqu’à 130'
);

select * from finish();
rollback;
