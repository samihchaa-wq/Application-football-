begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Audit S14 : les droits sensibles ne doivent pas tenir à un simple GRANT
-- oublié dans une migration future. Ce test échoue dès qu'une fonction
-- sensible s'ouvre trop largement.

select is(
  (select count(*)::int
   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prokind = 'f' and p.prosecdef
     and has_function_privilege('anon', p.oid, 'execute')),
  0,
  'aucune fonction publique à droits élevés n''est appelable sans compte'
);

select is(
  (select count(*)::int
   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname like 'platform\_%'
     and pg_get_functiondef(p.oid) not like '%private.is_platform_operator%'),
  0,
  'chaque fonction platform_* vérifie elle-même que l''appelant est opérateur'
);

select is(
  (select count(*)::int
   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname in ('public', 'private')
     and has_function_privilege('authenticated', p.oid, 'execute')
     and (p.proname ilike '%vapid%private%'
          or p.proname ilike '%internal_token%'
          or p.proname = 'set_match_meeting_at')),
  0,
  'clé privée, mot de passe interne et date de réunion ne sont pas appelables par un compte connecté'
);

select * from finish();
rollback;
