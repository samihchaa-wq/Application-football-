-- Harnais commun : résultats dans une table temporaire, horloge simulée.
-- Tout tourne dans une transaction annulée à la fin (rien n'est conservé).
-- Usage : psql -v ON_ERROR_STOP=0 -f 00_harness.sql -f NN_xxx.sql -f 99_report.sql
\set QUIET on
\set ON_ERROR_ROLLBACK on
\pset format unaligned
\pset tuples_only on
begin;
create temp table audit_result(
  id serial, code text, sev text, ok boolean, name text, detail text
) on commit drop;
create or replace function pg_temp.chk(p_code text, p_sev text, p_ok boolean, p_name text, p_detail text default '')
returns void language sql as $$
  insert into audit_result(code, sev, ok, name, detail) values (p_code, p_sev, coalesce(p_ok,false), p_name, p_detail);
$$;
-- Horloge simulée : fc.now() lit le réglage fc.now (sinon l'heure réelle).
create schema fc;
create function fc.now() returns timestamptz language sql stable as
$$ select coalesce(nullif(current_setting('fc.now', true), '')::timestamptz, pg_catalog.now()) $$;
grant usage on schema fc to public;
grant execute on function fc.now() to public;
-- Réécrit une fonction pour qu'elle lise fc.now() au lieu de now().
create or replace function pg_temp.fake_clock(p_regproc regprocedure) returns void language plpgsql as $$
declare d text;
begin
  d := pg_get_functiondef(p_regproc);
  d := replace(d, 'now()', 'fc.now()');
  execute d;
end $$;
-- Contexte club de démo (FC Démo).
select set_config('app.club_id', (select id::text from public.clubs where name='FC Démo'), true);
