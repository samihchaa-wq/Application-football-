begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- CHG-02 : la tâche planifiée du direct ne parcourt que les clubs concernés.
select ok(
  (select command like '%run_for_each_club_with_due_live_events%process_due_match_live_notifications%'
     from cron.job where jobname = 'live-match-notification-dispatch'),
  'la tâche du direct passe par la boucle limitée aux clubs avec des événements échus'
);
select ok(
  not has_function_privilege('authenticated',
    'private.run_for_each_club_with_due_live_events(text)', 'EXECUTE'),
  'un compte connecté ne peut pas lancer la boucle'
);

create temporary table passages (n integer) on commit drop;
select private.run_for_each_club_with_due_live_events('insert into pg_temp.passages values (1)');
select is((select count(*) from passages), 0::bigint,
  'sans événement de direct en attente, aucun club n''est parcouru');

select * from finish();
rollback;
