-- Confirmation d'e-mail : un lien déjà utilisé depuis moins de 10 minutes, pour
-- la même adresse déjà confirmée, répond « confirmé » au lieu d'une erreur.
-- Cas réel : sur iPhone l'appli se recharge et rejoue le lien quelques secondes
-- après le premier appel (ou la personne ouvre deux fois le même lien) ; le
-- compte était bien confirmé mais l'écran affichait « lien déjà utilisé ».
-- Au-delà de 10 minutes, ou pour une autre adresse, un lien utilisé reste refusé.
create or replace function public.confirm_contact_email(p_token_hash text) returns boolean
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
