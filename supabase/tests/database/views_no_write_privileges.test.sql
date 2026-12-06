begin;
select plan(1);

select is(
  (select count(*)::int
   from information_schema.role_table_grants g
   join pg_class c on c.relname = g.table_name and c.relkind = 'v'
   join pg_namespace n on n.oid = c.relnamespace and n.nspname = g.table_schema
   where g.table_schema = 'public'
     and g.grantee in ('anon', 'authenticated', 'club_scope')
     and g.privilege_type in ('INSERT', 'UPDATE', 'DELETE', 'TRUNCATE')),
  0,
  'aucune vue publique n''offre de droit d''écriture aux comptes connectés (audit #74)'
);

select * from finish();
rollback;
