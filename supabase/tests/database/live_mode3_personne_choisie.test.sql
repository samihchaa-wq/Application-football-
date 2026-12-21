begin;
-- Mode 3 « coach + personnes choisies » : une personne choisie pilote vraiment
-- (ses actions sont acceptées) et ne peut pas évincer un coach qui pilote.
set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into auth.users(id,email,raw_user_meta_data) values
('5c100000-0000-0000-0000-000000000001','m3-coach@example.invalid','{"first_name":"Coach","last_name":"Choisie"}'::jsonb),
('5c100000-0000-0000-0000-000000000002','m3-joueur@example.invalid','{"first_name":"Joueur","last_name":"Choisie"}'::jsonb);

update public.profiles
set role = 'pronostiqueur', status = 'active', updated_at = now()
where id in ('5c100000-0000-0000-0000-000000000001','5c100000-0000-0000-0000-000000000002');

update private.app_feature_flags
set enabled = true, updated_at = now(), updated_by = null
where key = 'sports_management';

insert into public.seasons(id,name,status)
values ('5c200000-0000-0000-0000-000000000001','2108-2109','open');
insert into public.season_players(id,season_id,first_name,last_name,is_goalkeeper,is_active,is_coach,profile_id)
values ('5c700000-0000-0000-0000-000000000001','5c200000-0000-0000-0000-000000000001','Coach','Choisie',false,true,true,'5c100000-0000-0000-0000-000000000001');
insert into public.matches(id,season_id,match_date,match_time,location,planned_duration_minutes,status,match_type,created_by)
values ('5c300000-0000-0000-0000-000000000001','5c200000-0000-0000-0000-000000000001',current_date + 1,'20:00'::time,'domicile',90,'a_venir','amical','5c100000-0000-0000-0000-000000000001');
insert into public.match_live_sessions(match_id,state,planned_duration_minutes,half,elapsed_seconds,running_since,updated_by)
values ('5c300000-0000-0000-0000-000000000001','running',90,1,0,now(),'5c100000-0000-0000-0000-000000000001');

-- Mode 3, le joueur est une personne choisie.
insert into private.club_rules(club_id, key, value)
select club_id, 'live_pilot_mode', 3 from public.profiles where id = '5c100000-0000-0000-0000-000000000001';
insert into private.live_pilot_members(club_id, profile_id)
select club_id, id from public.profiles where id = '5c100000-0000-0000-0000-000000000002';

-- 1. La personne choisie prend la place libre et son score est accepté.
select set_config('request.jwt.claims',
  '{"sub":"5c100000-0000-0000-0000-000000000002","role":"authenticated","aud":"authenticated","session_id":"5c400000-0000-0000-0000-000000000002"}', true);
set local role authenticated;
select lives_ok(
  $$select public.claim_match_live_pilot('5c300000-0000-0000-0000-000000000001',90)$$,
  'la personne choisie prend la place de pilote');
select is(
  (public.coach_adjust_match_live_score('5c300000-0000-0000-0000-000000000001','us',1,null,'5c500000-0000-0000-0000-000000000001') ->> 'score_as_grinta')::integer,
  1,
  'la personne choisie pilote vraiment : son but est accepté');
reset role;

-- 2. Le coach reprend la main quand il veut.
select set_config('request.jwt.claims',
  '{"sub":"5c100000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated","session_id":"5c400000-0000-0000-0000-000000000001"}', true);
set local role authenticated;
select lives_ok(
  $$select public.take_over_match_live_pilot('5c300000-0000-0000-0000-000000000001')$$,
  'le coach reprend la main à la personne choisie');
select is(
  (public.coach_adjust_match_live_score('5c300000-0000-0000-0000-000000000001','us',1,null,'5c500000-0000-0000-0000-000000000002') ->> 'score_as_grinta')::integer,
  2,
  'le coach pilote et son but est accepté');
reset role;

-- 3. La personne choisie ne prend pas la main au coach qui pilote.
select set_config('request.jwt.claims',
  '{"sub":"5c100000-0000-0000-0000-000000000002","role":"authenticated","aud":"authenticated","session_id":"5c400000-0000-0000-0000-000000000002"}', true);
set local role authenticated;
select throws_ok(
  $$select public.take_over_match_live_pilot('5c300000-0000-0000-0000-000000000001')$$,
  '42501', 'Le coach pilote déjà ce Live.',
  'la personne choisie ne prend pas la main au coach actif');
reset role;
select is(
  (select pilot_profile_id from public.match_live_sessions where match_id = '5c300000-0000-0000-0000-000000000001'),
  '5c100000-0000-0000-0000-000000000001'::uuid,
  'le coach reste pilote');

-- 4. Le coach est parti (plus de signal depuis 2 minutes) : la personne choisie prend la main.
update public.match_live_sessions
set pilot_heartbeat_at = now() - interval '2 minutes'
where match_id = '5c300000-0000-0000-0000-000000000001';
select set_config('request.jwt.claims',
  '{"sub":"5c100000-0000-0000-0000-000000000002","role":"authenticated","aud":"authenticated","session_id":"5c400000-0000-0000-0000-000000000002"}', true);
set local role authenticated;
select lives_ok(
  $$select public.take_over_match_live_pilot('5c300000-0000-0000-0000-000000000001')$$,
  'coach déconnecté : la personne choisie peut prendre la main');
reset role;

select * from finish();
rollback;
