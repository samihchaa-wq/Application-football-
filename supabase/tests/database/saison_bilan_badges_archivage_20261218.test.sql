-- Décisions du 10/12/2026 : bilan de saison visible 30 jours après l'ouverture
-- de la saison suivante, badges L'Analyste et Le Cerveau atteignables,
-- archivage qui clôture les matchs jamais validés, licences en lecture seule.
begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into auth.users(id,email,raw_user_meta_data) values
('fd100000-0000-0000-0000-000000000001','sb-admin@example.invalid','{"first_name":"SbAdmin"}'::jsonb),
('fd100000-0000-0000-0000-000000000002','sb-p2@example.invalid','{"first_name":"SbBeta"}'::jsonb),
('fd100000-0000-0000-0000-000000000003','sb-p3@example.invalid','{"first_name":"SbGamma"}'::jsonb),
('fd100000-0000-0000-0000-000000000004','sb-p4@example.invalid','{"first_name":"SbDelta"}'::jsonb);
update public.profiles
set status='active',
    role=case when id='fd100000-0000-0000-0000-000000000001' then 'admin' else 'pronostiqueur' end
where id in ('fd100000-0000-0000-0000-000000000001','fd100000-0000-0000-0000-000000000002',
             'fd100000-0000-0000-0000-000000000003','fd100000-0000-0000-0000-000000000004');

insert into public.seasons(id,name,status)
values ('fd200000-0000-0000-0000-000000000001','2088-2089','open');
insert into public.opponents(id,name)
values ('fd300000-0000-0000-0000-000000000001','Bilan FC');

-- 6 matchs terminés (2-1), plus un match à venir jamais validé.
set local session_replication_role = replica;
insert into public.matches(id,season_id,opponent_id,match_date,match_time,location,
  planned_duration_minutes,status,score_as_grinta,score_adverse,result_validated_at)
select ('fd400000-0000-0000-0000-00000000000'||i)::uuid,
       'fd200000-0000-0000-0000-000000000001','fd300000-0000-0000-0000-000000000001',
       date '2026-01-01' + i * 7, time '20:00','domicile',90,'termine',2,1,
       timestamptz '2026-01-02' + i * interval '7 days'
from generate_series(1,6) i;
insert into public.matches(id,season_id,opponent_id,match_date,match_time,location,
  planned_duration_minutes,status)
values ('fd400000-0000-0000-0000-000000000009','fd200000-0000-0000-0000-000000000001',
  'fd300000-0000-0000-0000-000000000001', date '2026-02-20', time '20:00','domicile',90,'a_venir');
insert into public.match_odds(match_id,odds_victoire_as_grinta,odds_nul,odds_victoire_adverse)
select id,1.5,3,4 from public.matches
where season_id='fd200000-0000-0000-0000-000000000001' and status='termine';
-- P2 : 6 pronostics, 1 exact, 5 bons résultats (83 %).
-- P3 : 5 pronostics, 5 bons résultats (100 %), aucun exact.
-- P4 : 4 pronostics tous exacts (4 exacts, mais moins de 5 pronostics).
insert into public.match_predictions(match_id,profile_id,predicted_score_as_grinta,predicted_score_adverse,is_filled)
select ('fd400000-0000-0000-0000-00000000000'||m)::uuid, p::uuid, a, b, true
from (values
  (1,'fd100000-0000-0000-0000-000000000002',2,1),(2,'fd100000-0000-0000-0000-000000000002',3,0),
  (3,'fd100000-0000-0000-0000-000000000002',3,0),(4,'fd100000-0000-0000-0000-000000000002',3,0),
  (5,'fd100000-0000-0000-0000-000000000002',3,0),(6,'fd100000-0000-0000-0000-000000000002',0,3),
  (1,'fd100000-0000-0000-0000-000000000003',3,0),(2,'fd100000-0000-0000-0000-000000000003',3,0),
  (3,'fd100000-0000-0000-0000-000000000003',3,0),(4,'fd100000-0000-0000-0000-000000000003',3,0),
  (5,'fd100000-0000-0000-0000-000000000003',3,0),
  (1,'fd100000-0000-0000-0000-000000000004',2,1),(2,'fd100000-0000-0000-0000-000000000004',2,1),
  (3,'fd100000-0000-0000-0000-000000000004',2,1),(4,'fd100000-0000-0000-0000-000000000004',2,1)
) v(m,p,a,b);
set local session_replication_role = origin;

