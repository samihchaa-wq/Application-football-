begin;

-- Un compte peut toujours être supprimé : un administrateur qui a créé des
-- matchs et des événements et publié des compositions, un joueur dont le match
-- est fermé aux corrections. Leur nom disparaît de l'historique.
grant execute on function public.create_match_with_odds_and_sport_limit(uuid,uuid,date,time without time zone,text,numeric,numeric,numeric,integer) to authenticated;

set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into auth.users (id, email, raw_user_meta_data)
values
  ('5c0a0000-0000-0000-0000-000000000001', 'adieu-admin@example.invalid', '{"first_name":"Odilon","last_name":"Partant"}'::jsonb),
  ('5c0a0000-0000-0000-0000-000000000002', 'adieu-autre@example.invalid', '{"first_name":"Reste","last_name":"Ici"}'::jsonb),
  ('5c0a0000-0000-0000-0000-000000000003', 'adieu-joueur@example.invalid', '{"first_name":"Zéphyr","last_name":"Buteur"}'::jsonb);
update public.profiles
set status = 'active',
    role = case when id = '5c0a0000-0000-0000-0000-000000000003' then 'pronostiqueur' else 'admin' end
where id::text like '5c0a0000-%';

-- Le départ doit aussi détacher le téléphone et la déclaration du joueur.
insert into public.push_subscriptions (profile_id, endpoint, p256dh, auth)
values ('5c0a0000-0000-0000-0000-000000000003', 'https://push.example.invalid/depart', 'fixture', 'fixture');
select set_config('request.jwt.claims',
  '{"sub":"5c0a0000-0000-0000-0000-000000000003","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select lives_ok(
  $$select public.accept_terms('2026-12-27', 'parental_consent')$$,
  'le joueur confirme la version actualisée avec sa déclaration parentale');
reset role;
select is(
  (select age_confirmation from public.profiles where id = '5c0a0000-0000-0000-0000-000000000003'),
  'parental_consent', 'la déclaration est présente avant le départ');
select set_config('request.jwt.claims', '{}', true);

insert into public.seasons (id, name, status)
values ('5c0b0000-0000-0000-0000-000000000001', '2611-2612', 'open');
insert into public.opponents (id, name)
values ('5c0c0000-0000-0000-0000-000000000001', 'Adieu FC');
insert into public.season_players (id, season_id, first_name, last_name, position, profile_id)
values
  ('5c0d0000-0000-0000-0000-000000000001', '5c0b0000-0000-0000-0000-000000000001', 'Odilon', 'Partant', 1, '5c0a0000-0000-0000-0000-000000000001'),
  ('5c0d0000-0000-0000-0000-000000000003', '5c0b0000-0000-0000-0000-000000000001', 'Zéphyr', 'Buteur', 2, '5c0a0000-0000-0000-0000-000000000003');

update private.app_feature_flags set enabled = true where key = 'sports_management';
select set_config('request.jwt.claims',
  '{"sub":"5c0a0000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select set_config('test.match', public.create_match_with_odds_and_sport_limit(
  '5c0b0000-0000-0000-0000-000000000001', '5c0c0000-0000-0000-0000-000000000001',
  current_date + 30, '15:00', 'domicile', 2.10, 3.20, 2.90, 14)::text, true);
insert into public.club_events (season_id, title, starts_at, location, created_by)
values ('5c0b0000-0000-0000-0000-000000000001', 'Repas du club', now(), 'Club-house',
  '5c0a0000-0000-0000-0000-000000000001');
reset role;
insert into public.match_compositions (match_id, status, version, published_at, published_by, last_modified_by)
values (current_setting('test.match')::uuid, 'published', 1, now(),
  '5c0a0000-0000-0000-0000-000000000001', '5c0a0000-0000-0000-0000-000000000001');
insert into public.match_composition_publications (match_id, version, publication_kind, published_by, snapshot)
values (current_setting('test.match')::uuid, 1, 'initial', '5c0a0000-0000-0000-0000-000000000001',
  jsonb_build_object('entries', jsonb_build_array(
    jsonb_build_object('season_player_id', '5c0d0000-0000-0000-0000-000000000001',
      'display_name', 'Odilon', 'last_name', 'Partant', 'zone', 'field'),
    jsonb_build_object('season_player_id', '5c0d0000-0000-0000-0000-000000000003',
      'display_name', 'Zéphyr', 'last_name', 'Buteur', 'zone', 'bench'))));
-- Match joué il y a un mois, saison archivée, avec son compte rendu.
set local session_replication_role = replica;
insert into public.match_sport_finalizations (match_id, version, score_as_grinta, score_adverse, validated_by)
values (current_setting('test.match')::uuid, 1, 1, 0, '5c0a0000-0000-0000-0000-000000000001');
insert into public.match_sport_finalization_versions (match_id, version, validation_kind, snapshot, created_by)
select current_setting('test.match')::uuid, 1, 'initial',
  jsonb_build_object('goal_actions', jsonb_build_array(jsonb_build_object(
    'scorer_name', 'Zéphyr', 'scorer_participant_id', scorer.id,
    'assist_name', 'Odilon', 'assist_participant_id', passer.id))),
  '5c0a0000-0000-0000-0000-000000000001'
