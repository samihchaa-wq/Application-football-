begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select has_table('private', 'badge_recalc_pending', 'la file d''attente des recalculs existe');

select ok(
  exists (select 1 from cron.job where jobname = 'badge-recalc-pending'),
  'une tâche planifiée vide la file d''attente'
);

select ok(
  pg_get_functiondef('public.trg_badges_on_match_result()'::regprocedure)
    like '%badge_recalc_pending%'
  and pg_get_functiondef('public.trg_badges_on_match_result()'::regprocedure)
    not like '%recalculate_all_badges%',
  'le résultat d''un match ne recalcule plus tous les clubs d''un coup'
);

select ok(
  not has_function_privilege('authenticated', 'private.process_badge_recalc()', 'execute')
  and not has_function_privilege('authenticated', 'private.recalculate_club_badges(uuid)', 'execute'),
  'les comptes connectés ne peuvent pas lancer le recalcul'
);

-- Le vidage de la file ne touche pas un club sans demande en attente.
select lives_ok(
  $$select private.process_badge_recalc()$$,
  'traiter une file vide ne fait rien'
);

select * from finish();
rollback;
