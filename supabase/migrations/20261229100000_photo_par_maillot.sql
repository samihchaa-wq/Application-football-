-- Photos des joueurs : l'administrateur choisit.
--
-- « single » : une seule photo, montrée telle quelle. « per_kit » : une photo
-- par maillot. « drawn_kit » : le maillot dessiné sur les photos sans fond.
-- La photo habituelle (profiles.photo_url, season_players.photo_url) reste
-- celle du maillot par défaut ; seules les autres sont rangées ici.
-- Les fichiers vont dans le même dossier que la photo habituelle : les règles
-- de dépôt, de lecture et de quota existantes s'appliquent telles quelles.

alter table public.clubs
  add column player_photo_mode text not null default 'single'
    check (player_photo_mode in ('single', 'per_kit', 'drawn_kit'));
comment on column public.clubs.player_photo_mode is
  'Photos des joueurs : une seule, une par maillot, ou maillot dessiné dessus.';

create table public.player_kit_photos (
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null references public.clubs(id) on delete cascade,
  profile_id uuid references public.profiles(id) on delete cascade,
  season_player_id uuid references public.season_players(id) on delete cascade,
  kit_slot text not null
    check (kit_slot ~ '^(france|orange|blue|kit_[a-z0-9_]{1,48})$'),
  photo_path text not null check (char_length(photo_path) <= 200),
  updated_at timestamptz not null default now(),
  check (num_nonnulls(profile_id, season_player_id) = 1)
);
create unique index player_kit_photos_profile_slot
  on public.player_kit_photos (profile_id, kit_slot) where profile_id is not null;
create unique index player_kit_photos_season_player_slot
  on public.player_kit_photos (season_player_id, kit_slot)
  where season_player_id is not null;
create index player_kit_photos_club_idx on public.player_kit_photos (club_id);
comment on table public.player_kit_photos is
  'Photo d''un joueur pour un maillot précis, en plus de sa photo habituelle.';

-- Personne n'y accède directement : tout passe par les fonctions ci-dessous.
alter table public.player_kit_photos enable row level security;
revoke all on public.player_kit_photos from public, anon, authenticated;
create policy active_authenticated_profile_only on public.player_kit_photos
  as restrictive for all to authenticated
  using ((select private.is_active_profile()))
  with check ((select private.is_active_profile()));
create policy club_isolation on public.player_kit_photos
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on public.player_kit_photos
  for all to club_scope using (true) with check (true);
grant select, insert, update, delete on public.player_kit_photos to club_scope;

-- ---------------------------------------------------------------------------
-- Lecture : le réglage, et les photos rangées par dossier puis par maillot.
-- Le dossier (« <profil> » ou « season/<fiche> ») se lit dans la photo
-- habituelle : l'appli retrouve ainsi la bonne photo sur tous ses écrans.
-- ---------------------------------------------------------------------------
create function public.get_kit_photos() returns jsonb
language sql stable security definer
set search_path to ''
as $$
  select jsonb_build_object(
    'mode', club.player_photo_mode,
    'photos', case when club.player_photo_mode = 'per_kit' then coalesce((
      select jsonb_object_agg(owner.folder, owner.kits)
      from (
        select coalesce(photo.profile_id::text,
                        'season/' || photo.season_player_id::text) as folder,
               jsonb_object_agg(photo.kit_slot, photo.photo_path) as kits
        from public.player_kit_photos photo
        where photo.club_id = club.id
        group by 1
      ) owner
    ), '{}'::jsonb) else '{}'::jsonb end
  )
  from public.clubs club
  where club.id = (select private.current_club_id())
    and (select private.is_active_profile())
$$;
alter function public.get_kit_photos() owner to club_scope;
revoke all on function public.get_kit_photos() from public, anon;
grant execute on function public.get_kit_photos() to authenticated;

