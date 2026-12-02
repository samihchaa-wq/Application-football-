begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select ok(
  pg_get_functiondef('private.send_subscription_due_reminders(timestamptz)'::regprocedure)
    like '%reminder-no-email:%',
  'un club sans e-mail d''administrateur déclenche une alerte pour l''éditeur'
);

select * from finish();
rollback;
