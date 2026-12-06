begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select ok(
  exists (
    select 1 from pg_trigger
    where tgname = 'guard_season_player_delete'
      and tgrelid = 'public.season_players'::regclass
      and not tgisinternal
  ),
  'la suppression d''un joueur passe par une garde'
);

select ok(
  pg_get_functiondef('private.guard_season_player_delete()'::regprocedure) like '%match_player_stats%'
  and pg_get_functiondef('private.guard_season_player_delete()'::regprocedure) like '%match_man_of_match%',
  'la garde regarde les statistiques et les hommes du match'
);

select ok(
  not has_function_privilege('authenticated', 'private.guard_season_player_delete()', 'execute'),
  'la garde n''est pas appelable à la main'
);

select * from finish();
rollback;
