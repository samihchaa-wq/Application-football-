begin;

set local search_path = public, extensions, pg_catalog;
select plan(5);

delete from private.calendar_feed_misses;

select is(
  (select count(*) filter (where ok)::integer
   from (select public.consume_calendar_miss_limit(repeat('a', 64)) as ok
         from generate_series(1, 31)) attempts),
  30,
  'calendar-feed : 30 liens inconnus acceptés par minute et par adresse'
);

select is(
  public.consume_calendar_miss_limit(repeat('a', 64)),
  false,
  'calendar-feed : le 31e lien inconnu de la minute est refusé'
);

select is(
  public.consume_calendar_miss_limit(repeat('b', 64)),
  true,
  'calendar-feed : une autre adresse a son propre compteur'
);

insert into private.calendar_feed_misses(origin_hash, attempted_at)
select repeat('c', 64), now() - interval '2 minutes'
from generate_series(1, 40);
select is(
  public.consume_calendar_miss_limit(repeat('c', 64)),
  true,
  'calendar-feed : le compteur repart après une minute'
);

select ok(
  not has_function_privilege('authenticated', 'public.consume_calendar_miss_limit(text)', 'execute')
  and not has_function_privilege('anon', 'public.consume_calendar_miss_limit(text)', 'execute')
  and has_function_privilege('service_role', 'public.consume_calendar_miss_limit(text)', 'execute'),
  'le frein reste réservé aux fonctions Edge'
);

select * from finish();
rollback;
