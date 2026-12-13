-- Connexion par e-mail d'un compte en attente de validation.
--
-- Avant : la recherche par e-mail ne retrouvait que les comptes actifs avec
-- une adresse confirmée. Un joueur qui vient de s'inscrire (compte « en
-- attente », adresse pas encore confirmée) saisissait son e-mail et le bon mot
-- de passe, et voyait « Connexion impossible » au lieu de l'écran d'attente.
--
-- Cette fonction sert uniquement à la connexion. La récupération de mot de
-- passe garde profile_for_recovery_email (comptes actifs, adresse confirmée).
--
-- Règles :
-- 1. une adresse confirmée retrouve son compte, actif ou en attente ;
-- 2. à défaut, une adresse seulement saisie (pas encore confirmée) retrouve un
--    compte en attente, mais seulement si un seul compte en attente la porte :
--    deux comptes qui la portent = aucun résultat, pour qu'une adresse saisie
--    par un tiers ne détourne jamais la connexion d'un autre.
create function public.profile_for_login_email(p_email text)
returns table (auth_email text)
language sql stable security definer
set search_path to ''
as $$
  with wanted as (
    select lower(btrim(coalesce(p_email, ''))) as email
  ),
  confirmed as (
    select profile.email as auth_email
    from public.profiles profile, wanted
    where profile.contact_email = wanted.email
      and profile.status in ('active', 'pending')
  ),
  typed as (
    select profile.email as auth_email
    from public.profiles profile, wanted
    where profile.pending_contact_email = wanted.email
      and profile.status = 'pending'
  )
  select confirmed.auth_email from confirmed
  union all
  select typed.auth_email
  from typed
  where not exists (select 1 from confirmed)
    and (select count(*) from typed) = 1;
$$;

alter function public.profile_for_login_email(text) owner to postgres;
revoke all on function public.profile_for_login_email(text)
  from public, anon, authenticated;
grant execute on function public.profile_for_login_email(text) to service_role;
