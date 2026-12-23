begin;
-- Fonctions retirées aux comptes connectés par la migration 20261217000000 :
-- ce test s'en sert comme outil de préparation, il leur redonne le droit dans
-- sa propre transaction (annulée à la fin).
do $grant$ declare r record; begin
  for r in select p.oid::regprocedure as sig from pg_proc p
    where (p.pronamespace::regnamespace::text, p.proname) in (('public','get_match_live_timeline'))
  loop execute format('grant execute on function %s to authenticated', r.sig); end loop;
end $grant$;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- ---------------------------------------------------------------------------
-- 1. Deux téléphones, même compte : un seul pilote réel.
-- ---------------------------------------------------------------------------
insert into auth.users(id,email,raw_user_meta_data) values
('4a100000-0000-0000-0000-000000000001','live-pilot-admin@example.invalid','{"first_name":"Live","last_name":"Pilot"}'::jsonb),
('4a100000-0000-0000-0000-000000000002','live-pilot-viewer@example.invalid','{"first_name":"Live","last_name":"Viewer"}'::jsonb),
('4a100000-0000-0000-0000-000000000003','live-pilot-other-admin@example.invalid','{"first_name":"Live","last_name":"Admin"}'::jsonb);

update public.profiles
set role=case when id='4a100000-0000-0000-0000-000000000002' then 'pronostiqueur' else 'admin' end,
    status='active',updated_at=now()
where id in (
  '4a100000-0000-0000-0000-000000000001',
  '4a100000-0000-0000-0000-000000000002',
  '4a100000-0000-0000-0000-000000000003'
);

update private.app_feature_flags
set enabled=true,updated_at=now(),updated_by='4a100000-0000-0000-0000-000000000001'
where key='sports_management';

insert into public.seasons(id,name,status)
values('4a200000-0000-0000-0000-000000000001','2104-2105','open');

-- Réglage « coach seulement » (le défaut du club est « coach et administrateurs »
-- depuis LG4) : ce test vérifie le cas où seul le coach pilote.
insert into private.club_rules(club_id, key, value)
select club_id, 'live_pilot_mode', 0 from public.profiles
where id = '4a100000-0000-0000-0000-000000000001';

-- Le pilote est le coach de la saison ; l'autre administrateur ne l'est pas.
insert into public.season_players(
  id,season_id,first_name,last_name,is_goalkeeper,is_active,is_coach,profile_id
) values (
  '4a700000-0000-0000-0000-000000000001',
  '4a200000-0000-0000-0000-000000000001',
  'Live','Coach',false,true,true,
  '4a100000-0000-0000-0000-000000000001'
);

insert into public.matches(
  id,season_id,match_date,match_time,location,planned_duration_minutes,status,
  match_type,created_by
) values (
  '4a300000-0000-0000-0000-000000000001',
  '4a200000-0000-0000-0000-000000000001',
  current_date + 1,'20:00'::time,'domicile',90,'a_venir','amical',
  '4a100000-0000-0000-0000-000000000001'
);

insert into public.match_live_sessions(
  match_id,state,planned_duration_minutes,half,elapsed_seconds,running_since,
  updated_by
) values (
  '4a300000-0000-0000-0000-000000000001','running',90,1,0,now(),
  '4a100000-0000-0000-0000-000000000001'
);

-- Seul le coach pilote : un administrateur ou un joueur reste spectateur.
select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000003","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000031"}',
  true
);
set local role authenticated;
select throws_ok(
  $$select public.claim_match_live_pilot('4a300000-0000-0000-0000-000000000001',90)$$,
  '42501',
  'Seul le coach peut piloter le Live.',
  'un administrateur qui n’est pas coach ne peut pas piloter'
);
select throws_ok(
  $$select public.take_over_match_live_pilot('4a300000-0000-0000-0000-000000000001')$$,
  '42501',
  'Seul le coach peut piloter le Live.',
  'un administrateur qui n’est pas coach ne peut pas prendre la main'
);
reset role;

select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000002","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000032"}',
  true
);
set local role authenticated;
select throws_ok(
  $$select public.claim_match_live_pilot('4a300000-0000-0000-0000-000000000001',90)$$,
  '42501',
  'Seul le coach peut piloter le Live.',
  'un joueur ne peut pas piloter'
);
reset role;

select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000001"}',
  true
);
set local role authenticated;
select lives_ok(
  $$select public.claim_match_live_pilot('4a300000-0000-0000-0000-000000000001',90)$$,
  'le téléphone A prend la place de pilote'
);
select ok(
  (public.get_match_live_state('4a300000-0000-0000-0000-000000000001')->>'pilot_is_me')::boolean,
  'le téléphone A se voit pilote'
);
select ok(
  not (public.get_match_live_state('4a300000-0000-0000-0000-000000000001') ? 'pilot_session_id'),
  'l’identifiant technique de la connexion pilote n’est jamais exposé'
);
reset role;

