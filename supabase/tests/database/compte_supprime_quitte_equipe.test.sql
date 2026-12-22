begin;

-- Un compte supprimé quitte l'équipe : sa fiche sort de l'effectif, sa place
-- se libère sur les matchs à venir (le suivant de la liste d'attente monte),
-- et ses matchs déjà joués ne bougent pas.
grant execute on function public.create_match_with_odds_and_sport_limit(uuid,uuid,date,time without time zone,text,numeric,numeric,numeric,integer) to authenticated;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select vault.create_secret('test-token', 'push_internal_token')
where not exists (
  select 1 from vault.secrets secret where secret.name = 'push_internal_token'
);
update private.app_feature_flags set enabled = false where key = 'notifications_paused';

insert into auth.users (id, email, raw_user_meta_data)
values
  ('c5a10000-0000-0000-0000-000000000001', 'depart-admin@example.invalid', '{"first_name":"Admin"}'::jsonb),
  ('c5a10000-0000-0000-0000-000000000002', 'depart-alice@example.invalid', '{"first_name":"Alice"}'::jsonb),
  ('c5a10000-0000-0000-0000-000000000003', 'depart-bruno@example.invalid', '{"first_name":"Bruno"}'::jsonb),
  ('c5a10000-0000-0000-0000-000000000004', 'depart-chloe@example.invalid', '{"first_name":"Chloé"}'::jsonb),
  ('c5a10000-0000-0000-0000-000000000005', 'depart-damien@example.invalid', '{"first_name":"Damien"}'::jsonb),
  ('c5a10000-0000-0000-0000-000000000006', 'depart-coach@example.invalid', '{"first_name":"Enzo"}'::jsonb);
update public.profiles
set role = case when id = 'c5a10000-0000-0000-0000-000000000001' then 'admin' else 'pronostiqueur' end,
    status = 'active',
    notify_admin_availability_change = true
where id between 'c5a10000-0000-0000-0000-000000000001' and 'c5a10000-0000-0000-0000-000000000006';

insert into public.seasons (id, name, status)
values ('c5a20000-0000-0000-0000-000000000001', '2613-2614', 'open');
insert into public.opponents (id, name)
values ('c5a30000-0000-0000-0000-000000000001', 'Départ FC');

insert into public.season_players (
  id, season_id, first_name, last_name, is_goalkeeper, is_active, is_coach, position, profile_id
)
values
  ('c5a40000-0000-0000-0000-000000000001', 'c5a20000-0000-0000-0000-000000000001', 'Alice', 'Ordre', false, true, false, 1, 'c5a10000-0000-0000-0000-000000000002'),
  ('c5a40000-0000-0000-0000-000000000002', 'c5a20000-0000-0000-0000-000000000001', 'Bruno', 'Ordre', false, true, false, 2, 'c5a10000-0000-0000-0000-000000000003'),
  ('c5a40000-0000-0000-0000-000000000003', 'c5a20000-0000-0000-0000-000000000001', 'Chloé', 'Ordre', false, true, false, 3, 'c5a10000-0000-0000-0000-000000000004'),
  ('c5a40000-0000-0000-0000-000000000004', 'c5a20000-0000-0000-0000-000000000001', 'Damien', 'Ordre', false, true, false, 4, 'c5a10000-0000-0000-0000-000000000005'),
  ('c5a40000-0000-0000-0000-000000000005', 'c5a20000-0000-0000-0000-000000000001', 'Enzo', 'Ordre', false, true, true, 5, 'c5a10000-0000-0000-0000-000000000006');
insert into public.sport_waitlist_entries (season_id, season_player_id, position, source, created_by, updated_by)
select player.season_id, player.id, player.position, 'manual',
  'c5a10000-0000-0000-0000-000000000001', 'c5a10000-0000-0000-0000-000000000001'
from public.season_players player
where player.season_id = 'c5a20000-0000-0000-0000-000000000001' and not player.is_coach;

update private.app_feature_flags
set enabled = true, updated_at = now(), updated_by = 'c5a10000-0000-0000-0000-000000000001'
where key = 'sports_management';

-- Deux matchs, deux places chacun. Le premier sera joué, le second à venir.
select set_config('request.jwt.claims',
  '{"sub":"c5a10000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select set_config('test.joue', public.create_match_with_odds_and_sport_limit(
  'c5a20000-0000-0000-0000-000000000001', 'c5a30000-0000-0000-0000-000000000001',
  ((now() + interval '2 days') at time zone 'Europe/Paris')::date,
  ((now() + interval '2 days') at time zone 'Europe/Paris')::time,
  'domicile', 2.10, 3.20, 2.90, 2)::text, true);
