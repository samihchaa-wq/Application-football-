-- S11 : le code d'invitation était tiré avec random() (non cryptographique),
-- n'expirait jamais et pouvait être essayé sans limite. Désormais :
--   * 10 caractères tirés d'une source aléatoire cryptographique ;
--   * expiration à 30 jours (renouvelée à chaque régénération) ;
--   * au plus 200 recherches réussies par code.
-- Les clubs existants gardent leur code, valable 30 jours à partir de
-- maintenant : un administrateur peut le régénérer à tout moment.

alter table public.clubs
  add column if not exists invite_code_expires_at timestamptz,
  add column if not exists invite_code_uses integer not null default 0;

-- Les nouveaux codes ont 10 caractères : la règle de format accepte 8 à 12.
alter table public.clubs drop constraint clubs_invite_code_check;
alter table public.clubs
  add constraint clubs_invite_code_check
  check (invite_code ~ '^[A-Z2-9]{8,12}$');

update public.clubs
set invite_code_expires_at = now() + interval '30 days'
where invite_code_expires_at is null;

create or replace function private.generate_invite_code() returns text
language plpgsql volatile
set search_path to ''
as $$
declare
  -- Sans 0, 1, I, O : pas de confusion à la lecture. 32 symboles : un octet
  -- aléatoire modulo 32 ne crée aucun biais.
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_bytes bytea;
  v_code text;
  v_index int;
begin
  loop
    -- gen_random_uuid() est cryptographiquement aléatoire ; on évite les
    -- octets 6 et 8 qui portent la version et la variante.
    v_bytes := uuid_send(gen_random_uuid());
    v_code := '';
    foreach v_index in array array[0, 1, 2, 3, 4, 5, 9, 10, 11, 12]
    loop
      v_code := v_code
        || substr(v_alphabet, 1 + (get_byte(v_bytes, v_index) % 32), 1);
    end loop;
    exit when not exists (select 1 from public.clubs where invite_code = v_code);
  end loop;
  return v_code;
end;
$$;

revoke all on function private.generate_invite_code() from public;

create or replace function public.club_for_invite_code(p_code text)
returns table (id uuid, name text)
language plpgsql volatile security definer
set search_path to ''
as $$
declare
  v_club record;
begin
  select club.id, club.name
    into v_club
  from public.clubs club
  where club.invite_code = upper(btrim(coalesce(p_code, '')))
    and club.status = 'active'
    and (club.invite_code_expires_at is null
         or club.invite_code_expires_at > now())
    and club.invite_code_uses < 200
  for update;

  if not found then
    return;
  end if;

  update public.clubs
  set invite_code_uses = invite_code_uses + 1
  where clubs.id = v_club.id;

  id := v_club.id;
  name := v_club.name;
  return next;
end;
$$;

alter function public.club_for_invite_code(text) owner to postgres;
revoke all on function public.club_for_invite_code(text) from public, anon, authenticated;
grant execute on function public.club_for_invite_code(text) to service_role;

create or replace function public.admin_regenerate_club_invite_code() returns text
language plpgsql security definer
set search_path to ''
as $$
declare
  v_code text;
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;

  v_code := private.generate_invite_code();

  update public.clubs
  set invite_code = v_code,
      invite_code_expires_at = now() + interval '30 days',
      invite_code_uses = 0
  where id = (select private.current_club_id());

  if not found then
    raise exception 'Club introuvable.' using errcode = 'P0002';
  end if;

  return v_code;
end;
$$;
