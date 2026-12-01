begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- D09 : les statistiques de saison précédente (et tout l'historique importé)
-- ne doivent jamais servir de repli à un autre club. Chaque table
-- « historical_* » doit porter un club_id obligatoire et une règle de
-- cloisonnement restrictive. Une future table historique qui l'oublierait
-- fait échouer ce test.
select is(
  (
    select count(*)::int
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind = 'r'
      and c.relname like 'historical\_%'
      and not exists (
        select 1 from information_schema.columns col
        where col.table_schema = 'public'
          and col.table_name = c.relname
          and col.column_name = 'club_id'
          and col.is_nullable = 'NO'
      )
  ),
  0,
  'D09 : toute table historical_* a un club_id obligatoire'
);

select is(
  (
    select count(*)::int
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind = 'r'
      and c.relname like 'historical\_%'
      and (
        not c.relrowsecurity
        or not exists (
        select 1 from pg_policies p
        where p.schemaname = 'public'
          and p.tablename = c.relname
          and p.policyname = 'club_isolation'
          and p.permissive = 'RESTRICTIVE'
          and p.qual like '%club_id%'
          and p.qual like '%current_club_id%'
        )
      )
  ),
  0,
  'D09 : toute table historical_* est cloisonnée par club (règle restrictive)'
);

select * from finish();
rollback;
