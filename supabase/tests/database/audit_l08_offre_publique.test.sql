begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select ok(
  has_function_privilege('anon', 'public.public_offer_terms()', 'EXECUTE'),
  'les conditions d''abonnement se lisent sans connexion'
);

select is(
  (select jsonb_object_keys_count from (
    select count(*) as jsonb_object_keys_count
    from jsonb_object_keys(public.public_offer_terms())
  ) k),
  4::bigint,
  'seuls 4 chiffres de l''offre sont exposés'
);

select is(
  (public.public_offer_terms() ->> 'base_price_cents')::integer,
  (select base_price_cents from private.billing_settings),
  'le prix publié est le prix réglé'
);

select * from finish();
rollback;
