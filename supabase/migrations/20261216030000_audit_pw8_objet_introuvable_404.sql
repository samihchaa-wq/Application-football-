-- Audit PW8 : « objet introuvable » (ou d'un autre club) répondait HTTP 500 (PostgREST ne
-- connaît pas P0002). Le code PT404 est rendu tel quel en HTTP 404, comme déjà fait pour les
-- détails d'un match. Aucune fonction n'intercepte P0002 (vérifié) et l'appli traite déjà PT404.
do $$
declare
  v_fn record;
  v_def text;
  v_n integer := 0;
begin
  for v_fn in
    select p.oid
    from pg_proc p
    where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
      and p.prokind = 'f'
      and p.prosrc ~* 'errcode\s*=\s*''P0002'''
      and not exists (
        select 1 from pg_depend d
        where d.objid = p.oid and d.deptype = 'e'
      )
  loop
    v_def := regexp_replace(pg_get_functiondef(v_fn.oid),
      'errcode(\s*)=(\s*)''P0002''', 'errcode\1=\2''PT404''', 'gi');
    execute v_def;
    v_n := v_n + 1;
  end loop;
  raise notice 'PW8 : % fonctions converties en PT404', v_n;
end;
$$;
