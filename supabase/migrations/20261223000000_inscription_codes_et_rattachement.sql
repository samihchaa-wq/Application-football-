-- Inscription : trois trous.
--  * un code d'invitation expiré, épuisé ou d'un club suspendu répondait
--    « code inconnu » : on peut maintenant dire pourquoi ;
--  * un rattachement à un club qui échoue en cours laissait un profil
--    « fantôme » : le joueur était bloqué au 2e essai (« appartient déjà à un
--    club ») : une fonction retire ce profil inachevé ;
--  * une adresse e-mail déjà confirmée sur un autre compte était ignorée en
--    silence : on retrouve l'identifiant de ce compte pour l'écrire à son
--    propriétaire (jamais à l'écran de l'inscrit).

-- Pourquoi un code ne mène à aucun club. Ne change aucun compteur.
create or replace function public.invite_code_failure_reason(p_code text)
returns text
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_club record;
begin
  select club.status, club.invite_code_expires_at, club.invite_code_uses
    into v_club
  from public.clubs club
  where club.invite_code = upper(btrim(coalesce(p_code, '')));

  if not found then
    return 'unknown';
  end if;
  if v_club.status <> 'active' then
    return 'inactive';
  end if;
  if v_club.invite_code_expires_at is not null
     and v_club.invite_code_expires_at <= now() then
    return 'expired';
  end if;
  if v_club.invite_code_uses >= 200 then
    return 'exhausted';
  end if;
  return 'unknown';
end;
$$;

alter function public.invite_code_failure_reason(text) owner to postgres;
revoke all on function public.invite_code_failure_reason(text) from public, anon, authenticated;
grant execute on function public.invite_code_failure_reason(text) to service_role;

-- Retire le profil créé par un rattachement qui a échoué avant la fin. Ne
-- touche qu'un profil encore en attente, dans le club visé ; le compte de
-- connexion reste intact, la personne peut refaire une tentative.
create or replace function public.discard_unfinished_profile(
  p_user_id uuid,
  p_club_id uuid
) returns boolean
language plpgsql security definer
set search_path to ''
as $$
declare
  v_deleted integer;
begin
  perform set_config('app.club_id', p_club_id::text, true);

  delete from public.profiles profile
  where profile.id = p_user_id
    and profile.club_id = p_club_id
    and profile.status = 'pending';
  get diagnostics v_deleted = row_count;
  return v_deleted > 0;
end;
$$;

alter function public.discard_unfinished_profile(uuid, uuid) owner to postgres;
revoke all on function public.discard_unfinished_profile(uuid, uuid) from public, anon, authenticated;
grant execute on function public.discard_unfinished_profile(uuid, uuid) to service_role;

-- Identifiant du compte qui porte une adresse confirmée (null si aucune).
create or replace function public.username_for_confirmed_email(p_email text)
returns text
language sql stable security definer
set search_path to ''
as $$
  select profile.username
  from public.profiles profile
  where profile.contact_email = lower(btrim(coalesce(p_email, '')))
    and profile.username is not null
  limit 1;
$$;

alter function public.username_for_confirmed_email(text) owner to postgres;
revoke all on function public.username_for_confirmed_email(text) from public, anon, authenticated;
grant execute on function public.username_for_confirmed_email(text) to service_role;
