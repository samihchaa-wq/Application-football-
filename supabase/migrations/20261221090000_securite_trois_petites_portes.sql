-- Sécurité : trois petites portes à fermer avant l'arrivée d'un 2e club.
-- 1. complete_password_change : un appel direct juste après la pose d'un mot
--    de passe provisoire levait l'obligation de le changer.
-- 2. profile_badge_display_metrics / profile_badge_stars : un administrateur
--    d'un autre club pouvait lire les compteurs d'un joueur d'un autre club.
-- 3. Images : seules les adresses du stockage de l'appli sont acceptées
--    (images de badge, photo d'un invité).
-- Aucun changement de table existante ; migration additive.

-- 1 ------------------------------------------------------------------------
-- Le changement de mot de passe met à jour auth.users.updated_at ; une
-- connexion met à jour last_sign_in_at. On exige donc que la mise à jour soit
-- postérieure à la dernière connexion (marge d'une seconde) ET récente.
create or replace function public.complete_password_change()
returns boolean
language plpgsql
security definer
set search_path to ''
as $$
declare
  actor_id uuid := (select private.uid());
  v_auth_updated timestamptz;
  v_last_sign_in timestamptz;
begin
  if actor_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select u.updated_at, u.last_sign_in_at
    into v_auth_updated, v_last_sign_in
  from auth.users u
  where u.id = actor_id;

  if v_auth_updated is null
     or v_auth_updated < now() - interval '10 minutes'
     or (v_last_sign_in is not null
         and v_auth_updated <= v_last_sign_in + interval '1 second') then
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

-- La fonction appartenait au rôle de cloisonnement (club_scope), qui n'a aucun
-- droit sur le schéma d'authentification : elle échouait donc toujours (« permission
-- denied for schema auth »). Elle repasse au propriétaire postgres ; elle ne
-- touche que la ligne de l'utilisateur connecté.
alter function public.complete_password_change() owner to postgres;

-- 2 ------------------------------------------------------------------------
create or replace function public.profile_badge_display_metrics(p_profile_id uuid)
returns table(metric text, current_value integer, display_value integer)
language plpgsql
stable
security definer
set search_path to ''
as $$
begin
  if p_profile_id is null then
    return;
  end if;

  if p_profile_id is distinct from (select private.uid()) then
    if not public.is_match_staff() then
      raise exception 'Forbidden' using errcode = '42501';
    end if;
    -- Le joueur demandé doit être du même club que l'administrateur.
    if not exists (
      select 1 from public.profiles p
      where p.id = p_profile_id
        and p.club_id = (select private.current_club_id())
    ) then
      raise exception 'Forbidden' using errcode = '42501';
    end if;
  end if;

  return query
  select * from private.profile_badge_display_metrics(p_profile_id);
end;
$$;

create or replace function public.profile_badge_stars(p_profile_id uuid)
returns table(badge_code text, stars integer)
language plpgsql
security definer
set search_path to ''
as $$
begin
  if p_profile_id is null then
    return;
  end if;

  if p_profile_id is distinct from (select private.uid()) then
    if not public.is_match_staff() then
      raise exception 'Forbidden' using errcode = '42501';
    end if;
    if not exists (
      select 1 from public.profiles p
      where p.id = p_profile_id
        and p.club_id = (select private.current_club_id())
    ) then
      raise exception 'Forbidden' using errcode = '42501';
    end if;
  end if;

  return query select * from private.profile_badge_stars(p_profile_id);
end;
$$;

-- 3 ------------------------------------------------------------------------
-- Hôtes de stockage autorisés pour une adresse d'image. Table privée : aucun
-- accès depuis l'appli, seules les fonctions ci-dessous la lisent.
create table if not exists private.allowed_storage_hosts (
  host text primary key check (host = lower(host) and host !~ '[/?#@ ]')
);
alter table private.allowed_storage_hosts enable row level security;
revoke all on private.allowed_storage_hosts from public, anon, authenticated;

insert into private.allowed_storage_hosts (host)
values ('jvxkhgdopslctpcjrhzw.supabase.co')
on conflict do nothing;

-- Vrai pour une adresse https://<hôte autorisé>/storage/v1/object/public/<seau>/<chemin>.
create or replace function private.is_app_storage_url(p_url text, p_bucket text)
returns boolean
language sql
stable
set search_path to ''
as $$
  select p_url ~ ('^https://[^/?#@]+/storage/v1/object/public/' || p_bucket || '/[^?#]+$')
    and exists (
      select 1 from private.allowed_storage_hosts h
      where h.host = lower(substring(p_url from '^https://([^/?#@]+)/'))
    );
$$;
revoke all on function private.is_app_storage_url(text, text) from public, anon, authenticated;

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
  update public.badges set image_url = btrim(p_image_url) where code = btrim(p_badge_code);
  if not found then
    raise exception 'Badge not found' using errcode = 'PT404';
  end if;
  return true;
end;
$function$;

create or replace function public.staff_create_badge(
  p_code text, p_name text, p_emoji text default '🏅'::text,
  p_description text default ''::text, p_image_url text default null::text,
  p_color text default '#C0455B'::text)
returns boolean
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if not private.can_manage_badges() then
    raise exception 'Badge administration access required' using errcode = '42501';
  end if;
  if p_code is null or p_code = '' or p_name is null or p_name = '' then
    raise exception 'code and name are required' using errcode = '22023';
  end if;
  if nullif(btrim(p_image_url), '') is not null
     and not private.is_app_storage_url(btrim(p_image_url), 'badge-images') then
    raise exception 'Badge image must come from badge-images storage' using errcode = '22023';
  end if;
  insert into public.badges(code, name, description, emoji, image_url, color, family, auto, kind, category, metric, threshold, sort_order)
  values (p_code, p_name, coalesce(p_description, ''), coalesce(nullif(p_emoji, ''), '🏅'), nullif(btrim(p_image_url), ''), coalesce(nullif(p_color, ''), '#C0455B'), 'joueur', false, 'custom', 'faits_de_jeu', null, null, 900)
  on conflict (club_id, code) do update
  set name = excluded.name, emoji = excluded.emoji, description = excluded.description, image_url = excluded.image_url, color = excluded.color;
  return true;
end;
$function$;

-- Photo d'un invité : vide, ou le chemin que l'appli envoie
-- (guest/<id de l'invité>/<fichier>), ou une adresse du stockage de l'appli.
create or replace function public.admin_set_guest_photo(p_guest_player_id uuid, p_photo_url text)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_photo text := nullif(btrim(p_photo_url), '');
begin
  perform private.require_sports_management_enabled();
  if not private.is_admin() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;

  if v_photo is not null
     and v_photo !~ ('^guest/' || p_guest_player_id::text || '/[A-Za-z0-9._-]+$')
     and not private.is_app_storage_url(v_photo, 'profile-photos') then
    raise exception 'Guest photo must come from app storage' using errcode = '22023';
  end if;

  update public.guest_players
  set photo_url = v_photo,
      updated_by = (select private.uid()),
      updated_at = now()
  where id = p_guest_player_id;

  if not found then
    raise exception 'Guest not found' using errcode = 'PT404';
  end if;
end;
$function$;
