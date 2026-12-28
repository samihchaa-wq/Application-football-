begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(2);

select ok(
  position('select min(event.created_at)' in
    pg_get_functiondef('private.build_year_wrapped(integer)'::regprocedure)) > 0,
  'récap de l''année : délai compté sur la première réponse'
);
select ok(
  position('select min(event.created_at)' in
    pg_get_functiondef('private.build_season_wrapped(uuid)'::regprocedure)) > 0,
  'récap de saison : délai compté sur la première réponse'
);

select * from finish();
rollback;
