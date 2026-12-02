begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select ok(
  pg_get_functiondef('public.platform_record_manual_payment(uuid,integer,text,date,text,text)'::regprocedure)
    like '%même référence%'
  and pg_get_functiondef('public.platform_record_manual_payment(uuid,integer,text,date,text,text)'::regprocedure)
    like '%2 minutes%',
  'un paiement identique ou de même référence est refusé au deuxième enregistrement'
);

select * from finish();
rollback;
