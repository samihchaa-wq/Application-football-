begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Un club arrive en cours de saison et ajoute ses matchs déjà joués : ils
-- comptent dans la saison de leur date, une seule fois, partout pareil.

insert into public.clubs (id, name, short_name, invite_code, status)
values ('de110000-0000-0000-0000-0000000000c1', 'Club Décembre', 'DEC', 'DECEMBRE', 'active'),
       ('de110000-0000-0000-0000-0000000000c2', 'Club Voisin', 'VOI', 'VDXSXNAB', 'active');

select set_config('app.club_id', 'de110000-0000-0000-0000-0000000000c1', true);

insert into auth.users(id, email, raw_user_meta_data)
values
  ('de110000-0000-0000-0000-000000000001', 'dec-admin@example.invalid', '{"first_name":"Ada","last_name":"Admin"}'::jsonb),
  ('de110000-0000-0000-0000-000000000002', 'dec-buteur@example.invalid', '{"first_name":"Bob","last_name":"Buteur"}'::jsonb);
update public.profiles
set club_id = 'de110000-0000-0000-0000-0000000000c1',
    role = case when id = 'de110000-0000-0000-0000-000000000001' then 'admin' else 'pronostiqueur' end,
    status = 'active'
where id in ('de110000-0000-0000-0000-000000000001', 'de110000-0000-0000-0000-000000000002');

