-- Yeux, écart, sourcils, nez, bouche, marques et lunettes. La valeur
-- zéro conserve le dessin original pour chaque trait.
alter table public.profile_avatars
  add column features smallint[] not null default '{0,0,0,0,0,0,0}'
  constraint profile_avatars_features_valid check (
    array_dims(features) is not distinct from '[1:7]'
    and 0 <= all(features) and 4 >= all(features)
    and array_position(features, null) is null
  );

-- Sans personnalisation on laisse le client afficher son modèle d'origine.
-- Conserver la signature pour les deux lectures, Profil et match.
create or replace function private.avatar_dessin(p_profil uuid, p_avatar public.profile_avatars)
returns jsonb language sql immutable
set search_path to ''
as $$
  select case when p_avatar.profile_id is not null then jsonb_build_object(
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

-- Les anciennes signatures ne touchent pas aux traits choisis.
create function public.set_my_avatar(
  p_peau integer,
  p_coupe integer,
  p_cheveux integer,
  p_barbe integer,
  p_taille integer,
  p_corpulence integer,
  p_epaules integer,
  p_traits integer[]
) returns void
language plpgsql security definer
set search_path to ''
as $$
begin
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  insert into public.profile_avatars
    (club_id, profile_id, skin, haircut, hair_color, beard, stature, build_index, shoulders, features)
  values (
    private.current_club_id(), private.uid(),
    p_peau, p_coupe, p_cheveux, p_barbe, p_taille, p_corpulence, p_epaules, p_traits::smallint[]
  )
  on conflict (profile_id) do update
  set skin = excluded.skin,
      haircut = excluded.haircut,
      hair_color = excluded.hair_color,
      beard = excluded.beard,
      stature = excluded.stature,
      build_index = excluded.build_index,
      shoulders = excluded.shoulders,
      features = excluded.features,
      updated_at = now();
end;
$$;
alter function public.set_my_avatar(integer, integer, integer, integer, integer, integer, integer, integer[]) owner to club_scope;
revoke all on function public.set_my_avatar(integer, integer, integer, integer, integer, integer, integer, integer[]) from public, anon;
grant execute on function public.set_my_avatar(integer, integer, integer, integer, integer, integer, integer, integer[]) to authenticated;
