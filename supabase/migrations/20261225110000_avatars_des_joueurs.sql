-- L'avatar de chaque joueur : celui qui jongle sur l'accueil du nouveau design.
--
-- Quatre choix, gardés en petits numéros ; les couleurs et les dessins sont
-- dans l'appli. Pas de ligne : l'avatar de base, le même pour tous.
-- La table est publique pour que « Télécharger mes données » la contienne
-- d'office, mais personne ne la lit directement : tout passe par les fonctions
-- ci-dessous. L'avatar part avec le compte.
create table public.profile_avatars (
  club_id uuid not null references public.clubs(id) on delete cascade,
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  skin smallint not null check (skin between 0 and 7),
  haircut smallint not null check (haircut between 0 and 11),
  hair_color smallint not null check (hair_color between 0 and 7),
  beard smallint not null check (beard between 0 and 4),
  updated_at timestamptz not null default now()
);

create index profile_avatars_club_idx on public.profile_avatars (club_id);

comment on table public.profile_avatars is
  'Avatar choisi par chaque membre (peau, coupe, couleur, barbe), dessiné sur l''accueil.';

alter table public.profile_avatars enable row level security;
revoke all on public.profile_avatars from public, anon, authenticated;
create policy active_authenticated_profile_only on public.profile_avatars
  as restrictive for all to authenticated
  using ((select private.is_active_profile()))
  with check ((select private.is_active_profile()));
create policy club_isolation on public.profile_avatars
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on public.profile_avatars
  for all to club_scope using (true) with check (true);
grant select, insert, update, delete on public.profile_avatars to club_scope;

-- Mon avatar, ou null tant que je ne l'ai pas personnalisé.
create function public.get_my_avatar() returns jsonb
language sql stable security definer
set search_path to ''
as $$
  select jsonb_build_object(
    'peau', avatar.skin,
    'coupe', avatar.haircut,
    'cheveux', avatar.hair_color,
    'barbe', avatar.beard
  )
  from public.profile_avatars avatar
  where avatar.profile_id = (select private.uid())
    and (select private.is_active_profile())
$$;
alter function public.get_my_avatar() owner to club_scope;
revoke all on function public.get_my_avatar() from public, anon;
grant execute on function public.get_my_avatar() to authenticated;

create function public.set_my_avatar(
  p_peau integer,
  p_coupe integer,
  p_cheveux integer,
  p_barbe integer
) returns void
language plpgsql security definer
set search_path to ''
as $$
begin
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  insert into public.profile_avatars as avatar
    (club_id, profile_id, skin, haircut, hair_color, beard)
  values (
    private.current_club_id(), private.uid(),
    p_peau, p_coupe, p_cheveux, p_barbe
  )
  on conflict (profile_id) do update
  set skin = excluded.skin,
      haircut = excluded.haircut,
      hair_color = excluded.hair_color,
      beard = excluded.beard,
      updated_at = now();
end;
$$;
alter function public.set_my_avatar(integer, integer, integer, integer) owner to club_scope;
revoke all on function public.set_my_avatar(integer, integer, integer, integer) from public, anon;
grant execute on function public.set_my_avatar(integer, integer, integer, integer) to authenticated;

-- Les joueurs d'un match : leur avatar, et leur niveau de jonglage. Il vient du
-- nombre de jours où ils ont ouvert l'appli (10, 20, 50, 100) ; ce nombre reste
-- sur le serveur.
create function public.get_match_avatars(p_match_id uuid) returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
begin
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'participant_id', participant.id,
      'avatar', case when avatar.profile_id is not null then jsonb_build_object(
        'peau', avatar.skin,
        'coupe', avatar.haircut,
        'cheveux', avatar.hair_color,
        'barbe', avatar.beard
      ) end,
      'niveau', case
        when visits.days >= 100 then 4
        when visits.days >= 50 then 3
        when visits.days >= 20 then 2
        when visits.days >= 10 then 1
        else 0
      end
    ) order by participant.id), '[]'::jsonb)
    from public.match_sport_participants participant
    join public.season_players player
      on player.id = participant.season_player_id
    left join public.profile_avatars avatar
      on avatar.profile_id = player.profile_id
    cross join lateral (
      select count(*) as days from (
        select 1
        from private.profile_daily_visits visit
        where visit.profile_id = player.profile_id
        limit 100
      ) capped
    ) visits
    where participant.match_id = p_match_id
      and player.profile_id is not null
  );
end;
$$;
alter function public.get_match_avatars(uuid) owner to club_scope;
revoke all on function public.get_match_avatars(uuid) from public, anon;
grant execute on function public.get_match_avatars(uuid) to authenticated;
