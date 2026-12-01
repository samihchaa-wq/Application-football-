-- Stades connus du club : une liste d'adresses réutilisables à la création
-- d'un match (nom + adresse, adresse obligatoire).
--
-- Cette liste est une bibliothèque : un match ou un adversaire garde son
-- adresse en texte, comme aujourd'hui. Supprimer ou modifier un stade ne
-- change donc jamais un match existant ni le terrain par défaut d'un adversaire.
--
-- Lecture : tout membre actif du club. Écriture : administrateurs du club.
-- Aucune donnée existante n'est modifiée ; les adresses déjà connues
-- (terrain du club, terrains des adversaires) sont copiées dans la liste.

create table public.club_venues (
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  name text not null
    constraint club_venues_name_check
      check (name = btrim(name)
             and char_length(name) between 1 and 120
             and name !~ '[[:cntrl:]]'),
  address text not null
    constraint club_venues_address_check
      check (address = btrim(address)
             and char_length(address) between 1 and 300),
  created_at timestamptz not null default now()
);

-- Une même adresse (sans tenir compte des majuscules) n'apparaît qu'une fois.
create unique index club_venues_club_address_uidx
  on public.club_venues (club_id, lower(address));
create index club_venues_club_id_idx on public.club_venues (club_id);

comment on table public.club_venues is
  'Stades connus du club (nom + adresse), proposés à la création d''un match. Bibliothèque : les matchs gardent leur propre adresse.';

alter table public.club_venues enable row level security;
revoke all on public.club_venues from public, anon, authenticated;
grant select, insert, update, delete on public.club_venues
  to authenticated, service_role;

create policy club_venues_member_read
on public.club_venues for select to authenticated
using (club_id = (select private.current_club_id()));

create policy club_venues_admin_write
on public.club_venues for all to authenticated
using (
  club_id = (select private.current_club_id())
  and (select private.is_admin())
)
with check (
  club_id = (select private.current_club_id())
  and (select private.is_admin())
);

create policy club_isolation
on public.club_venues as restrictive for all to authenticated
using (club_id = (select private.current_club_id()))
with check (club_id = (select private.current_club_id()));

create policy active_authenticated_profile_only
on public.club_venues as restrictive for all to authenticated
using ((select private.is_active_profile()))
with check ((select private.is_active_profile()));

-- Les fonctions serveur du club passent par le rôle club_scope, dans la limite
-- des règles de cloisonnement ci-dessus.
grant select, insert, update, delete on public.club_venues to club_scope;
create policy club_scope_access on public.club_venues
  for all to club_scope using (true) with check (true);

-- Ajoute un stade à la liste d'un club s'il n'y est pas déjà (même adresse).
create function private.ensure_club_venue(
  p_club_id uuid, p_name text, p_address text
) returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  v_address text := btrim(coalesce(p_address, ''));
  v_name text := btrim(left(btrim(regexp_replace(coalesce(p_name, ''), '[[:cntrl:]]', ' ', 'g')), 120));
begin
  if v_address = '' or char_length(v_address) > 300 then
    return;
  end if;
  if v_name = '' then
    v_name := btrim(left(btrim(regexp_replace(v_address, '[[:cntrl:]]', ' ', 'g')), 120));
  end if;
  if v_name = '' then
    return;
  end if;
  insert into public.club_venues (club_id, name, address)
  values (p_club_id, v_name, v_address)
  on conflict (club_id, lower(address)) do nothing;
end;
$$;
revoke all on function private.ensure_club_venue(uuid, text, text)
  from public, anon, authenticated;

-- Tout nouveau terrain par défaut (adversaire ou club) rejoint la liste.
create function private.venue_from_opponent() returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  perform private.ensure_club_venue(
    new.club_id,
    coalesce(nullif(btrim(new.stadium_name), ''), 'Stade de ' || new.name),
    new.address
  );
  return new;
end;
$$;
revoke all on function private.venue_from_opponent()
  from public, anon, authenticated;

create trigger trg_opponent_address_to_venue
after insert or update of address, stadium_name on public.opponents
for each row execute function private.venue_from_opponent();

create function private.venue_from_club_home() returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  perform private.ensure_club_venue(new.club_id, 'Terrain du club', new.home_address);
  return new;
end;
$$;
revoke all on function private.venue_from_club_home()
  from public, anon, authenticated;

create trigger trg_club_home_address_to_venue
after insert or update of home_address on public.club_settings
for each row execute function private.venue_from_club_home();

-- Comme toutes les fonctions du club : propriétaire club_scope, donc soumises
-- aux règles de cloisonnement (aucune ne contourne les règles d'accès).
alter function private.ensure_club_venue(uuid, text, text) owner to club_scope;
alter function private.venue_from_opponent() owner to club_scope;
alter function private.venue_from_club_home() owner to club_scope;

-- Reprise de l'existant : terrain du club, puis terrains des adversaires.
-- Les adresses en double (casse différente) ne créent qu'un seul stade.
insert into public.club_venues (club_id, name, address)
select club_id, 'Terrain du club', btrim(home_address)
from public.club_settings
where nullif(btrim(home_address), '') is not null
  and char_length(btrim(home_address)) <= 300
on conflict (club_id, lower(address)) do nothing;

insert into public.club_venues (club_id, name, address)
select o.club_id, n.name, btrim(o.address)
from public.opponents o
cross join lateral (
  -- Nom nettoyé des caractères de contrôle ; repli sur « Stade de … » s'il
  -- ne reste rien (contrainte : 1 à 120 caractères, sans espace en bordure).
  select coalesce(
    nullif(btrim(left(btrim(regexp_replace(
      coalesce(nullif(btrim(o.stadium_name), ''), 'Stade de ' || o.name),
      '[[:cntrl:]]', ' ', 'g')), 120)), ''),
    nullif(btrim(left(btrim(regexp_replace(
      'Stade de ' || o.name, '[[:cntrl:]]', ' ', 'g')), 120)), ''),
    'Stade'
  ) as name
) n
where nullif(btrim(o.address), '') is not null
  and char_length(btrim(o.address)) <= 300
order by o.created_at, o.id
on conflict (club_id, lower(address)) do nothing;
