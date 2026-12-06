begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select ok(to_regprocedure('public.push_closing_reminders()') is null
  and to_regprocedure('public.push_on_match_insert()') is null,
  'les deux fonctions mortes ont disparu');

insert into public.push_delivery_log (kind, success, created_at)
values ('test', true, now() - interval '100 days'), ('test', true, now() - interval '10 days');

select is(private.purge_notification_journals(), 1, 'seule la ligne de plus de 90 jours est purgée');
select is((select count(*)::int from public.push_delivery_log where kind = 'test'
  and created_at > now() - interval '20 days'), 1, 'la ligne récente reste');

select ok(exists (select 1 from cron.job where jobname = 'purge-notification-journals'),
  'la purge est planifiée');
select ok(
  not has_function_privilege('authenticated', 'private.purge_notification_journals(timestamptz)', 'execute'),
  'un compte ne peut pas lancer la purge');

select * from finish();
rollback;
