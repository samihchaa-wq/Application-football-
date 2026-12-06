begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
insert into test_clubs
select 'a', (public.create_club('Club LG8', 'LGHUIT', '#112233', '#FFFFFF', 'Europe/Paris', null)).id;

select set_config('app.club_id', (select id::text from test_clubs where label = 'a'), true);

update public.club_subscriptions
set base_price_cents = 4900, price_per_player_cents = 1000
where club_id = (select id from test_clubs where label = 'a');

select is(
  (private.club_subscription_summary() ->> 'yearly_amount_cents')::int,
  4900,
  'LG8 : le montant annuel est le forfait, sans prix par joueur'
);
select ok(
  not (private.club_subscription_summary() ? 'price_per_player_cents'),
  'LG8 : le résumé n’expose plus de prix par joueur'
);

select * from finish();
rollback;
