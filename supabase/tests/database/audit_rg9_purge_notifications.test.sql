begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select is(
  (select count(*)::int from cron.job where jobname = 'purge-notification-history'),
  1, 'la purge nocturne de l''historique des notifications est planifiée');
select ok(
  (select command from cron.job where jobname = 'purge-notification-history') like '%90 days%',
  'elle efface au-delà de 90 jours');

select * from finish();
rollback;
