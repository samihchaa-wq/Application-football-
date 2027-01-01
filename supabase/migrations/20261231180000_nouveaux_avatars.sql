-- Le nouveau personnage a vingt-trois traits au lieu de quatorze. Ils tiennent
-- dans une seule liste de rangs, dans l'ordre de `TraitAvatar` dans l'appli :
-- un trait de plus se mettra au bout.
--
-- La liste reste vide tant que le joueur n'a rien enregistré avec le nouveau
-- personnage. Son ancien avatar est alors converti à la lecture, jamais réécrit.
alter table public.profile_avatars
  add column look smallint[]
  constraint profile_avatars_look_valid check (
    array_ndims(look) = 1 and array_lower(look, 1) = 1
    and cardinality(look) between 23 and 64
    and 0 <= all(look) and 63 >= all(look)
    and array_position(look, null) is null
  ),
  -- Un premier enregistrement ne remplit que la liste.
  alter column skin set default 2,
  alter column haircut set default 2,
  alter column hair_color set default 1,
  alter column beard set default 0;

create function private.avatar_look(p_avatar public.profile_avatars)
returns smallint[] language sql immutable
set search_path to ''
as $$
  select coalesce(p_avatar.look, array[
    p_avatar.skin,
    0,                                                      -- forme du visage
    ('{0,1,5,0,3}'::smallint[])[p_avatar.features[1] + 1],  -- yeux
    0,                                                      -- leur couleur
    ('{2,0,1,3,4}'::smallint[])[p_avatar.features[2] + 1],  -- leur écart
    0,                                                      -- cils
    ('{0,4,2,3,1}'::smallint[])[p_avatar.features[3] + 1],  -- sourcils
    ('{0,1,2,5,3}'::smallint[])[p_avatar.features[4] + 1],  -- nez
    ('{0,0,4,2,1}'::smallint[])[p_avatar.features[5] + 1],  -- bouche
    0,                                                      -- lèvres
    0,                                                      -- oreilles
    p_avatar.features[6],                                   -- marques
    ('{1,2,3,4,14,13,24,25,20,22,23,3}'::smallint[])[p_avatar.haircut + 1],
    0,                                                      -- côtés
    ('{0,1,2,4,5,6,7,8}'::smallint[])[p_avatar.hair_color + 1],
    case when p_avatar.haircut = 11 then 1 else 0 end,      -- bandeau blanc
    ('{0,1,9,8,6}'::smallint[])[p_avatar.beard + 1],        -- barbe
    0,                                                      -- comme les cheveux
    ('{0,1,2,2,1}'::smallint[])[p_avatar.features[7] + 1],  -- lunettes
    ('{0,0,0,5,2}'::smallint[])[p_avatar.features[7] + 1],  -- leur couleur
    p_avatar.stature,
    p_avatar.build_index,
    p_avatar.shoulders
  ]::smallint[])
$$;
revoke all on function private.avatar_look(public.profile_avatars) from public, anon, authenticated;
grant execute on function private.avatar_look(public.profile_avatars) to club_scope;

-- Les anciens choix restent donnés à côté, pour l'appli déjà ouverte au moment
-- de la mise en ligne.
create or replace function private.avatar_dessin(p_profil uuid, p_avatar public.profile_avatars)
returns jsonb language sql immutable
set search_path to ''
as $$
  select case when p_avatar.profile_id is not null then jsonb_build_object(
    'look', private.avatar_look(p_avatar),
    'peau', p_avatar.skin,
    'coupe', p_avatar.haircut,
    'cheveux', p_avatar.hair_color,
    'barbe', p_avatar.beard,
    'taille', p_avatar.stature,
    'corpulence', p_avatar.build_index,
    'epaules', p_avatar.shoulders,
    'traits', p_avatar.features
  ) end
$$;

-- Les anciennes signatures restent, et ne touchent pas à la nouvelle liste.
create function public.set_my_avatar(p_look integer[]) returns void
language plpgsql security definer
set search_path to ''
as $$
begin
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  if p_look is null then
    raise exception 'Avatar required' using errcode = '23502';
  end if;
  insert into public.profile_avatars (club_id, profile_id, look)
  values (private.current_club_id(), private.uid(), p_look::smallint[])
  on conflict (profile_id) do update
  set look = excluded.look,
      updated_at = now();
end;
$$;
alter function public.set_my_avatar(integer[]) owner to club_scope;
revoke all on function public.set_my_avatar(integer[]) from public, anon;
grant execute on function public.set_my_avatar(integer[]) to authenticated;
