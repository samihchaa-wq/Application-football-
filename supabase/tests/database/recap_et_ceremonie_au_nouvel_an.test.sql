begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Le récap et la cérémonie gardent l'année où l'administrateur les a ouverts :
-- le premier match de janvier n'efface plus ceux de décembre.
create temporary table nouvel_an as
select (public.create_club('Club du Nouvel An', 'NAN')).id as id,
  (public.create_club('Club voisin', 'VOI')).id as voisin;
grant select on nouvel_an to authenticated;
select set_config('app.club_id', (select id::text from nouvel_an), true);

insert into auth.users(id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.mail, jsonb_build_object('first_name', v.prenom, 'last_name', v.nom),
  jsonb_build_object('club_id', case when v.nom = 'Voisin' then voisin else club.id end)
from nouvel_an club, (values
  ('7e110000-0000-0000-0000-000000000001', 'nan-ada@example.invalid', 'Ada', 'Admin'),
  ('7e110000-0000-0000-0000-000000000002', 'nan-bob@example.invalid', 'Bob', 'Buteur'),
  ('7e110000-0000-0000-0000-000000000003', 'nan-zoe@example.invalid', 'Zoé', 'Votante'),
  ('7e110000-0000-0000-0000-000000000009', 'nan-max@example.invalid', 'Max', 'Voisin')
) v(id, mail, prenom, nom);
update public.profiles set status = 'active', is_test_account = false,
  role = case when id = '7e110000-0000-0000-0000-000000000001' then 'admin' else 'pronostiqueur' end
where id::text like '7e110000-%';
-- L'arrivée d'un compte fixe le club du traitement : celui du voisin, en dernier.
select set_config('app.club_id', (select id::text from nouvel_an), true);

insert into public.opponents(id, name, club_id)
select '7e130000-0000-0000-0000-000000000001', 'Rivale', id from nouvel_an;
create function pg_temp.match_passe(p_date date, p_type text default 'amical')
returns void language sql as $function$
  insert into public.historical_match_scores(id, opponent_id, match_date,
    score_as_grinta, score_adverse, match_type)
  values (gen_random_uuid(), '7e130000-0000-0000-0000-000000000001', p_date, 1, 0, p_type);
$function$;
create function pg_temp.ouvert(p_cle text, p_date timestamptz)
returns void language sql as $function$
  insert into private.club_rules(key, value, updated_at) values (p_cle, 1, p_date)
  on conflict (club_id, key) do update
  set value = 1, updated_at = excluded.updated_at;
$function$;
-- Le jour que lit le récap, quel que soit celui où l'essai tourne.
create function pg_temp.horloge(p_date timestamptz) returns void
language plpgsql as $function$
begin
  execute format($sql$create or replace function private.year_wrapped_now()
    returns timestamptz language sql stable security definer set search_path to ''
    as $clock$select %L::timestamptz$clock$$sql$, p_date);
end;
$function$;
create function pg_temp.moi(p_no integer) returns void language sql as $function$
  select set_config('request.jwt.claims', format(
    '{"sub":"7e110000-0000-0000-0000-00000000000%s","role":"authenticated"}', p_no), true);
$function$;

select is(private.recap_year('2026-12-19 20:00+01'), null,
  'un club sans aucun match n''a pas d''année à raconter');
select pg_temp.match_passe('2026-11-08');
select pg_temp.match_passe('2027-03-10');
select pg_temp.match_passe('2028-05-05', 'entre_nous');

select is(private.recap_year('2026-12-19 20:00+01'), 2026,
  'ouvert en décembre : l''année en cours, même après les matchs suivants');
select is(private.recap_year('2027-01-10 20:00+01'), 2026,
  'ouvert en janvier : l''année qui vient de finir');
select is(private.recap_year('2027-02-28 23:59+01'), 2026,
  'ouvert le dernier soir de février : encore l''année d''avant');
select is(private.recap_year('2027-03-05 12:00+01'), 2026,
  'un match joué après l''ouverture ne change pas l''année');
select is(private.recap_year('2027-03-20 12:00+01'), 2027,
  'ouvert en mars après un match : la nouvelle année');
select is(private.recap_year('2028-12-20 12:00+01'), 2027,
  'un match entre nous ne fait pas une année');

-- Ouvert à la main, le récap suit la date où l'administrateur l'a ouvert.
select pg_temp.horloge('2026-12-25 12:00+01');
select is((select count(*) from private.year_wrapped_open_year()), 0::bigint,
  'décembre 2026 : pas encore d''ouverture automatique');
select pg_temp.ouvert('year_wrapped_open_now', '2026-12-19 20:00+01');
select pg_temp.horloge('2027-12-20 11:59+01');
select is((select year from private.year_wrapped_open_year()), 2026,
  'ouvert en décembre 2026, il raconte 2026 malgré les matchs de 2027');
select pg_temp.ouvert('year_wrapped_open_now', '2027-12-18 20:00+01');
select is((select year from private.year_wrapped_open_year()), 2027,
  'fermé puis rouvert l''année suivante, il raconte 2027');

-- Du 20 au 31 décembre, il s'ouvre tout seul, à partir de 2027.
delete from private.club_rules where key = 'year_wrapped_open_now';
select is((select count(*) from private.year_wrapped_open_year()), 0::bigint,
  '20 décembre, 11 h 59 : encore fermé');
select pg_temp.horloge('2027-12-20 12:00+01');
select is((select year from private.year_wrapped_open_year()), 2027,
  '20 décembre, midi : ouvert tout seul');
select pg_temp.horloge('2027-12-31 23:59:59+01');
select is((select year from private.year_wrapped_open_year()), 2027,
  '31 décembre, 23 h 59 : encore ouvert');
select pg_temp.horloge('2028-01-01 00:00+01');
select is((select count(*) from private.year_wrapped_open_year()), 0::bigint,
  '1er janvier : refermé tout seul');
select pg_temp.horloge('2028-12-25 12:00+01');
select is((select count(*) from private.year_wrapped_open_year()), 0::bigint,
  'aucun match dans l''année : rien ne s''ouvre');

-- L'ouverture automatique prend la place d'un récap resté ouvert à la main.
select pg_temp.ouvert('year_wrapped_open_now', '2026-12-19 20:00+01');
select pg_temp.horloge('2027-12-20 12:00+01');
select is((select year from private.year_wrapped_open_year()), 2027,
  'le récap 2026 resté ouvert laisse la place à 2027');
select pg_temp.horloge('2028-01-01 00:00+01');
select is((select count(*) from private.year_wrapped_open_year()), 0::bigint,
  'et ne revient pas en janvier');
select private.process_year_wrapped();
select is((select count(*) from private.club_rules
  where key = 'year_wrapped_open_now'
    and club_id = (select id from nouvel_an)), 0::bigint,
  'l''interrupteur revient sur non');

-- Ouvert à la main après le 20 décembre : il reste jusqu'à sa fermeture.
select pg_temp.ouvert('year_wrapped_open_now', '2028-01-10 20:00+01');
select pg_temp.horloge('2028-02-15 12:00+01');
select private.process_year_wrapped();
select is((select year from private.year_wrapped_open_year()), 2027,
  'rouvert en janvier, il raconte l''année finie et reste ouvert');
delete from private.club_rules where key = 'year_wrapped_open_now';

-- La cérémonie ne dépend plus du récap, fermé ici.
insert into public.badges(code, name, description, emoji, family, kind, category, club_id)
select 'ballondor_essai', 'Joueur de l’année', '', '🏆', 'joueur', 'custom', 'palmares', id
from nouvel_an;
insert into public.year_ceremony_categories(key, label, badge_code)
values ('essai', 'Joueur de l’année', 'ballondor_essai');
insert into public.year_ceremony_nominees(year, category, profile_id)
values (2026, 'essai', '7e110000-0000-0000-0000-000000000002');
select is(private.year_ceremony_year(), null,
  'des nominés sans cérémonie activée : rien ne s''ouvre');
select pg_temp.ouvert('year_ceremony_enabled', '2026-12-19 20:00+01');
select is(private.year_ceremony_year(), 2026,
  'récap fermé et match de 2027 joué : la cérémonie 2026 reste là');

-- Un vote en cours se termine avant que l'administrateur passe à la suite.
insert into public.year_ceremony(year, opened_at) values (2026, now());
select is(private.year_ceremony_target_year(), 2026,
  'pendant le vote 2026, l''administrateur prépare encore 2026');

-- Vote terminé : le vainqueur réclame son badge, même longtemps après.
insert into public.year_ceremony_votes(year, category, voter_profile_id, candidate_profile_id)
values (2026, 'essai', '7e110000-0000-0000-0000-000000000003',
  '7e110000-0000-0000-0000-000000000002');
update public.year_ceremony set closed_at = now() where year = 2026;
select pg_temp.moi(2);
set local role authenticated;
select is(public.get_year_ceremony_results() ->> 'year', '2026',
  'les résultats 2026 restent visibles');
select ok(public.claim_year_ceremony_badge('essai'),
  'le vainqueur 2026 reçoit son badge');
select results_eq(
  $$select badge_code, year from public.year_ceremony_badge_awards$$,
  $$values ('ballondor_essai'::text, 2026)$$,
  'le badge porte l''année de la victoire');
select throws_ok(
  $$insert into public.year_ceremony_badge_awards(year, badge_code, profile_id)
    values (2025, 'ballondor_essai', '7e110000-0000-0000-0000-000000000002')$$,
  '42501', null, 'personne ne s''écrit une victoire');
reset role;
select set_config('app.club_id', (select voisin::text from nouvel_an), true);
select pg_temp.moi(9);
set local role authenticated;
select is((select count(*) from public.year_ceremony_badge_awards), 0::bigint,
  'le club voisin ne voit pas ces victoires');
reset role;
select set_config('app.club_id', (select id::text from nouvel_an), true);

-- Les nominés d'un vote terminé ne changent plus : les voix étaient effacées.
-- L'année visée se lit au nom de l'administrateur : le voisin, lui, n'a aucun match.
select pg_temp.moi(1);
create temporary table visee as select private.year_ceremony_target_year() as annee;
grant select on visee to authenticated;
insert into public.year_ceremony(year, opened_at, closed_at)
select annee, now() - interval '1 day', now() from visee
on conflict (club_id, year) do update set closed_at = excluded.closed_at;
set local role authenticated;
select throws_ok(
  $$select public.admin_set_year_ceremony_nominees('essai', '{}'::uuid[])$$,
  '22023', null, 'vote terminé : la liste des nominés est figée');
select is((public.admin_get_year_ceremony_setup() -> 0 ->> 'year')::integer,
  (select annee from visee), 'l''administrateur voit l''année qu''il prépare');
reset role;
select is((select count(*) from public.year_ceremony_votes where year = 2026), 1::bigint,
  'les voix données restent');

-- Nominés de l'année suivante : la nouvelle cérémonie prend la place.
insert into public.year_ceremony_nominees(year, category, profile_id)
values (2027, 'essai', '7e110000-0000-0000-0000-000000000003');
select is(private.year_ceremony_year(), 2027,
  'des nominés 2027 ouvrent la cérémonie 2027');
delete from public.year_ceremony_nominees where year = 2027;
select pg_temp.ouvert('year_ceremony_enabled', '2027-12-18 20:00+01');
select is(private.year_ceremony_year(), null,
  'réactivée fin 2027, elle ne ressort pas les résultats 2026');

select * from finish();
rollback;
