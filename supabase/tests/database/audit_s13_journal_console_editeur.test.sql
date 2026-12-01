begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select has_table('private', 'platform_audit_log', 'le journal de la console éditeur existe');

select ok(
  not has_table_privilege('authenticated', 'private.platform_audit_log', 'select')
  and not has_table_privilege('anon', 'private.platform_audit_log', 'select'),
  'aucun compte connecté ne lit le journal éditeur'
);

select ok(
  pg_get_functiondef('public.platform_update_club(uuid,text,text,timestamptz,timestamptz,integer,integer,bigint,text)'::regprocedure)
    like '%platform_audit_log%',
  'une modification de club depuis la console est journalisée'
);

select * from finish();
rollback;
