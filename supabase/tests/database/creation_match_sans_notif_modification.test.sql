begin;

-- Créer un match ne doit pas envoyer « Adresse du match modifiée » (ni
-- maillot / rendez-vous) : la création écrit ces champs juste après avoir
-- créé la ligne. Une vraie modification d'un match existant doit, elle,
-- toujours prévenir.

set local search_path = public, extensions, pg_catalog;
select no_plan();

select vault.create_secret('test-token', 'push_internal_token')
where not exists (
  select 1 from vault.secrets secret where secret.name = 'push_internal_token'
);

insert into auth.users(id, email, raw_user_meta_data)
values
  ('c9100000-0000-0000-0000-000000000001', 'creation-notif-admin@example.invalid', '{"first_name":"Admin"}'::jsonb),
  ('c9100000-0000-0000-0000-000000000002', 'creation-notif-joueur@example.invalid', '{"first_name":"Joueur"}'::jsonb);

update public.profiles
set role = case when id = 'c9100000-0000-0000-0000-000000000001' then 'admin' else 'pronostiqueur' end,
    status = 'active',
    updated_at = now()
where id between 'c9100000-0000-0000-0000-000000000001' and 'c9100000-0000-0000-0000-000000000002';

insert into public.seasons(id, name, status)
values ('c9200000-0000-0000-0000-000000000001', '2601-2602', 'open');

insert into public.opponents(id, name)
values ('c9300000-0000-0000-0000-000000000001', 'Adversaire création');

insert into public.season_players(
  id, season_id, first_name, last_name, is_goalkeeper, is_active, position, profile_id
)
values (
  'c9400000-0000-0000-0000-000000000001',
  'c9200000-0000-0000-0000-000000000001',
  'Joueur', 'Création', false, true, 1,
  'c9100000-0000-0000-0000-000000000002'
);

update private.app_feature_flags
set enabled = true, updated_at = now(), updated_by = 'c9100000-0000-0000-0000-000000000001'
where key = 'sports_management';

delete from private.push_request_log;

select set_config(
  'request.jwt.claims',
  '{"sub":"c9100000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}',
  true
);
set local role authenticated;

select set_config(
  'test.creation_match',
  public.admin_create_match_complete_v3(
    'c9200000-0000-0000-0000-000000000001',
    'c9300000-0000-0000-0000-000000000001',
    ((now() + interval '4 days') at time zone 'Europe/Paris')::date,
    '20:00'::time,
    'domicile', 2.10, 3.20, 2.90, 4,
    '3 rue du Stade, 31000 Toulouse', false, 'championnat',
    'maillot bleu', 'automatic', null,
    ((((now() + interval '4 days') at time zone 'Europe/Paris')::date + time '20:00') at time zone 'Europe/Paris') - interval '1 hour'
  )::text,
  true
);

reset role;

select is(
  (select count(*)::int from private.push_request_log
   where body ->> 'kind' = 'custom'
     and body ->> 'log_kind' in
       ('match_address_changed', 'match_jersey_changed', 'match_meeting_changed', 'match_location_changed')),
  0,
  'créer un match avec adresse, maillot et rendez-vous ne notifie aucune modification'
);

select ok(
  (select address from public.matches where id = current_setting('test.creation_match')::uuid)
    = '3 rue du Stade, 31000 Toulouse',
  'l''adresse est bien enregistrée à la création'
);

-- Une vraie modification, dans une autre transaction que la création.
-- Dans ce test tout est dans une seule transaction : on simule « plus tard »
-- en reculant created_at, comme le serait une ligne créée avant.
update public.matches
set created_at = created_at - interval '1 hour'
where id = current_setting('test.creation_match')::uuid;

update public.matches
set address = '9 avenue du Test, 31000 Toulouse'
where id = current_setting('test.creation_match')::uuid;

select is(
  (select count(*)::int from private.push_request_log
   where body ->> 'kind' = 'custom'
     and body ->> 'log_kind' = 'match_address_changed'),
  1,
  'une vraie modification d''adresse prévient toujours'
);

-- Un match plus proche existe : modifier le match lointain ne prévient plus.
insert into public.matches(
  id, season_id, opponent_id, match_date, match_time, kickoff_at,
  location, planned_duration_minutes, status, created_by
) values (
  'c9500000-0000-0000-0000-000000000001',
  'c9200000-0000-0000-0000-000000000001',
  'c9300000-0000-0000-0000-000000000001',
  (now() at time zone 'Europe/Paris')::date + 1,
  time '18:00',
  (((now() at time zone 'Europe/Paris')::date + 1) + time '18:00')
    at time zone 'Europe/Paris',
  'domicile', 90, 'a_venir',
  'c9100000-0000-0000-0000-000000000001'
);

update public.matches
set address = '12 rue lointaine, 31000 Toulouse'
where id = current_setting('test.creation_match')::uuid;

select is(
  (select count(*)::int from private.push_request_log
   where body ->> 'kind' = 'custom'
     and body ->> 'log_kind' = 'match_address_changed'),
  1,
  'modifier un match qui n''est pas le prochain ne prévient pas'
);

select * from finish();
rollback;
