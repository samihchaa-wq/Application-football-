-- Connexion par e-mail : l'identifiant du compte n'est plus révélé à un inconnu.
--
-- Avant : « resolve-login » renvoyait l'identifiant interne du compte pour
-- n'importe quelle adresse confirmée. Quelqu'un qui tapait l'adresse d'un
-- joueur apprenait ainsi qu'elle a un compte ET son identifiant (défaut 7 du
-- chantier du 21/12).
-- Maintenant : l'identifiant n'est rendu que si le mot de passe saisi est le
-- bon (comparé ici, comme le fait l'authentification). Mauvais mot de passe ou
-- adresse inconnue : même réponse vide, et même effort de calcul. Réservée à la
-- clé de service ; le mot de passe n'est ni gardé ni écrit.
create or replace function public.resolve_login_with_password(p_email text, p_password text)
returns text
language plpgsql security definer
set search_path to ''
as $$
declare
  v_auth_email text;
  v_hash text;
begin
  select account.auth_email into v_auth_email
  from public.profile_for_login_email(p_email) account
  limit 1;

  if v_auth_email is not null then
    select users.encrypted_password into v_hash
    from auth.users users
    where users.email = v_auth_email;
  end if;

  if v_hash is null or v_hash = '' or coalesce(p_password, '') = '' then
    -- Même durée de calcul que pour un vrai compte.
    perform extensions.crypt(
      coalesce(p_password, ''), extensions.gen_salt('bf', 10)
    );
    return null;
  end if;

  if extensions.crypt(p_password, v_hash) = v_hash then
    return v_auth_email;
  end if;
  return null;
end;
$$;

alter function public.resolve_login_with_password(text, text) owner to postgres;
revoke all on function public.resolve_login_with_password(text, text)
  from public, anon, authenticated;
grant execute on function public.resolve_login_with_password(text, text) to service_role;
