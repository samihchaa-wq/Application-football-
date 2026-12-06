begin;

-- Fonctions retirées aux comptes connectés par la migration 20261217000000 :
-- ce test s'en sert comme outil de préparation, il leur redonne le droit dans
-- sa propre transaction (annulée à la fin).
do $grant$ declare r record; begin
  for r in select p.oid::regprocedure as sig from pg_proc p
    where (p.pronamespace::regnamespace::text, p.proname) in (('public','platform_update_club'))
  loop execute format('grant execute on function %s to authenticated', r.sig); end loop;
end $grant$;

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
