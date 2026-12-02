-- Audit L02 : le téléphone d'un membre n'est plus visible de tous les
-- membres du club (mineurs compris). Les administrateurs voient les
-- téléphones de tous les membres actifs du club ; un membre ne voit que le sien.
create or replace function public.get_club_member_contacts()
returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_is_admin boolean;
begin
  if private.uid() is null then
    raise exception 'Connexion requise.' using errcode = '42501';
  end if;
  if not (select private.is_active_profile()) then
    raise exception 'Compte inactif.' using errcode = '42501';
  end if;
  v_is_admin := (select private.is_admin());

  return coalesce((
    select jsonb_agg(
      jsonb_build_object(
        'profile_id', details.profile_id,
        'phone', details.phone
      )
      order by details.profile_id
    )
    from public.profile_private_details details
    join public.profiles profile on profile.id = details.profile_id
    where profile.status = 'active'
      and profile.club_id = (select private.current_club_id())
      and details.club_id = (select private.current_club_id())
      and (v_is_admin or details.profile_id = private.uid())
  ), '[]'::jsonb);
end;
$$;

comment on table public.profile_private_details is
  'Téléphone d''un membre. Visible par les administrateurs de son club et par lui-même, modifiable par lui-même et par les administrateurs du club.';
