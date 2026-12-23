begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Un club de plus de 60 comptes enregistre ses résultats comme les autres ; ses
-- badges sont calculés dans la minute au lieu de l'être sur-le-champ.
create temporary table grand_club as
select (public.create_club('Grand club', 'GRD')).id as id;
select set_config('app.club_id', (select id::text from grand_club), true);
insert into auth.users(id, email, raw_user_meta_data, raw_app_meta_data)
select ('7f810000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid,
  'grand-' || n || '@example.invalid',
  jsonb_build_object('first_name', 'Joueur ' || chr(65 + n / 26) || chr(65 + n % 26),
    'last_name', 'Grand'),
  jsonb_build_object('club_id', id)
from grand_club, generate_series(1, 61) n;
update public.profiles
set status = 'active',
    role = case when id = '7f810000-0000-0000-0000-000000000001' then 'admin'
                else 'pronostiqueur' end
where id::text like '7f810000-%';
insert into public.seasons(id, name, status, club_id)
select '7f820000-0000-0000-0000-000000000001', '2090-2091', 'open', id from grand_club;
insert into public.opponents(id, name, club_id)
select '7f830000-0000-0000-0000-000000000001', 'Rivale', id from grand_club;
insert into public.season_players(id, season_id, first_name, last_name, is_goalkeeper,
  is_active, position, profile_id)
select ('7f850000-0000-0000-0000-00000000000' || n)::uuid, '7f820000-0000-0000-0000-000000000001',
  'Joueur ' || chr(65) || chr(65 + n), 'Grand', n = 1, true, n,
  ('7f810000-0000-0000-0000-00000000000' || n)::uuid
from generate_series(1, 2) n;
-- « Une victoire » au lieu de dix, pour ne pas jouer dix matchs.
update public.badges set threshold = 1
where code = 'wins_season__10' and club_id = (select id from grand_club);

select set_config('request.jwt.claims',
  '{"sub":"7f810000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
select set_config('test.match', public.admin_create_match_complete_v3(
  p_season_id => '7f820000-0000-0000-0000-000000000001',
  p_opponent_id => '7f830000-0000-0000-0000-000000000001',
  p_match_date => current_date + 3, p_match_time => time '15:00',
  p_location => 'domicile', p_win => 2, p_draw => 3, p_loss => 4,
  p_squad_size_limit => 14, p_match_type => 'championnat')::text, true);
update public.matches
set kickoff_at = now() - interval '3 hours',
    match_date = ((now() - interval '3 hours') at time zone 'Europe/Paris')::date,
    match_time = ((now() - interval '3 hours') at time zone 'Europe/Paris')::time
where id = current_setting('test.match')::uuid;
create function pg_temp.vainqueurs() returns bigint language sql as $function$
  select count(*) from public.profile_badges owned
  join public.badges badge on badge.id = owned.badge_id
  where badge.club_id = (select id from grand_club) and badge.code = 'wins_season__10';
$function$;

select lives_ok($$
  select public.admin_submit_match_sport_report(
    current_setting('test.match')::uuid, 1, 0,
    (select jsonb_build_object('formation_code', '4-4-2', 'entries', jsonb_agg(
       jsonb_build_object('participant_id', id, 'zone', 'field', 'x', 0.5, 'y', 0.5,
         'sort_order', 1)))
     from public.match_sport_participants
     where match_id = current_setting('test.match')::uuid and season_player_id is not null),
    (select jsonb_build_array(jsonb_build_object('minute', 1, 'team_side', 'as_grinta',
       'scorer_participant_id', min(id::text)))
     from public.match_sport_participants
     where match_id = current_setting('test.match')::uuid and season_player_id is not null),
    null, 0)
$$, 'un club de 61 comptes enregistre son résultat');
select is((select status::text from public.matches
  where id = current_setting('test.match')::uuid), 'termine', 'le match est terminé');
select is((select count(*) from private.badge_recalc_pending
  where club_id = (select id from grand_club)), 1::bigint,
  'le calcul des badges attend la minute suivante');
select is(pg_temp.vainqueurs(), 0::bigint, 'aucun badge pour l’instant');
select private.process_badge_recalc();
select is((select count(*) from private.badge_recalc_pending
  where club_id = (select id from grand_club)), 0::bigint, 'puis il est fait');
select is(pg_temp.vainqueurs(), 2::bigint, 'et les deux vainqueurs ont leur badge');

-- Plus jamais de table oubliée : les fonctions de l'application passent toutes
-- par le rôle club_scope, soumis aux règles d'accès. Une table qu'elles citent
-- sans lui être ouverte refuserait l'opération entière.
select is(
  (select coalesce(string_agg(distinct format('%s (%s)', t.oid::regclass, p.proname), ', '), '')
   from pg_class t
   join pg_proc p on p.prosrc ~ ('\m' || t.relname || '\M')
   where t.relkind in ('r', 'p') and t.relrowsecurity
     and t.relnamespace in ('public'::regnamespace, 'private'::regnamespace)
     and p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
     and p.prosecdef and p.proowner = 'club_scope'::regrole
     and t.relowner <> 'club_scope'::regrole
     and not exists (
       select 1 from pg_policy rule
       where rule.polrelid = t.oid and rule.polpermissive
         and (0 = any(rule.polroles) or 'club_scope'::regrole = any(rule.polroles)))),
  '', 'chaque table citée par une fonction de l’application lui est ouverte');

select * from finish();
rollback;
