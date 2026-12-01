begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select ok(
  has_table_privilege('anon', 'public.public_offer_terms', 'SELECT')
  and not has_table_privilege('anon', 'public.public_offer_terms', 'INSERT')
  and not has_table_privilege('authenticated', 'public.public_offer_terms', 'UPDATE'),
  'les conditions se lisent sans connexion, personne ne peut les modifier'
);

select is(
  (select base_price_cents from public.public_offer_terms),
  (select base_price_cents from private.billing_settings),
  'le prix publié est le prix réglé'
);

update private.billing_settings set trial_days = 45;
select is(
  (select trial_days from public.public_offer_terms), 45,
  'un changement de réglage est recopié dans la copie publique'
);

select * from finish();
rollback;
