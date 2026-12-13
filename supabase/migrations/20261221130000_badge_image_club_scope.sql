-- Faille corrigée : un administrateur pouvait changer l'image d'un badge d'un
-- autre club.
--
-- Avant : staff_update_badge_image cherchait le badge par son code seul. Comme
-- tous les clubs ont les mêmes codes (« goals__50 »…) et que la fonction
-- tourne avec des droits qui ignorent le cloisonnement, l'image changeait dans
-- TOUS les clubs.
-- Maintenant : seul le badge du club de l'administrateur est modifié.
--
-- Ne change pas : les droits d'accès, les contrôles sur l'adresse de l'image,
-- le message « Badge not found » (PT404) quand le badge n'existe pas dans le
-- club. Corps de départ = celui de la production (md5 vérifié le 13/12).

create or replace function public.staff_update_badge_image(p_badge_code text, p_image_url text)
returns boolean
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if not private.can_manage_badges() then
    raise exception 'Badge administration access required' using errcode = '42501';
  end if;
  if nullif(btrim(p_badge_code), '') is null then
    raise exception 'Badge code is required' using errcode = '22023';
  end if;
  if nullif(btrim(p_image_url), '') is null then
    raise exception 'Badge image URL is required' using errcode = '22023';
  end if;
  if not private.is_app_storage_url(btrim(p_image_url), 'badge-images') then
    raise exception 'Badge image must come from badge-images storage' using errcode = '22023';
  end if;
  update public.badges
  set image_url = btrim(p_image_url)
  where code = btrim(p_badge_code)
    and club_id = (select private.current_club_id());
  if not found then
    raise exception 'Badge not found' using errcode = 'PT404';
  end if;
  return true;
end;
$function$;