create or replace function pg_temp.as_admin() returns text language sql as $function$
  select set_config('request.jwt.claims',
    '{"sub":"de110000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
$function$;

create or replace function pg_temp.past(p_date date, p_opponent text, p_for int, p_against int, p_present text[], p_scorer text default null, p_goals int default null, p_motm text default null)
returns jsonb language sql stable as $function$
  select jsonb_strip_nulls(jsonb_build_object(
    'date', p_date, 'opponent', p_opponent, 'score_for', p_for, 'score_against', p_against,
    'is_home', true, 'match_type', 'championnat',
    'present', (select jsonb_agg(jsonb_build_object('name', n)) from unnest(p_present) n),
    'scorers', case when p_scorer is not null then jsonb_build_array(jsonb_build_object('name', p_scorer, 'goals', p_goals)) end,
    'motm', case when p_motm is not null then jsonb_build_array(jsonb_build_object('name', p_motm)) end));
$function$;

create or replace function pg_temp.line(p_period text, p_name text)
returns text language sql stable as $function$
  select string_agg(format('%s j%s v%s b%s h%s cs%s', case when is_goalkeeper then 'G' else 'J' end,
    matches_played, wins, goals, hdm, team_clean_sheets), ' + ' order by is_goalkeeper, matches_played)
  from public.v_statistics_players where period_key = p_period and player_name = p_name;
$function$;

create or replace function pg_temp.team(p_period text)
returns text language sql stable as $function$
  select format('%s j%s v%s n%s d%s %s-%s %s', period_label, matches_played, wins, draws, losses,
    goals_for, goals_against, array_to_string(recent_results, ''))
  from public.v_statistics_team where period_key = p_period;
$function$;

-- ---------------------------------------------------------------------------
-- 1. Import avant même la première saison et l'effectif
-- ---------------------------------------------------------------------------
select pg_temp.as_admin();
set local role authenticated;
select is(
  public.admin_import_historical_matches(jsonb_build_object(
    'format', 'petit-filet-historique', 'version', 1, 'matches', jsonb_build_array(
      pg_temp.past('2025-09-07', 'Rivale A', 1, 1, array['Bob Buteur', 'Gus Gardien']),
      pg_temp.past('2026-03-08', 'Rivale B', 2, 0, array['Bob Buteur', 'Gus Gardien'], 'Bob Buteur', 2),
      pg_temp.past('2026-09-06', 'Rivale C', 3, 0, array['Bob Buteur', 'Gus Gardien', 'Hugo Double'], 'Bob Buteur', 2, 'Bob Buteur'),
      pg_temp.past('2026-09-13', 'Rivale D', 0, 1, array['Bob Buteur', 'Gus Gardien', 'Hugo Double'])))),
  '{"imported": 4, "skipped": 0}'::jsonb,
  'un club sans saison importe ses anciens matchs'
);

select set_config('test.season', public.open_or_create_season('2026-2027')::text, true);
reset role;

-- Les joueurs arrivent après l'import. Le gardien est gardien dans l'effectif
-- alors que le fichier ne le disait pas ; deux joueurs s'appellent Hugo Double.
insert into public.season_players(season_id, first_name, last_name, is_goalkeeper, is_active, position, club_id)
select current_setting('test.season')::uuid, v.first_name, v.last_name, v.gk, true, v.pos, 'de110000-0000-0000-0000-0000000000c1'
from (values
  ('Gus', 'Gardien', true, 12),
  ('Hugo', 'Double', false, 13),
  ('Hugo', 'Double', false, 14),
  ('Neuf', 'Recrue', false, 15)
) as v(first_name, last_name, gk, pos);
select is(
  (select count(*)::int from public.season_players
   where season_id = current_setting('test.season')::uuid and profile_id = 'de110000-0000-0000-0000-000000000002'),
  1, 'Bob, qui a un compte, est déjà dans l’effectif de la saison');

select pg_temp.as_admin();
set local role authenticated;
select is(pg_temp.team('current'), '2026-2027 j2 v1 n0 d1 3-1 VD',
  'Équipe / Actuelle : les matchs déjà joués cette saison comptent');
select is(pg_temp.team('previous'), '2025-2026 j2 v1 n1 d0 3-1 NV',
  'Équipe / Précédente : la saison dernière importée se remplit');
select is(pg_temp.team('all_time'), 'Toutes saisons j4 v2 n1 d1 6-2 NVVD',
  'Équipe / Toutes : chaque match compté une fois');
select is(pg_temp.line('current', 'Bob Buteur'), 'J j2 v1 b2 h1 cs1',
  'Joueurs / Actuelle : matchs, victoires, buts et homme du match des matchs passés');
select is(pg_temp.line('previous', 'Bob Buteur'), 'J j2 v1 b2 h0 cs1',
  'Joueurs / Précédente : la saison dernière importée');
select is(pg_temp.line('all_time', 'Bob Buteur'), 'J j4 v2 b4 h1 cs2',
  'Joueurs / Toutes : pas de double compte');
select is(pg_temp.line('current', 'Gus Gardien'), 'G j2 v1 b0 h0 cs1',
  'un gardien inscrit après l’import retrouve ses matchs de la saison');
select is(pg_temp.line('all_time', 'Gus Gardien'), 'G j4 v2 b0 h0 cs2',
  'ce gardien n’apparaît qu’une fois dans « Toutes », comme gardien');
select is(
  (select string_agg(season_name || ' j' || matches_played, ', ' order by season_name)
   from public.get_player_season_statistics('Gus Gardien', true, null)),
  '2025-2026 j2, 2026-2027 j2', 'la fiche du gardien montre ses saisons');
select is(pg_temp.line('current', 'Hugo Double'), 'J j0 v0 b0 h0 cs0 + J j0 v0 b0 h0 cs0',
  'deux homonymes exacts : aucun ne reçoit les matchs de l’autre');
select is(pg_temp.line('current', 'Neuf Recrue'), 'J j0 v0 b0 h0 cs0',
  'une recrue sans match passé reste à zéro');

-- ---------------------------------------------------------------------------
-- 2. Un match de l'application s'ajoute aux matchs passés
-- ---------------------------------------------------------------------------
reset role;
select set_config('request.jwt.claims', '', true);
insert into public.opponents(id, name, club_id)
values ('de110000-0000-0000-0000-0000000000a1', 'Rivale E', 'de110000-0000-0000-0000-0000000000c1');
insert into public.matches(id, season_id, match_date, match_time, location, opponent_id, match_type, planned_duration_minutes, status, score_as_grinta, score_adverse, club_id)
values ('de110000-0000-0000-0000-0000000000d1', current_setting('test.season')::uuid, '2026-11-08', '15:00', 'domicile',
  'de110000-0000-0000-0000-0000000000a1', 'championnat', 90, 'archive', 2, 2, 'de110000-0000-0000-0000-0000000000c1');
insert into public.match_attendance(match_id, season_player_id, club_id)
select 'de110000-0000-0000-0000-0000000000d1', id, club_id from public.season_players
where season_id = current_setting('test.season')::uuid and (first_name, last_name) in (('Bob', 'Buteur'), ('Neuf', 'Recrue'))
on conflict do nothing;

select pg_temp.as_admin();
set local role authenticated;
select is(pg_temp.team('current'), '2026-2027 j3 v1 n1 d1 5-3 VDN',
  'Équipe / Actuelle : matchs passés puis match de l’application, dans l’ordre des dates');
select is(pg_temp.team('all_time'), 'Toutes saisons j5 v2 n2 d1 8-4 NVVDN',
  'Équipe / Toutes : le match de l’application s’ajoute une fois');
select is(pg_temp.line('current', 'Bob Buteur'), 'J j3 v1 b2 h1 cs1',
  'Joueurs / Actuelle : application et matchs passés additionnés');
select is(pg_temp.line('all_time', 'Bob Buteur'), 'J j5 v2 b4 h1 cs2',
  'Joueurs / Toutes : application et archives additionnées une fois');
reset role;

-- ---------------------------------------------------------------------------
-- 3. Badges et titres de la saison
-- ---------------------------------------------------------------------------
select is(
  (select format('%s/%s/%s/%s', matches_played_season, wins_season, goals_season, clean_sheets_season)
   from private.profile_badge_metrics('de110000-0000-0000-0000-000000000002')),
  '3/1/2/1', 'badges de la saison : mêmes chiffres que « Actuelle »');
select is(
  (select format('%s/%s', matches_played, goals)
   from private.profile_badge_metrics('de110000-0000-0000-0000-000000000002')),
  '5/4', 'badges de carrière : mêmes chiffres que « Toutes »');

-- ---------------------------------------------------------------------------
-- 4. L'autre club ne voit ni ne reçoit rien
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '', true);
select set_config('app.club_id', 'de110000-0000-0000-0000-0000000000c2', true);
select is(
  (select count(*)::int from private.archive_season_results(current_setting('test.season')::uuid))
  + (select count(*)::int from private.archive_season_totals(current_setting('test.season')::uuid)),
  0, 'la saison d’un autre club ne livre aucun match passé');
