begin;

-- Ces essais partent de l'ancien design, où ces réglages comptent encore.
alter table public.clubs alter column nouveau_design set default false;
update public.clubs set nouveau_design = false where nouveau_design;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Une fois les pronostics fermés, les cotes d'un match ne bougent plus, même
-- si un autre résultat, un match passé ou un réglage change ensuite.
create temporary table cotes_club as
select (public.create_club('Club des cotes', 'COT')).id as id;
select set_config('app.club_id', (select id::text from cotes_club), true);

insert into auth.users(id, email, raw_user_meta_data, raw_app_meta_data)
select '7e210000-0000-0000-0000-000000000001', 'cotes-ada@example.invalid',
  jsonb_build_object('first_name', 'Ada', 'last_name', 'Admin'),
  jsonb_build_object('club_id', id) from cotes_club;
insert into public.opponents(id, name, club_id)
select '7e230000-0000-0000-0000-000000000001', 'Rivale', id from cotes_club;
insert into public.seasons(id, name, status, club_id)
select '7e220000-0000-0000-0000-000000000001', '2090-2091', 'open', id from cotes_club;

create function pg_temp.match_a(p_no integer, p_quand timestamptz)
returns void language sql as $function$
  insert into public.matches(id, season_id, opponent_id, match_date, match_time,
    kickoff_at, location, planned_duration_minutes, status, created_by, match_type,
    competition)
  values (('7e240000-0000-0000-0000-00000000000' || p_no)::uuid,
    '7e220000-0000-0000-0000-000000000001', '7e230000-0000-0000-0000-000000000001',
    (p_quand at time zone 'Europe/Paris')::date,
    (p_quand at time zone 'Europe/Paris')::time, p_quand, 'domicile', 90, 'a_venir',
    '7e210000-0000-0000-0000-000000000001', 'championnat', 'championnat');
$function$;
create function pg_temp.cote(p_no integer) returns numeric language sql as $function$
  select odds_victoire_as_grinta from public.match_odds
  where match_id = ('7e240000-0000-0000-0000-00000000000' || p_no)::uuid;
$function$;

select pg_temp.match_a(1, now() + interval '5 days');
select pg_temp.match_a(2, now() + interval '20 minutes');
-- Joué hier, résultat pas encore saisi.
select pg_temp.match_a(3, now() - interval '1 day');
select is((select count(*) from public.match_odds where match_id::text like '7e240000-%'), 3::bigint,
  'chaque match a ses cotes dès sa création, même déjà joué');
create temporary table avant as
select no, pg_temp.cote(no) as cote from generate_series(1, 3) no;
create function pg_temp.a_bouge() returns boolean[] language sql as $function$
  select array_agg(pg_temp.cote(no) <> cote order by no) from avant;
$function$;

-- Des victoires saisies changent la forme du club, donc les cotes à venir.
insert into public.historical_match_scores(id, opponent_id, match_date,
  score_as_grinta, score_adverse, match_type)
select gen_random_uuid(), '7e230000-0000-0000-0000-000000000001',
  current_date - jour, 5, 0, 'championnat' from generate_series(30, 33) jour;
select is(pg_temp.a_bouge(), array[true, true, false],
  'les cotes suivent les résultats tant que les pronostics sont ouverts');

-- Une cote ancienne sur un match lointain est corrigée par le calcul courant.
select pg_temp.match_a(4, now() + interval '21 days');
update public.match_odds set odds_victoire_adverse = 23.40
where match_id = '7e240000-0000-0000-0000-000000000004';
select ok((select now() < private.match_predictions_open_at(id, kickoff_at)
  from public.matches where id = '7e240000-0000-0000-0000-000000000004'),
  'un match à trois semaines est encore hors de la fenêtre de saisie');
select public.upsert_match_odds_v4('7e240000-0000-0000-0000-000000000004');
select ok((select greatest(odds_victoire_as_grinta, odds_nul, odds_victoire_adverse) <= 11.20
  from public.match_odds where match_id = '7e240000-0000-0000-0000-000000000004'),
  'la formule courante borne de nouveau la cote extrême');

-- Pronostics fermés 30 minutes avant : le match 2 est maintenant figé, même
-- quand le club coupe ses cotes.
insert into private.club_rules(key, value) values ('prediction_close_minutes', 30);
update avant set cote = pg_temp.cote(no);
insert into private.club_rules(key, value) values ('odds_mode', 1);
select is(pg_temp.a_bouge(), array[true, false, false],
  'un réglage du club ne réécrit pas les matchs déjà fermés');

select * from finish();
rollback;
