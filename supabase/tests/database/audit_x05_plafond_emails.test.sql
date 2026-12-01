begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select is(public.consume_email_quota(2), true, 'le premier e-mail du jour passe');
select is(public.consume_email_quota(2), true, 'le deuxième passe encore (limite 2)');
select is(public.consume_email_quota(2), false, 'le troisième est refusé (limite 2)');

select ok(
  exists (select 1 from private.payment_alerts
          where kind = 'email_quota' and message like 'Plafond%'),
  'atteindre le plafond crée une alerte pour l''éditeur'
);

select ok(
  not has_function_privilege('authenticated', 'public.consume_email_quota(integer)', 'execute')
  and not has_function_privilege('anon', 'public.consume_email_quota(integer)', 'execute'),
  'seul le serveur peut consommer le quota'
);

select * from finish();
rollback;
