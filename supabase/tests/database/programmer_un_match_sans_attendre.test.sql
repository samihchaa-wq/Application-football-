begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Programmer un match crée une ligne de pronostic vide par compte : aucun badge
-- ne peut en sortir, donc rien n'est recalculé. Les badges de pronostic se
-- gagnent toujours à la fin du match.
create temporary table prog_club as
select (public.create_club('Club du programme', 'PRG')).id as id;
select set_config('app.club_id', (select id::text from prog_club), true);
insert into auth.users(id, email, raw_user_meta_data, raw_app_meta_data)
select ('7f710000-0000-0000-0000-00000000000' || n)::uuid,
  'prog-' || n || '@example.invalid',
  jsonb_build_object('first_name', 'Joueur ' || chr(64 + n), 'last_name', 'Prog'),
  jsonb_build_object('club_id', id)
from prog_club, generate_series(1, 2) n;
update public.profiles set status = 'active',
  role = case when id = '7f710000-0000-0000-0000-000000000002' then 'admin' else 'pronostiqueur' end
where id::text like '7f710000-%';
insert into public.seasons(id, name, status, club_id)
select '7f720000-0000-0000-0000-000000000001', '2090-2091', 'open', id from prog_club;
insert into public.opponents(id, name, club_id)
select '7f730000-0000-0000-0000-000000000001', 'Rivale', id from prog_club;

-- Un badge témoin est dû dès le départ (zéro match joué) mais pas encore donné :
-- il n'apparaît que si les badges sont recalculés.
set local session_replication_role = replica;
update public.badges set threshold = 0
where code = 'matches_played__50' and club_id = (select id from prog_club);
set local session_replication_role = origin;
create function pg_temp.a(p_metric text) returns boolean language sql as $function$
  select exists (select 1 from public.profile_badges owned
    join public.badges badge on badge.id = owned.badge_id
    where owned.profile_id = '7f710000-0000-0000-0000-000000000001'
      and badge.metric = p_metric);
$function$;
select is((select count(*) from public.badges where metric = 'matches_played' and threshold = 0),
  1::bigint, 'le badge témoin existe');

select set_config('request.jwt.claims',
  '{"sub":"7f710000-0000-0000-0000-000000000002","role":"authenticated","aud":"authenticated"}', true);
select set_config('test.match', public.admin_create_match_complete_v3(
  p_season_id => '7f720000-0000-0000-0000-000000000001',
  p_opponent_id => '7f730000-0000-0000-0000-000000000001',
  p_match_date => current_date + 3, p_match_time => time '15:00',
  p_location => 'domicile', p_win => 2, p_draw => 3, p_loss => 4,
  p_squad_size_limit => 14, p_match_type => 'championnat')::text, true);
select is((select count(*) from public.match_predictions
  where match_id = current_setting('test.match')::uuid and not is_filled), 2::bigint,
  'programmer un match prépare toujours le pronostic de chacun');
select ok(not pg_temp.a('matches_played'),
  'mais ne recalcule pas les badges du club');

select set_config('request.jwt.claims',
  '{"sub":"7f710000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
select public.save_match_prediction(current_setting('test.match')::uuid, 0, 2);
select ok(not pg_temp.a('matches_played') and not pg_temp.a('bet_against_grinta'),
  'enregistrer un pronostic non plus');

update public.matches
set kickoff_at = now() - interval '3 hours',
    match_date = ((now() - interval '3 hours') at time zone 'Europe/Paris')::date,
    match_time = ((now() - interval '3 hours') at time zone 'Europe/Paris')::time
where id = current_setting('test.match')::uuid;
update public.matches set status = 'termine', score_as_grinta = 1, score_adverse = 3
where id = current_setting('test.match')::uuid;
select ok(pg_temp.a('bet_against_grinta'),
  'à la fin du match, le pronostic juste donne toujours son badge');

select * from finish();
rollback;
