-- Audit L08 : les conditions d'abonnement affichent le prix, l'essai et le
-- parrainage réellement réglés (au lieu de valeurs écrites en dur).
-- Les 4 chiffres de l'offre sont copiés dans une table en lecture seule pour
-- les comptes connectés (copie de private.billing_settings). Un visiteur non
-- connecté ne peut rien lire (règles S14 : aucun droit de données pour anon) ;
-- l'appli lui montre alors les valeurs de référence.
create table public.public_offer_terms (
  singleton boolean primary key default true
    constraint public_offer_terms_singleton_check check (singleton),
  base_price_cents integer not null,
  trial_days integer not null,
  referral_rate_percent integer not null,
  referral_cap_percent integer not null
);

comment on table public.public_offer_terms is
  'Copie publique (lecture seule) du prix, de l''essai et du parrainage, pour les conditions d''abonnement.';

alter table public.public_offer_terms enable row level security;
revoke all on public.public_offer_terms from public, anon, authenticated;
grant select on public.public_offer_terms to authenticated, service_role;
create policy public_offer_terms_read on public.public_offer_terms
  for select to authenticated using (true);
create policy active_authenticated_profile_only on public.public_offer_terms
  as restrictive for all to authenticated
  using ((select private.is_active_profile()))
  with check ((select private.is_active_profile()));

create function private.sync_public_offer_terms() returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  insert into public.public_offer_terms as t (
    singleton, base_price_cents, trial_days, referral_rate_percent, referral_cap_percent
  ) values (
    true, new.base_price_cents, new.trial_days, new.referral_rate_percent, new.referral_cap_percent
  )
  on conflict (singleton) do update set
    base_price_cents = excluded.base_price_cents,
    trial_days = excluded.trial_days,
    referral_rate_percent = excluded.referral_rate_percent,
    referral_cap_percent = excluded.referral_cap_percent;
  return new;
end;
$$;
revoke all on function private.sync_public_offer_terms() from public, anon, authenticated;

create trigger billing_settings_sync_public
  after insert or update on private.billing_settings
  for each row execute function private.sync_public_offer_terms();

insert into public.public_offer_terms (
  base_price_cents, trial_days, referral_rate_percent, referral_cap_percent
)
select base_price_cents, trial_days, referral_rate_percent, referral_cap_percent
from private.billing_settings
limit 1;
