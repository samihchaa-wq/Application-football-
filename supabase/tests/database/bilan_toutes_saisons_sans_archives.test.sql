begin;

-- « Stats → Équipe → Toutes » d'un club qui n'a saisi aucun match d'avant
-- l'application : ses matchs joués comptent, il ne voit pas 0 partout.
set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into public.clubs (id, name, short_name, invite_code, status)
values ('b11a0000-0000-0000-0000-0000000000c1', 'Club Sans Archives', 'CSA', 'BHLANZER', 'active'),
       ('b11a0000-0000-0000-0000-0000000000c2', 'Club Voisin', 'VOI', 'BHLANVSN', 'active');
select set_config('app.club_id', 'b11a0000-0000-0000-0000-0000000000c1', true);
insert into auth.users (id, email, raw_user_meta_data)
values ('b11a0000-0000-0000-0000-000000000001', 'bilan-zero@example.invalid', '{"first_name":"Ada"}'::jsonb);
update public.profiles
set club_id = 'b11a0000-0000-0000-0000-0000000000c1', role = 'admin', status = 'active'
where id = 'b11a0000-0000-0000-0000-000000000001';

create function pg_temp.team(p_period text) returns text language sql stable as $$
  select format('j%s v%s n%s d%s %s-%s série %s du %s au %s, écarts %s', matches_played, wins, draws, losses,
    goals_for, goals_against, best_win_streak, best_win_start, best_win_end,
    coalesce(score_margin_distribution::text, 'aucun'))
  from public.v_statistics_team where period_key = p_period;
$$;

select set_config('request.jwt.claims',
  '{"sub":"b11a0000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select is(pg_temp.team('all_time'), 'j0 v0 n0 d0 0-0 série 0 du  au , écarts {}',
  'club tout neuf : le bilan existe et vaut zéro');
reset role;

insert into public.seasons (id, name, status)
values ('b11a0000-0000-0000-0000-000000000011', '2025-2026', 'archived'),
       ('b11a0000-0000-0000-0000-000000000012', '2026-2027', 'open');
insert into public.opponents (id, name) values ('b11a0000-0000-0000-0000-000000000021', 'Voisins FC');
set local session_replication_role = replica;
insert into public.matches (season_id, opponent_id, match_date, match_time, planned_duration_minutes, location, status, score_as_grinta, score_adverse, club_id)
select season::uuid, 'b11a0000-0000-0000-0000-000000000021', day::date, '15:00', 90, 'domicile', 'termine', f, a,
  'b11a0000-0000-0000-0000-0000000000c1'
from (values
  ('b11a0000-0000-0000-0000-000000000011', '2026-05-10', 1, 3),
  ('b11a0000-0000-0000-0000-000000000011', '2026-05-17', 2, 0),
  ('b11a0000-0000-0000-0000-000000000012', '2026-09-06', 4, 1),
  ('b11a0000-0000-0000-0000-000000000012', '2026-09-13', 2, 2)
) played(season, day, f, a);
set local session_replication_role = origin;

set local role authenticated;
select is(pg_temp.team('all_time'),
  'j4 v2 n1 d1 9-6 série 2 du 2026-05-17 au 2026-09-06, écarts {"0": 1, "2": 1, "3": 1, "-2": 1}',
  '« Toutes » additionne les matchs des deux saisons');
select is(pg_temp.team('current'),
  'j2 v1 n1 d0 6-3 série 1 du 2026-09-06 au 2026-09-06, écarts {"0": 1, "3": 1}',
  '« Actuelle » ne change pas');

-- Deux matchs saisis ensuite, l'un d'avant l'application, l'autre joué entre
-- deux matchs de l'application : ils s'additionnent et rejoignent la série.
select lives_ok($$select public.admin_import_historical_matches(jsonb_build_object(
  'format', 'petit-filet-historique', 'version', 1, 'matches', jsonb_build_array(
    jsonb_build_object('date', '2024-10-06', 'opponent', 'Anciens FC', 'score_for', 5, 'score_against', 0,
      'is_home', true, 'match_type', 'championnat', 'present', jsonb_build_array(jsonb_build_object('name', 'Bob Buteur'))),
    jsonb_build_object('date', '2026-08-30', 'opponent', 'Anciens FC', 'score_for', 1, 'score_against', 0,
      'is_home', true, 'match_type', 'championnat', 'present', jsonb_build_array(jsonb_build_object('name', 'Bob Buteur'))))))$$,
  'ajout de deux matchs déjà joués');
select is(pg_temp.team('all_time'),
  'j6 v4 n1 d1 15-6 série 3 du 2026-05-17 au 2026-09-06, écarts {"0": 1, "1": 1, "2": 1, "3": 1, "5": 1, "-2": 1}',
  'les matchs saisis s''additionnent et prolongent la série');
select is((select count(*) from public.v_statistics_team where period_key = 'all_time'), 1::bigint,
  'une seule ligne « Toutes saisons »');

select * from finish();
rollback;
