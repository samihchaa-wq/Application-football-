begin;
set local search_path = public, extensions, pg_catalog;
select plan(9);

-- Un club de 40 joueurs : le travail du serveur ne doit pas grandir avec le
-- nombre de joueurs, et une réponse ne doit envoyer qu'un message.
insert into auth.users(id, email, raw_user_meta_data)
select ('f0a10000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid,
  'foule-' || n || '@example.invalid',
  jsonb_build_object('first_name', 'Foule' || translate(n::text, '0123456789', 'abcdefghij'))
from generate_series(0, 40) n;
update public.profiles
set status = 'active',
    role = case when id = 'f0a10000-0000-4000-8000-000000000000' then 'admin' else 'pronostiqueur' end
where id::text like 'f0a10000-%';
update private.app_feature_flags set enabled = true where key = 'sports_management';

insert into public.seasons(id, name, status)
values ('f0a20000-0000-4000-8000-000000000001', '2103-2104', 'open');
insert into public.opponents(id, name)
values ('f0a30000-0000-4000-8000-000000000001', 'Foule FC');
insert into public.season_players(
  id, season_id, first_name, last_name, is_active, position, profile_id, is_coach
)
select ('f0a40000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid,
  'f0a20000-0000-4000-8000-000000000001',
  'Foule' || translate(n::text, '0123456789', 'abcdefghij'), 'Test', true, n + 1,
  ('f0a10000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid, n = 0
from generate_series(0, 40) n;

create function pg_temp.comme(p_n integer) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', 'f0a10000-0000-4000-8000-' || lpad(p_n::text, 12, '0'),
    'role', 'authenticated', 'aud', 'authenticated')::text, true);
$$;

select pg_temp.comme(0);
select set_config('test.foule', public.admin_create_match_complete_v3(
  'f0a20000-0000-4000-8000-000000000001', 'f0a30000-0000-4000-8000-000000000001',
  (now() at time zone 'Europe/Paris')::date + 3, '21:00'::time, 'domicile',
  2.0, 3.0, 4.0, 16)::text, true);

create function pg_temp.repond(p_n integer, p_reponse text) returns void
language plpgsql as $$
begin
  perform pg_temp.comme(p_n);
  perform public.set_my_match_availability(
    current_setting('test.foule')::uuid, p_reponse, null);
end;
$$;
select pg_temp.repond(n, 'available') from generate_series(1, 30) n;

create temporary table avant(revision bigint, sport bigint, lectures bigint);
create function pg_temp.lectures() returns bigint language sql as $$
  select coalesce(sum(calls), 0)::bigint from pg_stat_xact_user_functions
  where schemaname = 'private' and funcname = 'club_rule';
$$;
set local track_functions = 'all';

insert into avant select revision, sports_revision, pg_temp.lectures()
from public.shared_data_change_signals where key = 'global';
select pg_temp.repond(31, 'available');
select results_eq(
  $$select s.revision - a.revision, s.sports_revision - a.sport
    from public.shared_data_change_signals s, avant a where s.key = 'global'$$,
  $$values (1::bigint, 1::bigint)$$,
  'une réponse envoie un seul message, sportif, à chaque téléphone'
);
select cmp_ok(pg_temp.lectures() - (select lectures from avant), '<', 15::bigint,
  'répondre ne relit pas la règle de la liste d''attente pour chaque joueur');

update avant set lectures = pg_temp.lectures();
select ok(jsonb_array_length(public.get_match_availability_board(
  current_setting('test.foule')::uuid) -> 'players') = 41, 'les présences montrent tout le club');
select cmp_ok(pg_temp.lectures() - (select lectures from avant), '<', 15::bigint,
  'afficher les présences ne la relit pas non plus');

-- Un geste qui touche au sport puis au reste annonce bien les deux.
update avant set (revision, sport) = (
  select revision, sports_revision from public.shared_data_change_signals where key = 'global');
do $$ begin
  insert into public.guest_players(first_name, created_by, updated_by)
  values ('Foule', 'f0a10000-0000-4000-8000-000000000000', 'f0a10000-0000-4000-8000-000000000000');
  insert into public.opponents(name) values ('Foule deux');
  insert into public.opponents(name) values ('Foule trois');
end; $$;
select results_eq(
  $$select s.revision - a.revision, s.sports_revision - a.sport
    from public.shared_data_change_signals s, avant a where s.key = 'global'$$,
  $$values (2::bigint, 1::bigint)$$,
  'deux natures de changement restent deux messages'
);

-- Les rangs restent ceux de la règle d'origine, dans les trois modes.
create function pg_temp.ecarts() returns bigint language sql as $$
  select count(*)
  from public.match_sport_participants p
  left join public.sport_waitlist_entries e on e.season_player_id = p.season_player_id
  left join private.match_waitlist_positions(p.match_id) r on r.season_player_id = p.season_player_id
  where p.match_id = current_setting('test.foule')::uuid
    and r.waitlist_position is distinct from
      private.match_waitlist_position(p.match_id, p.season_player_id, e.position);
$$;
update public.sport_waitlist_entries set manual_waitlist_count = position % 3
where season_id = 'f0a20000-0000-4000-8000-000000000001';
select is(pg_temp.ecarts(), 0::bigint, 'mêmes rangs dans la rotation d''origine');
select pg_temp.comme(0);
select public.admin_set_club_rule('waitlist_mode', 1);
select is(pg_temp.ecarts(), 0::bigint, 'mêmes rangs par ordre d''arrivée');
select public.admin_set_club_rule('waitlist_priority_enabled', 0);
select is(pg_temp.ecarts(), 0::bigint, 'mêmes rangs par ordre d''arrivée, sans les +1');
select is(
  (select count(*) from public.match_sport_participants
   where match_id = current_setting('test.foule')::uuid and convocation_status = 'convoked'),
  16::bigint, 'la limite de convoqués est tenue');

select * from finish();
rollback;
