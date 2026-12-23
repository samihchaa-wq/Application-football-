begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Corriger un résultat : les badges se calculent avec le compte rendu complet,
-- jamais avec les nouveaux buteurs et l'ancien score.
create temporary table rendu_club as
select (public.create_club('Club du compte rendu', 'RDU')).id as id;
select set_config('app.club_id', (select id::text from rendu_club), true);

insert into auth.users(id, email, raw_user_meta_data, raw_app_meta_data)
select ('7f510000-0000-0000-0000-00000000000' || n)::uuid,
  'rendu-' || n || '@example.invalid',
  jsonb_build_object('first_name', 'Joueur ' || chr(64 + n), 'last_name', 'Rendu'),
  jsonb_build_object('club_id', id)
from rendu_club, generate_series(1, 5) n;
update public.profiles
set status = 'active',
    role = case when id = '7f510000-0000-0000-0000-000000000005' then 'admin'
                else 'pronostiqueur' end
where id::text like '7f510000-%';
insert into public.seasons(id, name, status, club_id)
select '7f520000-0000-0000-0000-000000000001', '2090-2091', 'open', id from rendu_club;
insert into public.opponents(id, name, club_id)
select '7f530000-0000-0000-0000-000000000001', 'Rivale', id from rendu_club;
insert into public.season_players(id, season_id, first_name, last_name,
  is_goalkeeper, is_active, position, profile_id)
select ('7f540000-0000-0000-0000-00000000000' || n)::uuid,
  '7f520000-0000-0000-0000-000000000001', 'Joueur ' || chr(64 + n), 'Rendu', n = 1, true, n,
  ('7f510000-0000-0000-0000-00000000000' || n)::uuid
from generate_series(1, 4) n;
-- « Une victoire » au lieu de dix, pour ne pas jouer dix matchs.
update public.badges set threshold = 1 where code = 'wins_season__10';

select set_config('request.jwt.claims',
  '{"sub":"7f510000-0000-0000-0000-000000000005","role":"authenticated","aud":"authenticated"}',
  true);

select set_config('test.match', public.admin_create_match_complete_v3(
  p_season_id => '7f520000-0000-0000-0000-000000000001',
  p_opponent_id => '7f530000-0000-0000-0000-000000000001',
  p_match_date => current_date + 3, p_match_time => time '15:00',
  p_location => 'domicile', p_win => 2, p_draw => 3, p_loss => 4,
  p_squad_size_limit => 14, p_match_type => 'championnat')::text, true);
-- Le match vient de se finir.
update public.matches
set kickoff_at = now() - interval '3 hours',
    match_date = ((now() - interval '3 hours') at time zone 'Europe/Paris')::date,
    match_time = ((now() - interval '3 hours') at time zone 'Europe/Paris')::time
where id = current_setting('test.match')::uuid;

create function pg_temp.fiche(p_no integer) returns uuid language sql as $function$
  select id from public.match_sport_participants
  where match_id = current_setting('test.match')::uuid
    and season_player_id = ('7f540000-0000-0000-0000-00000000000' || p_no)::uuid;
$function$;
-- Compte rendu : joueurs 1 à p_presents, buts « buteur/passeur » dans l'ordre.
create function pg_temp.rendu(p_presents integer, p_buts text[], p_contre integer)
returns void language sql as $function$
  select public.admin_submit_match_sport_report(
    current_setting('test.match')::uuid, cardinality(p_buts), p_contre,
    (select jsonb_build_object('formation_code', '4-4-2', 'entries',
       jsonb_agg(jsonb_build_object('participant_id', pg_temp.fiche(n),
         'zone', case when n <= p_presents then 'field' else 'not_selected' end,
         'x', case when n <= p_presents then 0.2 * n end,
         'y', case when n <= p_presents then 0.5 end, 'sort_order', n)))
     from generate_series(1, 4) n),
    (select coalesce(jsonb_agg(but order by ordre), '[]'::jsonb) from (
       select n as ordre, jsonb_build_object('minute', n, 'team_side', 'as_grinta',
         'scorer_participant_id', pg_temp.fiche(split_part(p_buts[n], '/', 1)::integer),
         'assist_participant_id', pg_temp.fiche(nullif(split_part(p_buts[n], '/', 2), '')::integer)
       ) as but from generate_series(1, cardinality(p_buts)) n
       union all
       select 50 + n, jsonb_build_object('minute', 50 + n, 'team_side', 'opponent')
       from generate_series(1, p_contre) n
     ) buts),
    'Correction',
    (public.admin_get_match_sport_report(current_setting('test.match')::uuid)
      ->> 'version')::integer);
$function$;
create function pg_temp.ont(p_badge text) returns text language sql as $function$
  select coalesce(string_agg(right(owned.profile_id::text, 1), ',' order by owned.profile_id::text), '')
  from public.profile_badges owned
  join public.badges badge on badge.id = owned.badge_id
  where badge.club_id = (select id from rendu_club)
    and (badge.auto_rule = p_badge or badge.code = p_badge);
$function$;

select pg_temp.rendu(3, array['1/'], 0);
select is(pg_temp.ont('lone_winning_goal'), '1',
  'victoire 1-0 : le seul buteur gagne son badge');
select is(pg_temp.ont('wins_season__10'), '1,2,3',
  'victoire : les trois présents la comptent');

-- 1-0 devient 3-2, avec d'autres buteurs.
select pg_temp.rendu(3, array['2/3', '3/2', '1/'], 2);
select is(pg_temp.ont('lone_winning_goal'), '1',
  'corrigé en 3-2 : aucun nouveau buteur ne gagne le badge du 1-0');
select is(pg_temp.ont('one_two'), '2,3',
  'les badges du nouveau compte rendu sont bien donnés, passes comprises');

-- 3-2 devient 0-1, avec le joueur 4 en plus : il n'a pas gagné ce match.
select pg_temp.rendu(4, array[]::text[], 1);
select is(pg_temp.ont('wins_season__10'), '1,2,3',
  'un joueur ajouté à un match finalement perdu ne gagne pas de victoire');
select is((select count(*) from private.badge_unlock_push_queue queued
  where queued.profile_id = '7f510000-0000-0000-0000-000000000004'), 0::bigint,
  'et ne reçoit pas de notification de badge');
select is(current_setting('app.badges_en_attente', true), 'off',
  'le calcul des badges est bien rouvert après le compte rendu');

select * from finish();
rollback;