select set_config('app.club_id', 'de110000-0000-0000-0000-0000000000c1', true);

-- ---------------------------------------------------------------------------
-- 5. Changement de saison : « Précédente » garde les matchs passés, et les
--    titres suivent les chiffres affichés
-- ---------------------------------------------------------------------------
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$select public.open_or_create_season('2027-2028')$$, 'la saison suivante s’ouvre');
select is(pg_temp.team('previous'), '2026-2027 j3 v1 n1 d1 5-3 VDN',
  'Équipe / Précédente après le changement de saison');
select is(pg_temp.line('previous', 'Bob Buteur'), 'J j3 v1 b2 h1 cs1',
  'Joueurs / Précédente après le changement de saison');
select is(pg_temp.team('current'), '2027-2028 j0 v0 n0 d0 0-0 ',
  'la nouvelle saison repart de zéro');
reset role;
select is(
  (select string_agg(award_type, ',' order by award_type) from public.season_awards
   where season_id = current_setting('test.season')::uuid
     and profile_id = 'de110000-0000-0000-0000-000000000002'
     and award_type in ('top_scorer', 'most_present', 'mvp_king', 'season_complete')),
  'most_present,mvp_king,season_complete,top_scorer',
  'titres de la saison : les matchs passés comptent');

-- ---------------------------------------------------------------------------
-- 6. Un club dont l'application connaît d'anciennes saisons vides : ajouter
--    un match passé ne vide plus « Précédente »
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '', true);
select set_config('app.club_id', 'de110000-0000-0000-0000-0000000000c2', true);
insert into auth.users(id, email, raw_user_meta_data)
values ('de110000-0000-0000-0000-000000000003', 'voisin-admin@example.invalid', '{"first_name":"Vic","last_name":"Voisin"}'::jsonb);
update public.profiles
set club_id = 'de110000-0000-0000-0000-0000000000c2', role = 'admin', status = 'active'
where id = 'de110000-0000-0000-0000-000000000003';
insert into public.seasons(name, status, club_id)
values ('2019-2020', 'archived', 'de110000-0000-0000-0000-0000000000c2'),
       ('2025-2026', 'archived', 'de110000-0000-0000-0000-0000000000c2'),
       ('2026-2027', 'open', 'de110000-0000-0000-0000-0000000000c2');

