-- Les trois choix sont des indices de dessin. Les anciens avatars gardent
-- les proportions du modèle d'origine. Les niveaux de jonglage sont séparés.
alter table public.profile_avatars
  add column stature smallint not null default 2 check (stature between 0 and 4),
  add column build_index smallint not null default 2 check (build_index between 0 and 4),
  add column shoulders smallint not null default 1 check (shoulders between 0 and 2);

comment on table public.profile_avatars is
  'Apparence du personnage de la Brésilienne. Aucun poids ni taille réels.';

-- Tant que le membre n'a rien choisi, lui proposer la même silhouette et
-- la même coupe dans Profil et à chaque match, sans créer de ligne.
create function private.avatar_dessin(p_profil uuid, p_avatar public.profile_avatars)
returns jsonb language sql immutable
set search_path to ''
as $$
  select jsonb_build_object(
    'peau', coalesce(p_avatar.skin, 2),
    'coupe', coalesce(p_avatar.haircut, (n / 75 % 10)::int + 1),
    'cheveux', coalesce(p_avatar.hair_color, (n / 750 % 4)::int),
    'barbe', coalesce(p_avatar.beard, 0),
    'taille', coalesce(p_avatar.stature, (n % 5)::int),
    'corpulence', coalesce(p_avatar.build_index, (n / 5 % 5)::int),
    'epaules', coalesce(p_avatar.shoulders, (n / 25 % 3)::int)
  )
  from (select abs(hashtext(p_profil::text)::bigint) as n) style
$$;
revoke all on function private.avatar_dessin(uuid, public.profile_avatars) from public, anon, authenticated;
grant execute on function private.avatar_dessin(uuid, public.profile_avatars) to club_scope;

create or replace function public.get_my_avatar() returns jsonb
language sql stable security definer
set search_path to ''
as $$
  select private.avatar_dessin(moi.id, avatar)
  from (select private.uid() as id) moi
  left join public.profile_avatars avatar on avatar.profile_id = moi.id
  where moi.id is not null and (select private.is_active_profile())
$$;

-- L'ancienne signature à quatre paramètres reste disponible. Sa mise à
-- jour du visage seul ne remplace jamais une silhouette personnalisée.
create function public.set_my_avatar(
  p_peau integer,
  p_coupe integer,
  p_cheveux integer,
  p_barbe integer,
  p_taille integer,
  p_corpulence integer,
  p_epaules integer
) returns void
language plpgsql security definer
set search_path to ''
as $$
begin
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  insert into public.profile_avatars
    (club_id, profile_id, skin, haircut, hair_color, beard, stature, build_index, shoulders)
  values (
    private.current_club_id(), private.uid(),
    p_peau, p_coupe, p_cheveux, p_barbe, p_taille, p_corpulence, p_epaules
  )
  on conflict (profile_id) do update
  set skin = excluded.skin,
      haircut = excluded.haircut,
      hair_color = excluded.hair_color,
      beard = excluded.beard,
      stature = excluded.stature,
      build_index = excluded.build_index,
      shoulders = excluded.shoulders,
      updated_at = now();
end;
$$;
alter function public.set_my_avatar(integer, integer, integer, integer, integer, integer, integer) owner to club_scope;
revoke all on function public.set_my_avatar(integer, integer, integer, integer, integer, integer, integer) from public, anon;
grant execute on function public.set_my_avatar(integer, integer, integer, integer, integer, integer, integer) to authenticated;

create or replace function public.get_match_avatars(p_match_id uuid) returns jsonb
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
      'avatar', private.avatar_dessin(player.profile_id, avatar),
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
          and visit.counts_for_badges
        limit 100
      ) capped
    ) visits
    where participant.match_id = p_match_id
      and player.profile_id is not null
  );
end;
$$;