select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000002"}',
  true
);
set local role authenticated;
select ok(
  (public.claim_match_live_pilot('4a300000-0000-0000-0000-000000000001',90)->>'pilot_active')::boolean
  and not (public.get_match_live_state('4a300000-0000-0000-0000-000000000001')->>'pilot_is_me')::boolean,
  'le téléphone B voit que la place est occupée sans la voler'
);
select ok(
  (public.take_over_match_live_pilot('4a300000-0000-0000-0000-000000000001')->>'pilot_is_me')::boolean,
  'Prendre la main transfère la place au téléphone B'
);
-- PJ2 : le téléphone A a fermé sa page sans quitter (signe de vie vieux de
-- 30 s) : le même compte sur le téléphone B reprend la place sans attendre 60 s.
reset role;
update public.match_live_sessions
set pilot_heartbeat_at=now()-interval '30 seconds'
where match_id='4a300000-0000-0000-0000-000000000001';
select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000001"}',
  true
);
set local role authenticated;
select ok(
  not (public.get_match_live_state('4a300000-0000-0000-0000-000000000001')->>'pilot_active')::boolean,
  'même compte, signe de vie vieux de 30 s : la place est vue libre'
);
select ok(
  (public.claim_match_live_pilot('4a300000-0000-0000-0000-000000000001',90)->>'pilot_is_me')::boolean,
  'même compte, signe de vie vieux de 30 s : reprise directe'
);
reset role;
select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000002"}',
  true
);
set local role authenticated;
select ok(
  (public.take_over_match_live_pilot('4a300000-0000-0000-0000-000000000001')->>'pilot_is_me')::boolean,
  'le téléphone B reprend la main pour la suite du test'
);
reset role;

select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000001"}',
  true
);
set local role authenticated;
select throws_ok(
  $$select public.coach_set_match_live_clock_state('4a300000-0000-0000-0000-000000000001','pause',null)$$,
  '42501',
  'Tu ne pilotes pas ce Live.',
  'l’ancien téléphone ne peut plus modifier le Live'
);
reset role;

update public.match_live_sessions
set pilot_heartbeat_at=now()-interval '61 seconds'
where match_id='4a300000-0000-0000-0000-000000000001';

select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000001"}',
  true
);
set local role authenticated;
select ok(
  (public.claim_match_live_pilot('4a300000-0000-0000-0000-000000000001',90)->>'pilot_is_me')::boolean,
  'après environ une minute sans signal, un autre téléphone peut reprendre'
);
select ok(
  not (public.release_match_live_pilot('4a300000-0000-0000-0000-000000000001')->>'pilot_active')::boolean,
  'quitter volontairement libère immédiatement la place'
);
-- Tour de pilote : il dit à un téléphone resté sans réseau si un autre a piloté
-- depuis, donc si les buts qu'il a gardés ont pu être notés sans lui.
select set_config(
  'test.pilot_turn',
  public.get_match_live_state('4a300000-0000-0000-0000-000000000001')->>'pilot_turn',
  true
);
select is(
  public.claim_match_live_pilot('4a300000-0000-0000-0000-000000000001',90)->>'pilot_turn',
  current_setting('test.pilot_turn'),
  'le même téléphone qui reprend la place reste dans le même tour'
);
reset role;
select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000002"}',
  true
);
set local role authenticated;
select is(
  (public.take_over_match_live_pilot('4a300000-0000-0000-0000-000000000001')->>'pilot_turn')::integer,
  current_setting('test.pilot_turn')::integer + 1,
  'un autre téléphone qui prend la main ouvre un nouveau tour'
);
select is(
  (public.release_match_live_pilot('4a300000-0000-0000-0000-000000000001')->>'pilot_turn')::integer,
  current_setting('test.pilot_turn')::integer + 1,
  'son départ n’efface pas la trace de son passage'
);
select ok(
  not (public.get_match_live_state('4a300000-0000-0000-0000-000000000001') ? 'last_pilot_session_id'),
  'l’identifiant technique du dernier pilote n’est pas exposé non plus'
);
reset role;

-- ---------------------------------------------------------------------------
-- 2. Composition publiée visible avant qu’un coach ouvre le mode Piloter.
-- ---------------------------------------------------------------------------
insert into public.opponents(id,name)
values('4a500000-0000-0000-0000-000000000001','Published XI FC');

select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000003"}',
  true
);
set local role authenticated;
select set_config(
  'test.live_published_match',
  public.admin_create_match_complete(
    '4a200000-0000-0000-0000-000000000001',
    '4a500000-0000-0000-0000-000000000001',
    ((now()+interval '4 days') at time zone 'Europe/Paris')::date,
    ((now()+interval '4 days') at time zone 'Europe/Paris')::time,
    'domicile',2.10,3.20,2.90,null,null,false,'amical',null
  )::text,
  true
);
reset role;

insert into public.match_compositions(
  match_id,formation_code,status,version,has_unpublished_changes,published_at,
  published_by,last_modified_by
) values (
  current_setting('test.live_published_match')::uuid,
  '4-2-1-3','published',1,false,now(),
  '4a100000-0000-0000-0000-000000000001',
  '4a100000-0000-0000-0000-000000000001'
);

