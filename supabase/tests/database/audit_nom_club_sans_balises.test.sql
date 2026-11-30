begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select throws_ok(
  $$insert into public.clubs (name, short_name) values ('<script>alert(1)</script>', 'TST')$$,
  '23514',
  null,
  'un nom de club avec des chevrons est refusé'
);

select throws_ok(
  $$insert into public.clubs (name, short_name) values ('Club Test', '<b>')$$,
  '23514',
  null,
  'un nom court avec des chevrons est refusé'
);

select lives_ok(
  $$insert into public.clubs (name, short_name) values ('Club Test Ordinaire', 'CTO')$$,
  'un nom ordinaire reste accepté'
);

select * from finish();
rollback;
