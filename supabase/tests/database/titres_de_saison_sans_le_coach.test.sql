-- Un joueur nommé coach en cours de saison n'est plus dans les « Statistiques
-- Joueurs » : les titres sportifs reviennent au premier du classement affiché.
begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into auth.users(id,email,raw_user_meta_data) values
('fe700000-0000-0000-0000-000000000001','tc-coach@example.invalid','{"first_name":"TcCoach"}'::jsonb),
('fe700000-0000-0000-0000-000000000002','tc-buteur@example.invalid','{"first_name":"TcButeur"}'::jsonb);
update public.profiles set status='active', role='pronostiqueur'
where id in ('fe700000-0000-0000-0000-000000000001','fe700000-0000-0000-0000-000000000002');

insert into public.seasons(id,name,status)
values ('fe710000-0000-0000-0000-000000000001','2087-2088','open');
insert into public.opponents(id,name) values ('fe720000-0000-0000-0000-000000000001','Titres FC');

-- Six matchs gagnés 3-0. Le futur coach les joue tous, marque deux buts à
-- chaque fois et est élu Homme du match ; l'autre en joue cinq et marque une fois.
set local session_replication_role = replica;
delete from public.season_players where season_id='fe710000-0000-0000-0000-000000000001';
insert into public.season_players(id,season_id,profile_id,first_name,last_name,is_active,is_coach,club_id)
select ('fe730000-0000-0000-0000-00000000000'||n)::uuid,'fe710000-0000-0000-0000-000000000001',
       ('fe700000-0000-0000-0000-00000000000'||n)::uuid, case n when 1 then 'TcCoach' else 'TcButeur' end,'',true,n=1,
       (select club_id from public.seasons where id='fe710000-0000-0000-0000-000000000001')
from generate_series(1,2) n;
insert into public.matches(id,season_id,opponent_id,match_date,match_time,location,
  planned_duration_minutes,status,score_as_grinta,score_adverse,result_validated_at)
select ('fe740000-0000-0000-0000-00000000000'||i)::uuid,'fe710000-0000-0000-0000-000000000001',
       'fe720000-0000-0000-0000-000000000001', date '2026-01-01' + i*7, time '20:00','domicile',90,
       'termine',3,0, timestamptz '2026-01-02' + i*interval '7 days'
from generate_series(1,6) i;
insert into public.match_odds(match_id,odds_victoire_as_grinta,odds_nul,odds_victoire_adverse)
select id,1.5,3,4 from public.matches where season_id='fe710000-0000-0000-0000-000000000001';
insert into public.match_player_stats(match_id,season_player_id,goals,assists)
select ('fe740000-0000-0000-0000-00000000000'||i)::uuid,('fe730000-0000-0000-0000-00000000000'||n)::uuid,
       case n when 1 then 2 else 1 end, case n when 1 then 1 else 0 end
from generate_series(1,6) i, generate_series(1,2) n where n=1 or i<6;
insert into public.match_man_of_match(match_id,season_player_id)
select ('fe740000-0000-0000-0000-00000000000'||i)::uuid,'fe730000-0000-0000-0000-000000000001'
from generate_series(1,6) i;
insert into public.match_predictions(match_id,profile_id,predicted_score_as_grinta,predicted_score_adverse,is_filled)
select ('fe740000-0000-0000-0000-00000000000'||i)::uuid,'fe700000-0000-0000-0000-000000000001',3,0,true
from generate_series(1,6) i;
set local session_replication_role = origin;

select ok(not exists(select 1 from public.v_scorer_standings
  where season_id='fe710000-0000-0000-0000-000000000001'
    and season_player_id='fe730000-0000-0000-0000-000000000001'),
  'le coach n’est pas dans le classement des buteurs');

select public.award_season_titles('fe710000-0000-0000-0000-000000000001');

select is((select string_agg(award_type,',' order by award_type) from public.season_awards
  where season_id='fe710000-0000-0000-0000-000000000001'
    and profile_id='fe700000-0000-0000-0000-000000000001'),
  'best_pred_match,best_pred_overall,best_pred_player',
  'le coach garde ses titres de pronostics et n’a aucun titre sportif');
select is((select string_agg(award_type,',' order by award_type) from public.season_awards
  where season_id='fe710000-0000-0000-0000-000000000001'
    and profile_id='fe700000-0000-0000-0000-000000000002'),
  'best_winrate,most_present,top_scorer',
  'les titres sportifs reviennent au premier du classement affiché');

select * from finish();
rollback;