-- Archivage par un administrateur : le match à venir ne bloque plus.
select set_config('request.jwt.claims','{"sub":"fd100000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}',true);
set local role authenticated;
select lives_ok(
  $$select public.set_season_status('fd200000-0000-0000-0000-000000000001'::uuid,'archived')$$,
  'archiver une saison avec un match jamais validé réussit');
reset role;

select is((select status from public.matches where id='fd400000-0000-0000-0000-000000000009'),
  'annule', 'le match jamais validé est annulé à l’archivage');
select is((select count(*)::int from public.matches
  where season_id='fd200000-0000-0000-0000-000000000001' and status='termine'),
  6, 'les matchs validés restent terminés');

select ok(exists(select 1 from public.season_awards
  where season_id='fd200000-0000-0000-0000-000000000001'
    and profile_id='fd100000-0000-0000-0000-000000000004'
    and award_type='best_pred_player'),
  'L’Analyste : le plus de scores exacts (au moins 2)');
select ok(not exists(select 1 from public.season_awards
  where season_id='fd200000-0000-0000-0000-000000000001'
    and profile_id='fd100000-0000-0000-0000-000000000002'
    and award_type in ('best_pred_player','best_pred_overall')),
  'un seul exact et moins bon taux : aucun des deux titres');
select ok(exists(select 1 from public.season_awards
  where season_id='fd200000-0000-0000-0000-000000000001'
    and profile_id='fd100000-0000-0000-0000-000000000003'
    and award_type='best_pred_overall'),
  'Le Cerveau : meilleur taux de bons résultats (au moins 5 pronostics)');
select ok(not exists(select 1 from public.season_awards
  where season_id='fd200000-0000-0000-0000-000000000001'
    and profile_id='fd100000-0000-0000-0000-000000000004'
    and award_type='best_pred_overall'),
  'moins de 5 pronostics joués : pas de titre Cerveau');
select ok((select title_best_pred_player from private.profile_badge_metrics(
    'fd100000-0000-0000-0000-000000000004')) = 1,
  'le compteur du titre Analyste existe dans les métriques de badge');
select ok((select title_best_pred_overall from private.profile_badge_metrics(
    'fd100000-0000-0000-0000-000000000003')) = 1,
  'le compteur du titre Cerveau existe dans les métriques de badge');

-- Saison archivée : matchs verrouillés.
select throws_ok(
  $$update public.matches set score_adverse = 5 where id='fd400000-0000-0000-0000-000000000001'$$,
  '22023','Les matchs d’une saison archivée ne peuvent plus être modifiés.',
  'les matchs d’une saison archivée restent en lecture seule');

-- Bilan : visible tant que la saison suivante est ouverte depuis moins de 30 jours.
select is((select count(*)::int from private.season_wrapped_current_season()
           where season_name='2088-2089'), 1,
  'bilan disponible quand aucune saison n’est ouverte');
insert into public.seasons(id,name,status)
values ('fd200000-0000-0000-0000-000000000002','2089-2090','open');
select is((select count(*)::int from private.season_wrapped_current_season()
           where season_name='2088-2089'), 1,
  'bilan encore disponible juste après l’ouverture de la saison suivante');
update public.seasons set created_at = now() - interval '29 days'
where id='fd200000-0000-0000-0000-000000000002';
select is((select count(*)::int from private.season_wrapped_current_season()
           where season_name='2088-2089'), 1,
  'bilan encore disponible 29 jours après');
update public.seasons set created_at = now() - interval '31 days'
where id='fd200000-0000-0000-0000-000000000002';
select is((select count(*)::int from private.season_wrapped_current_season()
           where season_name='2088-2089'), 0,
  'bilan retiré 31 jours après l’ouverture de la saison suivante');

-- Licences : une saison archivée n’accepte plus de dépense.
select throws_ok(
  $$insert into public.club_license_expenses(label, season_id)
    values ('Survêtement','fd200000-0000-0000-0000-000000000001')$$,
  '22023','Une saison archivée est en lecture seule.',
  'pas de nouvelle dépense de licence sur une saison archivée');
select lives_ok(
  $$insert into public.club_license_expenses(label, season_id)
    values ('Survêtement','fd200000-0000-0000-0000-000000000002')$$,
  'la saison ouverte accepte encore les dépenses');

select * from finish();
rollback;
