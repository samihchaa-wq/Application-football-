-- Audit #74 (passe sécurité) : les vues de statistiques donnaient aux comptes
-- connectés des droits d'écriture. Non exploitable (vues agrégées), mais
-- contraire au moindre droit. Aucune vue publique n'a de déclencheur d'écriture.
do $$
declare
  v record;
begin
  for v in
    select c.relname
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'v'
  loop
    execute format(
      'revoke insert, update, delete, truncate on public.%I from anon, authenticated, public',
      v.relname
    );
    if exists (select 1 from pg_roles where rolname = 'club_scope') then
      execute format(
        'revoke insert, update, delete, truncate on public.%I from club_scope',
        v.relname
      );
    end if;
  end loop;
end $$;
