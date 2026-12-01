-- Audit L08 : les conditions d'abonnement affichent le prix, l'essai et le
-- parrainage réellement réglés (au lieu de valeurs écrites en dur).
-- Fonction lisible sans connexion : les conditions se lisent avant de créer un
-- compte. Elle ne renvoie que les 4 chiffres de l'offre commerciale.
create or replace function public.public_offer_terms() returns jsonb
language sql stable security definer
set search_path to ''
as $$
  select jsonb_build_object(
    'base_price_cents', settings.base_price_cents,
    'trial_days', settings.trial_days,
    'referral_rate_percent', settings.referral_rate_percent,
    'referral_cap_percent', settings.referral_cap_percent
  )
  from private.billing_settings settings
  limit 1;
$$;

revoke all on function public.public_offer_terms() from public;
grant execute on function public.public_offer_terms() to anon, authenticated, service_role;
comment on function public.public_offer_terms() is
  'Offre commerciale publique (prix, essai, parrainage) pour les conditions d''abonnement.';