select set_config('test.avenir', public.create_match_with_odds_and_sport_limit(
  'c5a20000-0000-0000-0000-000000000001', 'c5a30000-0000-0000-0000-000000000001',
  ((now() + interval '4 days') at time zone 'Europe/Paris')::date,
  ((now() + interval '4 days') at time zone 'Europe/Paris')::time,
  'domicile', 2.10, 3.20, 2.90, 2)::text, true);
reset role;

update public.match_sport_participants
set availability_status = 'available', availability_updated_at = now()
where match_id in (current_setting('test.joue')::uuid, current_setting('test.avenir')::uuid);
select private.recompute_match_convocations_internal(current_setting('test.joue')::uuid, false);
select private.recompute_match_convocations_internal(current_setting('test.avenir')::uuid, false);

set local session_replication_role = replica;
update public.matches
set status = 'termine', kickoff_at = now() - interval '2 days',
    match_date = ((now() - interval '2 days') at time zone 'Europe/Paris')::date,
    score_as_grinta = 1, score_adverse = 0
where id = current_setting('test.joue')::uuid;
set local session_replication_role = origin;

create function pg_temp.effectif(p_match uuid) returns text
language sql stable as $$
  select string_agg(player.position || ':' || participant.availability_status
    || ':' || participant.convocation_status || ':' || participant.is_eligible, ' ' order by player.position)
  from public.match_sport_participants participant
  join public.season_players player on player.id = participant.season_player_id
  where participant.match_id = p_match;
$$;

select is(
  pg_temp.effectif(current_setting('test.avenir')::uuid),
  '1:available:not_convoked:true 2:available:not_convoked:true 3:available:convoked:true '
    || '4:available:convoked:true 5:available:convoked:false',
  'avant : Chloé et Damien convoqués, Alice et Bruno en attente, le coach hors rotation'
);
select set_config('test.joue_avant', pg_temp.effectif(current_setting('test.joue')::uuid), true);

-- Damien puis le coach suppriment leur compte.
select set_config('request.jwt.claims', '', true);
select lives_ok(
  $$select private.prepare_profile_for_hard_deletion('c5a10000-0000-0000-0000-000000000005')$$,
  'la suppression de Damien est préparée');
delete from public.profiles where id = 'c5a10000-0000-0000-0000-000000000005';
select lives_ok(
  $$select private.prepare_profile_for_hard_deletion('c5a10000-0000-0000-0000-000000000006')$$,
  'la suppression du coach est préparée');
delete from public.profiles where id = 'c5a10000-0000-0000-0000-000000000006';

select is(
  (select string_agg(first_name || ' ' || last_name || ':' || is_active, ', ' order by position)
   from public.season_players
   where season_id = 'c5a20000-0000-0000-0000-000000000001' and position >= 4),
  'Ancien joueur:false, Ancien joueur 2:false',
  'les deux fiches restent pour l''historique, mais hors de l''effectif');
select is(
  pg_temp.effectif(current_setting('test.avenir')::uuid),
  '1:available:not_convoked:true 2:available:convoked:true 3:available:convoked:true '
    || '4:absent:not_applicable:false',
  'match à venir : la place de Damien revient à Bruno, le coach n''y est plus');
select is(
  pg_temp.effectif(current_setting('test.joue')::uuid),
  current_setting('test.joue_avant'),
  'match joué : rien ne bouge');
select is(
  (select count(*)::int from public.sport_waitlist_entries
   where season_player_id in ('c5a40000-0000-0000-0000-000000000004', 'c5a40000-0000-0000-0000-000000000005')),
  0, 'ils ne sont plus dans la liste d''attente');
select ok(
  exists (
    select 1 from net.http_request_queue queue
    where convert_from(queue.body, 'UTF8')::jsonb ->> 'message' like '%Damien est passé de présent à absent%'
  ),
  'les administrateurs qui suivent les présences sont prévenus');

-- Ce que voit l'administrateur, et un match créé après coup.
select set_config('request.jwt.claims',
  '{"sub":"c5a10000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select is(
  (select string_agg(player ->> 'first_name', ', ' order by player ->> 'first_name')
   from jsonb_array_elements(
     public.get_match_availability_board(current_setting('test.avenir')::uuid) -> 'players') player),
  'Alice, Bruno, Chloé',
  'le tableau des présences ne montre plus d''« Ancien joueur »');
select set_config('test.nouveau', public.create_match_with_odds_and_sport_limit(
  'c5a20000-0000-0000-0000-000000000001', 'c5a30000-0000-0000-0000-000000000001',
  ((now() + interval '9 days') at time zone 'Europe/Paris')::date,
  ((now() + interval '9 days') at time zone 'Europe/Paris')::time,
  'domicile', 2.10, 3.20, 2.90, 2)::text, true);
reset role;
select is(
  (select count(*)::int from public.match_sport_participants
   where match_id = current_setting('test.nouveau')::uuid),
  3, 'un match créé ensuite ne les reprend pas');

select * from finish();
rollback;
