begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into public.clubs (name, short_name, invite_code, status)
values ('Club TA3 A', 'TA3A', 'TA3CODEA', 'active'), ('Club TA3 B', 'TA3B', 'TA3CODEB', 'active');

select lives_ok(
  $$select private.run_for_each_club('select 1/0')$$,
  'une tâche en échec ne casse pas la boucle'
);

select is(
  (select count(*)::int from private.payment_alerts
    where kind = 'task_failed' and message like '%division%'),
  1,
  'une seule alerte par tâche et par jour, même avec plusieurs clubs en échec'
);

select lives_ok(
  $$select private.run_for_each_club('select 1')$$,
  'une tâche saine ne crée aucune alerte'
);
select is(
  (select count(*)::int from private.payment_alerts where kind = 'task_failed'),
  1,
  'toujours une seule alerte'
);

select * from finish();
rollback;
