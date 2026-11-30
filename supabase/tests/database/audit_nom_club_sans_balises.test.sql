begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select throws_ok(
  $$insert into public.clubs (name, short_name, invite_code) values ('<script>alert(1)</script>', 'TST', 'TSTCODE1')$$,
  '23514',
  null,
  'un nom de club avec des chevrons est refusé'
);

select throws_ok(
  $$insert into public.clubs (name, short_name, invite_code) values ('Club Test', '<b>', 'TSTCODE2')$$,
  '23514',
  null,
  'un nom court avec des chevrons est refusé'
);

select lives_ok(
  $$insert into public.clubs (name, short_name, invite_code) values ('Club Test Ordinaire', 'CTO', 'TSTCODE3')$$,
  'un nom ordinaire reste accepté'
);

select * from finish();
rollback;