insert into public.match_composition_publications(
  match_id,version,formation_code,snapshot,publication_kind,published_by
) values (
  current_setting('test.live_published_match')::uuid,
  1,
  '4-2-1-3',
  jsonb_build_object(
    'match_id',current_setting('test.live_published_match'),
    'formation_code','4-2-1-3',
    'status','published',
    'version',1,
    'has_unpublished_changes',false,
    'squad_size_exception_approved',false,
    'entries',jsonb_build_array(
      jsonb_build_object(
        'participant_id','4a600000-0000-0000-0000-000000000001',
        'display_name','Joueur publié',
        'is_goalkeeper',false,
        'zone','bench',
        'sort_order',0,
        'availability_status','available',
        'convocation_status','convoked',
        'selection_status','substitute'
      )
    )
  ),
  'initial',
  '4a100000-0000-0000-0000-000000000001'
);

select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000002","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000004"}',
  true
);
set local role authenticated;
select ok(
  not (public.get_match_live_state(current_setting('test.live_published_match')::uuid)->>'session_exists')::boolean
  and public.get_match_live_state(current_setting('test.live_published_match')::uuid)->'lineup'->>'formation_code'='4-2-1-3',
  'un spectateur reçoit la dernière composition publiée même sans session Live'
);
reset role;

update public.match_compositions
set status='draft',has_unpublished_changes=true
where match_id=current_setting('test.live_published_match')::uuid;

select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000002","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000004"}',
  true
);
set local role authenticated;
select ok(
  public.get_match_live_state(current_setting('test.live_published_match')::uuid)->'lineup' is null,
  'un brouillon n’est jamais exposé avant la création de la session Live'
);
reset role;

-- ---------------------------------------------------------------------------
-- 3. created_at dans l’après-match et notification de coup d’envoi.
-- ---------------------------------------------------------------------------
insert into public.matches(
  id,season_id,match_date,match_time,location,planned_duration_minutes,status,
  match_type,created_by
) values (
  '4a300000-0000-0000-0000-000000000002',
  '4a200000-0000-0000-0000-000000000001',
  current_date + 2,'20:00'::time,'domicile',90,'a_venir','amical',
  '4a100000-0000-0000-0000-000000000001'
),(
  '4a300000-0000-0000-0000-000000000003',
  '4a200000-0000-0000-0000-000000000001',
  current_date + 3,'20:00'::time,'domicile',90,'a_venir','amical',
  '4a100000-0000-0000-0000-000000000001'
);

insert into public.match_live_sessions(
  match_id,state,planned_duration_minutes,half,elapsed_seconds,running_since,
  exported,exported_at,updated_by
) values (
  '4a300000-0000-0000-0000-000000000002','finished',90,2,5400,null,
  true,now(),'4a100000-0000-0000-0000-000000000001'
),(
  '4a300000-0000-0000-0000-000000000003','not_started',90,1,0,null,
  false,null,'4a100000-0000-0000-0000-000000000001'
);

insert into public.match_live_events(
  match_id,event_type,minute,half,score_adverse_after,created_by,created_at
) values
('4a300000-0000-0000-0000-000000000002','goal_them',12,1,1,'4a100000-0000-0000-0000-000000000001',now()-interval '2 seconds'),
('4a300000-0000-0000-0000-000000000002','goal_them',12,1,2,'4a100000-0000-0000-0000-000000000001',now()-interval '1 second');

select set_config(
  'request.jwt.claims',
  '{"sub":"4a100000-0000-0000-0000-000000000002","role":"authenticated","aud":"authenticated","session_id":"4a400000-0000-0000-0000-000000000004"}',
  true
);
set local role authenticated;
select ok(
  (public.get_match_live_timeline('4a300000-0000-0000-0000-000000000002')->'events'->0) ? 'created_at'
  and (public.get_match_live_timeline('4a300000-0000-0000-0000-000000000002')->'events'->1) ? 'created_at',
  'l’après-match reçoit created_at pour distinguer deux validations dans la même minute'
);
reset role;

insert into public.match_live_notification_subscriptions(match_id,profile_id)
values(
  '4a300000-0000-0000-0000-000000000003',
  '4a100000-0000-0000-0000-000000000002'
);

update public.match_live_sessions
set state='running',running_since=now(),started_at=now(),updated_at=now()
where match_id='4a300000-0000-0000-0000-000000000003';

select is(
  (select count(*)::integer
   from private.match_live_notification_events
   where match_id='4a300000-0000-0000-0000-000000000003'
     and kind='kickoff'),
  1,
  'le coup d’envoi crée exactement une notification Live'
);

select ok(
  has_function_privilege('authenticated','public.claim_match_live_pilot(uuid,integer)','EXECUTE')
  and has_function_privilege('authenticated','public.take_over_match_live_pilot(uuid)','EXECUTE')
  and not has_function_privilege('anon','public.claim_match_live_pilot(uuid,integer)','EXECUTE'),
  'les commandes de pilotage sont réservées aux utilisateurs authentifiés'
);

select * from finish();
rollback;