-- ---------------------------------------------------------------------------
-- Réglage du club
-- ---------------------------------------------------------------------------
create function public.admin_set_player_photo_mode(p_mode text) returns text
language plpgsql security definer
set search_path to ''
as $$
begin
  if not (select private.is_admin()) or not (select private.is_active_profile()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  if p_mode is null or p_mode not in ('single', 'per_kit', 'drawn_kit') then
    raise exception 'Réglage invalide.' using errcode = '22023';
  end if;
  update public.clubs set player_photo_mode = p_mode
  where id = (select private.current_club_id());
  if not found then
    raise exception 'Club introuvable.' using errcode = 'PT404';
  end if;
  return p_mode;
end;
$$;
alter function public.admin_set_player_photo_mode(text) owner to club_scope;
revoke all on function public.admin_set_player_photo_mode(text) from public, anon;
grant execute on function public.admin_set_player_photo_mode(text) to authenticated;

-- Le maillot par défaut : le premier proposé. Sans réglage, « Maillot 1 ».
create function private.default_kit_slot(p_kits jsonb) returns text
language sql immutable
set search_path to ''
as $$
  select coalesce((
    select kit ->> 'slot'
    from jsonb_array_elements(p_kits) with ordinality as entry(kit, rang)
    where (kit ->> 'enabled')::boolean
      and not coalesce((kit ->> 'archived')::boolean, false)
    order by rang limit 1
  ), 'france')
$$;
alter function private.default_kit_slot(jsonb) owner to club_scope;
revoke all on function private.default_kit_slot(jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Poser ou retirer (p_path null) la photo d'un maillot : le joueur pour
-- lui-même, l'administrateur pour tout le monde.
-- ---------------------------------------------------------------------------
create function public.set_player_kit_photo(
  p_profile_id uuid,
  p_season_player_id uuid,
  p_slot text,
  p_path text
) returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  v_club uuid := (select private.current_club_id());
  v_folder text;
  v_default text;
begin
  if not (select private.is_active_profile()) then
    raise exception 'Compte inactif.' using errcode = '42501';
  end if;
  if num_nonnulls(p_profile_id, p_season_player_id) <> 1 then
    raise exception 'Joueur invalide.' using errcode = '22023';
  end if;
  if p_profile_id is distinct from (select private.uid())
     and not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;

  if p_profile_id is not null then
    v_folder := p_profile_id::text;
    select profile.photo_url into v_default from public.profiles profile
    where profile.id = p_profile_id and profile.club_id = v_club
      and profile.status <> 'archived'
    for update;
  else
    v_folder := 'season/' || p_season_player_id::text;
    select player.photo_url into v_default from public.season_players player
    where player.id = p_season_player_id and player.club_id = v_club
    for update;
  end if;
  if not found then
    raise exception 'Joueur introuvable.' using errcode = 'PT404';
  end if;

  if p_path is null then
    delete from public.player_kit_photos photo
    where photo.club_id = v_club and photo.kit_slot = p_slot
      and (photo.profile_id = p_profile_id
           or photo.season_player_id = p_season_player_id);
    return;
  end if;

  if not exists (
    select 1 from public.clubs club
    where club.id = v_club and club.player_photo_mode = 'per_kit'
  ) then
    raise exception 'Le club n''utilise pas une photo par maillot.'
      using errcode = '22023';
  end if;
  if nullif(btrim(v_default), '') is null then
    raise exception 'Mets d''abord la photo du premier maillot.'
      using errcode = '22023';
  end if;
  -- Sans réglage, un club n'a que son « Maillot 1 » (france).
  if p_slot is null or not exists (
    select 1 from public.clubs club,
      jsonb_array_elements(coalesce(club.kits, '[{"slot":"france"}]'::jsonb)) kit
    where club.id = v_club and kit ->> 'slot' = p_slot
  ) then
    raise exception 'Maillot introuvable.' using errcode = '22023';
  end if;
  -- La photo du maillot par défaut est la photo habituelle, pas une de plus.
  if p_slot = (select private.default_kit_slot(club.kits)
               from public.clubs club where club.id = v_club) then
    raise exception 'Ce maillot est celui de la photo habituelle.'
      using errcode = '22023';
  end if;
  -- Un fichier du dossier de ce joueur, et rien d'autre.
  if p_path !~ ('^' || v_folder || '/[A-Za-z0-9_-]+\.(png|jpg|jpeg|webp)$') then
    raise exception 'La photo doit être déposée dans le dossier de ce joueur.'
      using errcode = '42501';
  end if;

  if p_profile_id is not null then
    insert into public.player_kit_photos (club_id, profile_id, kit_slot, photo_path)
    values (v_club, p_profile_id, p_slot, p_path)
    on conflict (profile_id, kit_slot) where profile_id is not null
    do update set photo_path = excluded.photo_path, updated_at = now();
  else
    insert into public.player_kit_photos (club_id, season_player_id, kit_slot, photo_path)
    values (v_club, p_season_player_id, p_slot, p_path)
    on conflict (season_player_id, kit_slot) where season_player_id is not null
    do update set photo_path = excluded.photo_path, updated_at = now();
  end if;
end;
$$;
alter function public.set_player_kit_photo(uuid, uuid, text, text) owner to club_scope;
revoke all on function public.set_player_kit_photo(uuid, uuid, text, text)
  from public, anon;
grant execute on function public.set_player_kit_photo(uuid, uuid, text, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- Ménage des fichiers
-- ---------------------------------------------------------------------------

-- Une photo de maillot remplacée ou retirée : son fichier part.
create function private.cleanup_kit_photo() returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  if tg_op = 'UPDATE' and new.photo_path = old.photo_path then
    return null;
  end if;
  begin
    perform set_config('storage.allow_delete_query', 'true', true);
    delete from storage.objects object
    where object.bucket_id = 'profile-photos' and object.name = old.photo_path
      -- Jamais la photo habituelle du joueur.
      and not exists (
        select 1 from public.profiles profile
        where profile.id = old.profile_id
          and private.profile_photo_storage_path(profile.photo_url) = old.photo_path
      )
      and not exists (
        select 1 from public.season_players player
        where player.id = old.season_player_id
          and private.profile_photo_storage_path(player.photo_url) = old.photo_path
      );
  exception when others then
    raise warning 'cleanup_kit_photo a échoué pour % : %', old.photo_path, sqlerrm;
  end;
  return null;
end;
$$;
alter function private.cleanup_kit_photo() owner to club_scope;
revoke all on function private.cleanup_kit_photo() from public, anon, authenticated;
create trigger trg_cleanup_kit_photo
  after delete or update of photo_path on public.player_kit_photos
  for each row execute function private.cleanup_kit_photo();

-- Changer la photo habituelle vidait tout le dossier du joueur : les photos de
-- ses autres maillots sont maintenant gardées. Quand la photo est effacée
-- (compte supprimé ou archivé, joueur anonymisé), tout part, comme avant.
create or replace function public.cleanup_replaced_photo() returns trigger
language plpgsql security definer
set search_path to ''
as $$
declare
  v_prefix text;
  v_keep text;
  v_archived boolean := false;
begin
  -- plpgsql planifie chaque expression a sa premiere execution : toute
  -- reference a `new.status` doit rester dans une branche qui ne s'execute que
  -- pour `profiles`, sinon le plan echoue sur season_players / guest_players
  -- qui n'ont pas cette colonne. De meme, `new` n'est pas affecte sur DELETE.
  if tg_table_name = 'profiles' and tg_op = 'UPDATE' then
    v_archived := new.status = 'archived' and old.status is distinct from 'archived';
  end if;

  if tg_op = 'UPDATE' and not v_archived then
    if new.photo_url is not distinct from old.photo_url then
      return new;
    end if;
  end if;

  v_prefix := case tg_table_name
    when 'profiles' then old.id::text
    when 'season_players' then 'season/' || old.id::text
    when 'guest_players' then 'guest/' || old.id::text
  end;
  if v_prefix is null then
    if tg_op = 'DELETE' then return old; end if;
    return new;
  end if;

  -- Sur suppression, ou sur archivage d'un profil, plus rien n'est a garder :
  -- une photo de visage ne doit pas survivre au retrait du compte (RGPD).
  if tg_op = 'DELETE' or v_archived then
    v_keep := null;
  else
    v_keep := private.profile_photo_storage_path(new.photo_url);
  end if;

  if v_keep is null and tg_table_name <> 'guest_players' then
    delete from public.player_kit_photos photo
    where photo.profile_id = old.id or photo.season_player_id = old.id;
  end if;

  begin
    perform set_config('storage.allow_delete_query', 'true', true);
    delete from storage.objects
    where bucket_id = 'profile-photos'
      and name like v_prefix || '/%'
      and (v_keep is null or (
        name <> v_keep
        and not exists (
          select 1 from public.player_kit_photos photo
          where photo.photo_path = name
            and (photo.profile_id = old.id or photo.season_player_id = old.id)
        )
      ));
  exception when others then
    -- Un echec de nettoyage ne doit jamais faire echouer l'ecriture metier,
    -- mais il ne doit plus disparaitre en silence non plus.
    raise warning 'cleanup_replaced_photo a echoue pour %/% : %',
      tg_table_name, v_prefix, sqlerrm;
  end;

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Le club change de maillot par défaut : chaque photo reste avec son maillot.
-- La photo du nouveau devient la photo habituelle, l'ancienne est rangée. Un
-- joueur sans photo pour le nouveau garde la sienne aux deux endroits, pour
-- qu'elle ne soit pas perdue quand il mettra la nouvelle.
-- ---------------------------------------------------------------------------
create function private.move_default_kit_photos() returns trigger
language plpgsql security definer
set search_path to ''
as $$
declare
  v_old text := private.default_kit_slot(old.kits);
  v_new text := private.default_kit_slot(new.kits);
begin
  if v_old = v_new then return null; end if;

  -- 1. L'ancienne photo habituelle est rangée avec son maillot.
  insert into public.player_kit_photos (club_id, profile_id, kit_slot, photo_path)
  select new.id, profile.id, v_old,
         private.profile_photo_storage_path(profile.photo_url)
  from public.profiles profile
  left join public.player_kit_photos photo
    on photo.profile_id = profile.id and photo.kit_slot = v_new
  where profile.club_id = new.id
    and private.profile_photo_storage_path(profile.photo_url)
        like profile.id::text || '/%'
    and (new.player_photo_mode = 'per_kit' or photo.id is not null)
    and photo.photo_path is distinct from
        private.profile_photo_storage_path(profile.photo_url)
  on conflict do nothing;
  insert into public.player_kit_photos (club_id, season_player_id, kit_slot, photo_path)
  select new.id, player.id, v_old,
         private.profile_photo_storage_path(player.photo_url)
  from public.season_players player
  left join public.player_kit_photos photo
    on photo.season_player_id = player.id and photo.kit_slot = v_new
  where player.club_id = new.id
    and private.profile_photo_storage_path(player.photo_url)
        like 'season/' || player.id::text || '/%'
    and (new.player_photo_mode = 'per_kit' or photo.id is not null)
    and photo.photo_path is distinct from
        private.profile_photo_storage_path(player.photo_url)
  on conflict do nothing;

  -- 2. Celle du nouveau maillot devient la photo habituelle.
  update public.profiles profile set photo_url = photo.photo_path
  from public.player_kit_photos photo
  where photo.club_id = new.id and photo.kit_slot = v_new
    and profile.id = photo.profile_id;
  update public.season_players player set photo_url = photo.photo_path
  from public.player_kit_photos photo
  where photo.club_id = new.id and photo.kit_slot = v_new
    and player.id = photo.season_player_id;
  delete from public.player_kit_photos photo
  where photo.club_id = new.id and photo.kit_slot = v_new;
  return null;
end;
$$;
alter function private.move_default_kit_photos() owner to club_scope;
revoke all on function private.move_default_kit_photos()
  from public, anon, authenticated;
create trigger trg_move_default_kit_photos
  after update of kits on public.clubs
  for each row execute function private.move_default_kit_photos();

-- ---------------------------------------------------------------------------
-- Les téléphones déjà ouverts relisent le réglage et les photos
-- ---------------------------------------------------------------------------
drop trigger trg_club_configuration_identity on public.clubs;
create trigger trg_club_configuration_identity
  after insert or update of name, short_name, primary_color, secondary_color,
    logo_path, kits, invite_code, timezone, status, nouveau_design,
    player_photo_mode
  on public.clubs
  for each row execute function private.signal_club_configuration_change();
create trigger trg_club_configuration_kit_photos
  after insert or update or delete on public.player_kit_photos
  for each row execute function private.signal_club_configuration_change();
