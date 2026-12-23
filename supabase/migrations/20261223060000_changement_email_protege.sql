-- Adresse e-mail du compte : une session laissée ouverte ne suffit plus.
--
-- Avant : quelqu'un qui prenait un téléphone déjà connecté pouvait mettre sa
-- propre adresse sur le compte, la confirmer, puis passer par « Mot de passe
-- oublié » pour garder le compte. Rien n'était demandé, personne n'était
-- prévenu.
-- Maintenant :
-- 1. la fonction « account-email » exige le mot de passe actuel avant de
--    changer l'adresse (vérifié ici, jamais gardé ni écrit) ;
-- 2. l'ancienne adresse confirmée reçoit un message ;
-- 3. si le propriétaire change son mot de passe après ce message, le lien de
--    confirmation déjà parti ne sert plus à rien.

alter table private.email_confirmations
  add column if not exists password_digest text;

comment on column private.email_confirmations.password_digest is
  'Rempli seulement quand la demande remplace une adresse déjà confirmée : '
  'empreinte du mot de passe (déjà chiffré) au moment de la demande. Un mot de '
  'passe changé depuis annule le lien.';

-- Comparaison d'un mot de passe avec son empreinte. Les comptes créés hors de
-- l'inscription (club de démonstration, compte ajouté à la main) portent la
-- variante « 2b » ou « 2y », même calcul que « 2a » mais inconnue de la base :
-- leur bon mot de passe était refusé à la connexion par e-mail.
create or replace function private.password_matches_hash(
  p_password text,
  p_hash text
) returns boolean
language sql immutable
set search_path to ''
as $$
  select coalesce(p_password, '') <> '' and coalesce(p_hash, '') <> ''
    and extensions.crypt(
      p_password, regexp_replace(p_hash, '^\$2[by]\$', '$2a$')
    ) = regexp_replace(p_hash, '^\$2[by]\$', '$2a$');
$$;

revoke all on function private.password_matches_hash(text, text)
  from public, anon, authenticated;

create or replace function public.resolve_login_with_password(
  p_email text,
  p_password text
) returns text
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

  if private.password_matches_hash(p_password, v_hash) then
    return v_auth_email;
  end if;
  return null;
end;
$$;

create or replace function public.account_password_matches(
  p_profile_id uuid,
  p_password text
) returns boolean
language sql stable security definer
set search_path to ''
as $$
  select coalesce((
    select private.password_matches_hash(p_password, users.encrypted_password)
    from auth.users users
    where users.id = p_profile_id
  ), false);
$$;

alter function public.account_password_matches(uuid, text) owner to postgres;
revoke all on function public.account_password_matches(uuid, text)
  from public, anon, authenticated;
grant execute on function public.account_password_matches(uuid, text)
  to service_role;

create or replace function public.request_contact_email(
  p_profile_id uuid,
  p_email text,
  p_token_hash text
) returns boolean
language plpgsql security definer
set search_path to ''
as $$
declare
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_confirmed text;
  v_password_digest text;
begin
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'
     or char_length(v_email) > 254 then
    raise exception 'Adresse e-mail invalide.' using errcode = '22023';
  end if;

  select profile.contact_email into v_confirmed
  from public.profiles profile
  where profile.id = p_profile_id;
  if not found then
    raise exception 'Compte introuvable.' using errcode = 'PT404';
  end if;

  if exists (
    select 1 from public.profiles
    where contact_email = v_email and id <> p_profile_id
  ) then
    return false;
  end if;

  -- Déjà confirmée sur ce compte : rien à refaire.
  if v_confirmed = v_email then
    update public.profiles set pending_contact_email = null
    where id = p_profile_id and pending_contact_email is not null;
    return false;
  end if;

  if v_confirmed is not null then
    select encode(
        extensions.digest(users.encrypted_password, 'sha256'), 'hex')
      into v_password_digest
    from auth.users users
    where users.id = p_profile_id;
  end if;

  update public.profiles
  set pending_contact_email = v_email
  where id = p_profile_id;

  delete from private.email_confirmations
  where profile_id = p_profile_id and used_at is null;

  insert into private.email_confirmations (
    profile_id, email, token_hash, password_digest
  )
  values (p_profile_id, v_email, p_token_hash, v_password_digest);
  return true;
end;
$$;

create or replace function public.confirm_contact_email(p_token_hash text)
returns boolean
language plpgsql security definer
set search_path to ''
as $$
declare
  v_row private.email_confirmations;
begin
  select * into v_row
  from private.email_confirmations
  where token_hash = p_token_hash
    and used_at is null
    and expires_at > now()
  for update;

  if v_row.id is null then
    -- Lien rejoué peu après un succès : la confirmation est déjà acquise.
    return exists (
      select 1
      from private.email_confirmations used_link
      join public.profiles profile on profile.id = used_link.profile_id
      where used_link.token_hash = p_token_hash
        and used_link.used_at > now() - interval '10 minutes'
        and profile.contact_email = used_link.email
        and profile.contact_email_confirmed_at is not null
    );
  end if;

  update private.email_confirmations set used_at = now() where id = v_row.id;

  -- Mot de passe changé depuis la demande de remplacement : la demande ne
  -- vaut plus, l'ancienne adresse reste celle du compte.
  if v_row.password_digest is not null and not exists (
    select 1 from auth.users users
    where users.id = v_row.profile_id
      and encode(extensions.digest(users.encrypted_password, 'sha256'), 'hex')
        = v_row.password_digest
  ) then
    update public.profiles set pending_contact_email = null
    where id = v_row.profile_id and pending_contact_email = v_row.email;
    return false;
  end if;

  if exists (
    select 1 from public.profiles
    where contact_email = v_row.email and id <> v_row.profile_id
  ) then
    return false;
  end if;

  update public.profiles
  set contact_email = v_row.email,
      contact_email_confirmed_at = now(),
      pending_contact_email = null
  where id = v_row.profile_id
    and pending_contact_email = v_row.email;

  return found;
end;
$$;
