begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- L'export du club suit les règles de l'application : jamais qui a voté pour
-- qui, pas les pronostics des autres avant la fin du match, pas les notes de
-- l'éditeur.
create temporary table export_club as
select (public.create_club('Club de l’export', 'EXP')).id as id;
grant select on export_club to authenticated;
select set_config('app.club_id', (select id::text from export_club), true);

insert into auth.users(id, email, raw_user_meta_data, raw_app_meta_data)
select ('7f610000-0000-0000-0000-00000000000' || n)::uuid,
  'export-' || n || '@example.invalid',
  jsonb_build_object('first_name', 'Joueur ' || chr(64 + n), 'last_name', 'Export'),
  jsonb_build_object('club_id', id)
from export_club, generate_series(1, 3) n;
update public.profiles
set status = 'active',
    role = case when id = '7f610000-0000-0000-0000-000000000001' then 'admin'
                else 'pronostiqueur' end
where id::text like '7f610000-%';
insert into public.seasons(id, name, status, club_id)
select '7f620000-0000-0000-0000-000000000001', '2090-2091', 'open', id from export_club;
insert into public.opponents(id, name, club_id)
select '7f630000-0000-0000-0000-000000000001', 'Rivale', id from export_club;

-- Un match terminé et un match à venir, chacun avec les pronostics de tous.
insert into public.matches(id, season_id, opponent_id, match_date, match_time, kickoff_at,
  location, status, score_as_grinta, score_adverse, match_type, club_id)
select v.id::uuid, '7f620000-0000-0000-0000-000000000001',
  '7f630000-0000-0000-0000-000000000001',
  (v.kickoff at time zone 'Europe/Paris')::date, (v.kickoff at time zone 'Europe/Paris')::time,
  v.kickoff, 'domicile', v.status, v.gf, v.ga, 'championnat', club.id
from export_club club, (values
  ('7f640000-0000-0000-0000-000000000001', now() - interval '9 days', 'termine', 2, 1),
  ('7f640000-0000-0000-0000-000000000002', now() + interval '3 days', 'a_venir', null, null)
) as v(id, kickoff, status, gf, ga);
set local session_replication_role = replica;
update public.match_predictions
set predicted_score_as_grinta = 2, predicted_score_adverse = 1, is_filled = true
where match_id::text like '7f640000-%';
set local session_replication_role = origin;

-- Homme du match : le joueur 2 et le joueur 3 votent.
insert into public.season_players(id, season_id, first_name, last_name, is_active, position, profile_id)
select ('7f650000-0000-0000-0000-00000000000' || n)::uuid,
  '7f620000-0000-0000-0000-000000000001', 'Joueur ' || chr(64 + n), 'Export', true, n,
  ('7f610000-0000-0000-0000-00000000000' || n)::uuid
from generate_series(1, 3) n;
insert into public.match_sport_workflows(match_id, availability_opens_at)
values ('7f640000-0000-0000-0000-000000000001', now() - interval '15 days')
on conflict (match_id) do nothing;
insert into public.match_sport_participants(id, match_id, season_player_id)
select ('7f660000-0000-0000-0000-00000000000' || n)::uuid,
  '7f640000-0000-0000-0000-000000000001', ('7f650000-0000-0000-0000-00000000000' || n)::uuid
from generate_series(1, 3) n
on conflict (match_id, season_player_id) do update set id = excluded.id;
insert into public.match_sport_motm_elections(match_id, finalization_version, state, opens_at,
  closes_at)
values ('7f640000-0000-0000-0000-000000000001', 1, 'open', now() - interval '1 hour',
  now() + interval '1 day');
insert into public.match_sport_motm_votes(match_id, voter_profile_id, candidate_participant_id,
  finalization_version)
values
  ('7f640000-0000-0000-0000-000000000001', '7f610000-0000-0000-0000-000000000002',
   '7f660000-0000-0000-0000-000000000001', 1),
  ('7f640000-0000-0000-0000-000000000001', '7f610000-0000-0000-0000-000000000003',
   '7f660000-0000-0000-0000-000000000001', 1);

-- Ballon d'or en cours de vote, et récap « qui vote le plus pour toi ».
insert into public.year_ceremony(year) values (2090);
insert into public.year_ceremony_votes(year, category, voter_profile_id, candidate_profile_id)
values
  (2090, 'revelation', '7f610000-0000-0000-0000-000000000002', '7f610000-0000-0000-0000-000000000003'),
  (2090, 'revelation', '7f610000-0000-0000-0000-000000000003', '7f610000-0000-0000-0000-000000000001');
insert into public.year_wrapped_vote(year, profile_id, fan_name, fan_count)
values (2090, '7f610000-0000-0000-0000-000000000001', 'Joueur-secret C.', 1);

-- Notes de l'éditeur, invisibles du club dans l'application.
update public.club_subscriptions set notes = 'note-editeur-abonnement'
where club_id = (select id from export_club);
insert into public.club_payments(club_id, amount_cents, method, received_on, period_end, note)
select id, 7900, 'virement', current_date, now() + interval '1 year', 'note-editeur-paiement'
from export_club;

select set_config('request.jwt.claims',
  '{"sub":"7f610000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
create temporary table fichier as select public.admin_export_club_data() as d;
reset role;

select is(
  (select coalesce(string_agg(distinct c.table_name::text, ', '), 'aucune')
   from information_schema.columns c, fichier
   where c.table_schema = 'public' and c.column_name like '%voter%' and d ? c.table_name::text),
  'aucune', 'aucune table de bulletins n’est dans l’export');
select ok((select not d ? 'year_wrapped_vote' and d::text not like '%Joueur-secret C.%' from fichier),
  'ni « qui a le plus voté pour toi », montré à chacun et à lui seul');
select is((select d -> 'year_ceremony_results' from fichier), '[]'::jsonb,
  'Ballon d’or : aucune voix tant que le vote est ouvert');
select is(
  (select array_agg(distinct p ->> 'match_id')
   from fichier, jsonb_array_elements(d -> 'match_predictions') p),
  array['7f640000-0000-0000-0000-000000000001'],
  'les pronostics d’un match à venir restent secrets');
select is(
  (select count(*) from fichier, jsonb_array_elements(d -> 'match_predictions') p), 3::bigint,
  'ceux d’un match terminé y sont tous');
select ok((select d::text not like '%note-editeur-%' from fichier),
  'les notes de l’éditeur sur le club ne sortent pas');
select is(
  (select d -> 'club_payments' -> 0 ->> 'amount_cents' from fichier), '7900',
  'les paiements du club y sont toujours');
select is(
  (select count(*) from fichier, jsonb_array_elements(d -> 'club_invoices') i
   where i ->> 'status' <> 'issued'), 0::bigint,
  'une facture pas encore émise n’y est pas');

-- Cérémonie terminée : les voix par joueur, sans les votants.
update public.year_ceremony set closed_at = now()
where year = 2090 and club_id = (select id from export_club);
set local role authenticated;
create temporary table fichier_clos as select public.admin_export_club_data() as d;
reset role;
select is(
  (select d -> 'year_ceremony_results' from fichier_clos),
  '[{"year":2090,"votes":1,"category":"revelation","candidate_profile_id":"7f610000-0000-0000-0000-000000000001"},
    {"year":2090,"votes":1,"category":"revelation","candidate_profile_id":"7f610000-0000-0000-0000-000000000003"}]'::jsonb,
  'une fois le vote terminé, l’export donne le nombre de voix de chacun');

select * from finish();
rollback;
