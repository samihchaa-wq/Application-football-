begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Migration 20261217000000 (audit prod du 06/12/2026) : fonctions que l'appli
-- n'appelle pas, retirées aux comptes connectés mais pas supprimées.

create temporary table retirees (schema_name text, fn text) on commit drop;
insert into retirees values
  ('public', 'get_match_live_timeline'),
  ('public', 'platform_list_clubs'),
  ('public', 'platform_update_club'),
  ('public', 'platform_record_offline_payment'),
  ('private', 'club_rule_catalogue'),
  ('private', 'club_module_keys'),
  ('private', 'is_club_bucket'),
  ('private', 'is_platform_operator'),
  ('private', 'jwt'),
  ('private', 'role');

select is(
  (select count(*) from retirees r
   where not exists (select 1 from pg_proc p
     where p.pronamespace::regnamespace::text = r.schema_name and p.proname = r.fn)),
  0::bigint,
  'toutes les fonctions visées existent toujours (rien n''est supprimé)'
);

select is(
  (select count(*) from retirees r join pg_proc p
     on p.pronamespace::regnamespace::text = r.schema_name and p.proname = r.fn
   where has_function_privilege('authenticated', p.oid, 'execute')
      or has_function_privilege('anon', p.oid, 'execute')),
  0::bigint,
  'aucune n''est exécutable par un compte connecté ou un visiteur'
);

select is(
  (select count(*) from retirees r join pg_proc p
     on p.pronamespace::regnamespace::text = r.schema_name and p.proname = r.fn
   where not has_function_privilege('service_role', p.oid, 'execute')
     and r.schema_name = 'public'),
  0::bigint,
  'les fonctions publiques restent utilisables par le service interne'
);

-- Garde-fou : l'accès anonyme reste interdit aux fonctions à droits élevés.
select is(
  (select count(*) from pg_proc p
   where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
     and p.prokind = 'f' and p.prosecdef
     and has_function_privilege('anon', p.oid, 'execute')
     and p.prorettype <> 'trigger'::regtype),
  0::bigint,
  'aucune fonction à droits élevés de public ou private n''est exécutable sans compte'
);

select * from finish();
rollback;
