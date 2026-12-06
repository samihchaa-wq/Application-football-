begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select is(
  (select count(*)::int from information_schema.columns
   where table_schema = 'public' and table_name = 'profiles'
     and column_name in ('notify_prediction_open', 'notify_match_reminders')),
  0, 'LG15 : les deux préférences mortes n’existent plus'
);
select is(
  to_regprocedure('public.update_my_app_preferences(boolean,boolean,boolean)')::text,
  null, 'LG15 : l’ancienne fonction qui les écrivait n’existe plus'
);
select is(
  (select count(*)::int from information_schema.columns
   where table_schema = 'public' and table_name = 'profiles'
     and column_name in ('notify_prediction_reminders', 'notify_motm_vote',
       'notify_convocation', 'notify_composition', 'notify_badges')),
  5, 'LG15 : les préférences utilisées restent'
);

select * from finish();
rollback;
