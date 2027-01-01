-- L'avatar d'un membre du club, pour sa fiche joueur. Rien s'il n'en a pas
-- choisi, ou s'il est d'un autre club : l'appli montre alors celui de base.
create function public.get_member_avatar(p_profile_id uuid) returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
begin
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  return (
    select private.avatar_dessin(avatar.profile_id, avatar)
    from public.profile_avatars avatar
    where avatar.profile_id = p_profile_id
      and avatar.club_id = private.current_club_id()
  );
end;
$$;
alter function public.get_member_avatar(uuid) owner to club_scope;
revoke all on function public.get_member_avatar(uuid) from public, anon;
grant execute on function public.get_member_avatar(uuid) to authenticated;
