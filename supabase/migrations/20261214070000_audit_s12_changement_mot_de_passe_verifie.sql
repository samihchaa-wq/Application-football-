-- S12 : complete_password_change levait l'obligation de changer le mot de passe
-- sans vérifier qu'un changement avait eu lieu (un appel direct suffisait).
-- On exige maintenant que le compte d'authentification ait été modifié dans les
-- 10 dernières minutes (le changement de mot de passe met à jour cette date).

create or replace function public.complete_password_change()
returns boolean
language plpgsql
security definer
set search_path to ''
as $$
declare
  actor_id uuid := (select private.uid());
  v_auth_updated timestamptz;
begin
  if actor_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select u.updated_at
    into v_auth_updated
  from auth.users u
  where u.id = actor_id;

  if v_auth_updated is null or v_auth_updated < now() - interval '10 minutes' then
    raise exception 'Password change not detected' using errcode = '42501';
  end if;

  update public.profiles
  set must_change_password = false,
      password_set = true,
      updated_at = now()
  where id = actor_id
    and status = 'active';

  if not found then
    raise exception 'Active profile not found' using errcode = '42501';
  end if;

  return true;
end;
$$;
