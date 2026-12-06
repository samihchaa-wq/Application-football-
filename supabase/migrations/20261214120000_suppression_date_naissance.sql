-- Suppression totale de la date de naissance.
--
-- Décision produit du 29/11/2026 : la date de naissance n'a aucun usage.
-- On efface la colonne (donc toutes les valeurs déjà saisies), puis on
-- retire le paramètre des fonctions. Le téléphone reste inchangé.
--
-- Sans lien : la déclaration « 15 ans ou plus / moins de 15 ans avec accord
-- d'un parent » (profiles.age_confirmation) est une case cochée à
-- l'inscription, indépendante de cette colonne. Elle n'est pas touchée.

-- 1. Les anciennes signatures (avec la date) disparaissent.
drop function if exists public.set_my_private_details(text, date);
drop function if exists public.admin_set_member_private_details(uuid, text, date);

-- 2. La colonne et sa contrainte.
alter table public.profile_private_details drop column birth_date;

comment on table public.profile_private_details is
  'Téléphone d''un membre. Visible par les membres actifs de son club (Effectif), modifiable par lui-même et par les administrateurs du club.';

-- 3. Lecture : même signature, plus de date.
create or replace function public.get_my_private_details()
returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_uid uuid := private.uid();
  v_row public.profile_private_details;
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = '42501';
  end if;

  select * into v_row
  from public.profile_private_details details
  where details.profile_id = v_uid;

  return jsonb_build_object('phone', v_row.phone);
end;
$$;

create or replace function public.get_club_member_contacts()
returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
begin
  if private.uid() is null then
    raise exception 'Connexion requise.' using errcode = '42501';
  end if;
  if not (select private.is_active_profile()) then
    raise exception 'Compte inactif.' using errcode = '42501';
  end if;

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
  ), '[]'::jsonb);
end;
$$;

-- 4. Écriture : nouvelles signatures (téléphone seul).
create function public.set_my_private_details(p_phone text)
returns jsonb
language plpgsql security definer
set search_path to ''
as $$
declare
  v_uid uuid := private.uid();
  v_phone text := nullif(btrim(p_phone), '');
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = '42501';
  end if;
  if not (select private.is_active_profile()) then
    raise exception 'Compte inactif.' using errcode = '42501';
  end if;
  if v_phone is not null and v_phone !~ '^\+?[0-9][0-9 .()-]{5,24}$' then
    raise exception 'Numéro de téléphone invalide.' using errcode = '22023';
  end if;

  if v_phone is null then
    delete from public.profile_private_details details
    where details.profile_id = v_uid;
  else
    insert into public.profile_private_details as details
      (profile_id, phone, updated_at)
    values (v_uid, v_phone, now())
    on conflict (profile_id) do update
      set phone = excluded.phone,
          updated_at = now();
  end if;

  return jsonb_build_object('phone', v_phone);
end;
$$;

alter function public.set_my_private_details(text) owner to club_scope;
revoke all on function public.set_my_private_details(text) from public, anon;
grant execute on function public.set_my_private_details(text) to authenticated;

create function public.admin_set_member_private_details(
  p_profile_id uuid,
  p_phone text
)
returns jsonb
language plpgsql security definer
set search_path to ''
as $$
declare
  v_phone text := nullif(btrim(p_phone), '');
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.profiles profile
    where profile.id = p_profile_id
      and profile.club_id = (select private.current_club_id())
  ) then
    raise exception 'Membre introuvable dans ce club.' using errcode = 'P0002';
  end if;
  if v_phone is not null and v_phone !~ '^\+?[0-9][0-9 .()-]{5,24}$' then
    raise exception 'Numéro de téléphone invalide.' using errcode = '22023';
  end if;

  if v_phone is null then
    delete from public.profile_private_details details
    where details.profile_id = p_profile_id;
  else
    insert into public.profile_private_details as details
      (profile_id, phone, updated_at)
    values (p_profile_id, v_phone, now())
    on conflict (profile_id) do update
      set phone = excluded.phone,
          updated_at = now();
  end if;

  return jsonb_build_object('profile_id', p_profile_id, 'phone', v_phone);
end;
$$;

alter function public.admin_set_member_private_details(uuid, text)
  owner to club_scope;
revoke all on function public.admin_set_member_private_details(uuid, text)
  from public, anon;
grant execute on function public.admin_set_member_private_details(uuid, text)
  to authenticated, service_role, club_scope;