from public.match_sport_participants scorer, public.match_sport_participants passer
where scorer.match_id = current_setting('test.match')::uuid
  and scorer.season_player_id = '5c0d0000-0000-0000-0000-000000000003'
  and passer.match_id = scorer.match_id
  and passer.season_player_id = '5c0d0000-0000-0000-0000-000000000001';
update public.matches
set status = 'termine', match_date = current_date - 30, kickoff_at = now() - interval '30 days',
    result_validated_at = now() - interval '30 days', score_as_grinta = 1, score_adverse = 0
where id = current_setting('test.match')::uuid;
update public.seasons set status = 'archived' where id = '5c0b0000-0000-0000-0000-000000000001';
set local session_replication_role = origin;

create function pg_temp.traces(p_text text) returns bigint language sql as $$
  select count(*) from (
    select to_jsonb(t)::text as line from public.match_composition_publications t
    union all select to_jsonb(t)::text from public.match_sport_finalization_versions t
    union all select to_jsonb(t)::text from public.season_players t
    union all select to_jsonb(t)::text from public.players t
  ) lines where line ilike '%' || p_text || '%'
$$;

select throws_like(
  $$update public.match_composition_publications set snapshot = '{}'
    where match_id = current_setting('test.match')::uuid$$,
  '%immutable%', 'la composition d''un match fermé reste intouchable');
select throws_like(
  $$update public.matches set score_as_grinta = 9, created_by = null
    where id = current_setting('test.match')::uuid$$,
  '%saison archivée%', 'le match d''une saison archivée reste intouchable');

select set_config('request.jwt.claims', '{"role":"service_role"}', true);
set local role service_role;
select lives_ok(
  $$select public.prepare_profile_for_hard_deletion('5c0a0000-0000-0000-0000-000000000003')$$,
  'le compte du joueur se prépare à la suppression');
reset role;
delete from auth.users where id = '5c0a0000-0000-0000-0000-000000000003';
select is((select count(*) from public.profiles
           where id = '5c0a0000-0000-0000-0000-000000000003'),
          0::bigint, 'le profil et sa déclaration ont disparu');
select is((select count(*) from public.push_subscriptions
           where endpoint = 'https://push.example.invalid/depart'),
          0::bigint, 'le téléphone ne reste pas abonné après suppression');
select is(pg_temp.traces('Zéphyr'), 0::bigint, 'le nom du joueur a disparu, buts compris');
select ok(pg_temp.traces('Odilon') > 0, 'le nom de son coéquipier reste');

set local role service_role;
select lives_ok(
  $$select public.prepare_profile_for_hard_deletion('5c0a0000-0000-0000-0000-000000000001')$$,
  'le compte de l''administrateur se prépare à la suppression');
reset role;
select lives_ok(
  $$delete from auth.users where id = '5c0a0000-0000-0000-0000-000000000001'$$,
  'le compte de l''administrateur se supprime');
select is(pg_temp.traces('Odilon'), 0::bigint, 'le nom de l''administrateur a disparu, passe décisive comprise');
select results_eq(
  $$select version, published_at is not null, published_by from public.match_compositions
    where match_id = current_setting('test.match')::uuid$$,
  $$values (1, true, null::uuid)$$, 'sa composition reste publiée, sans auteur');
select is(
  (select count(*) from public.club_events where title = 'Repas du club' and created_by is null),
  1::bigint, 'son événement reste au calendrier');
select is(
  (select created_by from public.matches where id = current_setting('test.match')::uuid),
  null, 'son match reste, sans auteur');

-- Un nom qui résiste prévient l'éditeur, et le compte s'efface quand même.
insert into auth.users (id, email, raw_user_meta_data)
values ('5c0a0000-0000-0000-0000-000000000004', 'adieu-panne@example.invalid', '{"first_name":"Panne"}'::jsonb);
update public.profiles set status = 'active' where id = '5c0a0000-0000-0000-0000-000000000004';
insert into public.seasons (id, name, status)
values ('5c0b0000-0000-0000-0000-000000000002', '2612-2613', 'open');
insert into public.season_players (id, season_id, first_name, last_name, position, profile_id)
values ('5c0d0000-0000-0000-0000-000000000004', '5c0b0000-0000-0000-0000-000000000002', 'Panne', '', 1, '5c0a0000-0000-0000-0000-000000000004');
create or replace function private.rename_player_everywhere(p_player_id uuid, p_mode text)
returns text language plpgsql set search_path to '' as $$ begin raise exception 'panne'; end; $$;
select set_config('request.jwt.claims', '{"role":"service_role"}', true);
set local role service_role;
select lives_ok(
  $$select public.prepare_profile_for_hard_deletion('5c0a0000-0000-0000-0000-000000000004')$$,
  'un nom qui résiste n''empêche pas la suppression');
reset role;
select is(
  (select count(*) from private.payment_alerts alert
   join public.season_players player on alert.stripe_object_id = 'anonymize:' || player.player_id
   where player.id = '5c0d0000-0000-0000-0000-000000000004' and alert.kind = 'anonymization_failed'),
  1::bigint, 'l''éditeur reçoit une alerte');

select * from finish();
rollback;