select set_config('request.jwt.claims',
  '{"sub":"de110000-0000-0000-0000-000000000003","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select lives_ok($$select public.admin_add_historical_match(pg_temp.past('2025-10-05', 'Rivale A', 2, 0, array['Vic Voisin'], 'Vic Voisin', 1))$$,
  'un match de la saison dernière est ajouté');
select lives_ok($$select public.admin_add_historical_match(pg_temp.past('2024-10-06', 'Rivale B', 1, 1, array['Vic Voisin']))$$,
  'un match d’une saison plus ancienne est ajouté');
select is(pg_temp.team('previous'), '2025-2026 j1 v1 n0 d0 2-0 V',
  'Équipe / Précédente reste la saison d’avant l’actuelle');
select is(pg_temp.line('previous', 'Vic Voisin'), 'J j1 v1 b1 h0 cs1',
  'Joueurs / Précédente reste la saison d’avant l’actuelle');
select is(pg_temp.team('all_time'), 'Toutes saisons j2 v1 n1 d0 3-1 NV',
  'Équipe / Toutes : les deux matchs sont comptés');
select is(pg_temp.line('all_time', 'Bob Buteur'), null,
  'les joueurs de l’autre club n’apparaissent pas');

-- ---------------------------------------------------------------------------
-- 7. Ajouter un match passé ne perd rien de ce qui était déjà compté
-- ---------------------------------------------------------------------------
reset role;
insert into public.historical_unscored_match_contributions(match_date, opponent_name, match_type, player_id, goals, is_motm, club_id)
select '2025-11-02', 'Rivale sans score', 'championnat', player_id, 2, true, club_id
from public.profiles where id = 'de110000-0000-0000-0000-000000000003';
create or replace function pg_temp.placed(p_date date, p_name text, p_in_goal boolean)
returns jsonb language sql stable as $function$
  select pg_temp.past(p_date, 'Rivale C', 1, 0, array['Vic Voisin']) || jsonb_build_object(
    'formation', '4-4-2',
    'starters', jsonb_build_array(jsonb_build_object('name', p_name, 'is_gk', p_in_goal, 'x_pct', 50, 'y_pct', 50)));
$function$;
set local role authenticated;
select lives_ok($$select public.admin_import_historical_matches(jsonb_build_object(
  'format', 'petit-filet-historique', 'version', 1, 'matches', jsonb_build_array(
    pg_temp.placed('2023-10-01', 'Rémi Dépanne', false),
    pg_temp.placed('2023-10-08', 'Rémi Dépanne', true),
    pg_temp.placed('2023-10-15', 'Rémi Dépanne', false),
    pg_temp.placed('2023-10-22', 'Gil Gants', true),
    pg_temp.placed('2023-10-29', 'Gil Gants', true))))$$,
  'des matchs avec composition sont importés');
select is(pg_temp.line('previous', 'Vic Voisin'), 'J j1 v1 b3 h1 cs1',
  'les buts et homme du match d’un match sans score connu restent comptés');
select is(pg_temp.line('all_time', 'Vic Voisin'), 'J j7 v6 b3 h1 cs6',
  'ils comptent aussi dans « Toutes », sans match joué en plus');
select is(pg_temp.line('all_time', 'Rémi Dépanne'), 'J j3 v3 b0 h0 cs3',
  'un joueur de champ qui a dépanné une fois dans les buts reste joueur de champ');
select is(pg_temp.line('all_time', 'Gil Gants'), 'G j2 v2 b0 h0 cs2',
  'un ancien toujours dans les buts est gardien');
reset role;

select * from finish();
rollback;
