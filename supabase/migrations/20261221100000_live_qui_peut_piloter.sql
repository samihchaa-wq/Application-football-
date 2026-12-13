-- « Live : qui le pilote » : quatre choix au lieu de deux.
--   0 coach seulement
--   1 coach et administrateurs (réglage actuel, inchangé pour tous les clubs)
--   2 administrateurs seulement
--   3 coach et personnes choisies par l'administrateur
-- Un seul pilote à la fois : le verrou existant (claim / heartbeat / release /
-- take over) ne change pas. Le Live affiche en plus « Pilote : Prénom ».

-- 1. Personnes choisies (mode 3) ---------------------------------------------
create table if not exists private.live_pilot_members (
  club_id uuid not null references public.clubs(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (club_id, profile_id)
);
create index if not exists live_pilot_members_profile_id_idx
  on private.live_pilot_members (profile_id);
alter table private.live_pilot_members enable row level security;
revoke all on private.live_pilot_members from public, anon, authenticated;
grant select, insert, update, delete on private.live_pilot_members to club_scope;
grant all on private.live_pilot_members to service_role;
create policy club_isolation on private.live_pilot_members
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on private.live_pilot_members
  for all to club_scope using (true) with check (true);

-- 2. Qui peut piloter ce match -------------------------------------------------
create or replace function private.is_match_live_pilot_coach(p_match_id uuid)
returns boolean
language sql stable security definer
set search_path to ''
as $$
  select private.is_active_profile()
    and exists (select 1 from public.matches m where m.id = p_match_id)
    and (
      (
        private.club_rule('live_pilot_mode') in (0, 1, 3)
        and exists (
          select 1
          from public.season_players sp
          join public.matches m on m.season_id = sp.season_id
          where m.id = p_match_id
            and sp.profile_id = (select private.uid())
            and sp.is_coach = true
            and sp.is_active = true
        )
      )
      or (
        private.club_rule('live_pilot_mode') in (1, 2)
        and private.is_admin()
      )
      or (
        private.club_rule('live_pilot_mode') = 3
        and exists (
          select 1 from private.live_pilot_members lm
          where lm.club_id = (select private.current_club_id())
            and lm.profile_id = (select private.uid())
        )
      )
    );
$$;

comment on function private.is_match_live_pilot_coach(uuid) is
  'Vrai si le profil courant peut piloter le Live selon la règle live_pilot_mode : 0 coach, 1 coach et administrateurs, 2 administrateurs, 3 coach et personnes choisies.';

create or replace function public.can_pilot_match_live(p_match_id uuid)
returns boolean
language sql stable security definer
set search_path to ''
as $$
  select private.is_match_live_pilot_coach(p_match_id);
$$;
revoke all on function public.can_pilot_match_live(uuid) from public, anon;
grant execute on function public.can_pilot_match_live(uuid) to authenticated;

-- 3. Liste des personnes choisies : lecture et remplacement (administrateur) ---
create or replace function public.admin_get_live_pilot_members()
returns uuid[]
language plpgsql stable security definer
set search_path to ''
as $$
begin
  if not private.is_admin() then
    raise exception 'Réservé aux administrateurs du club.' using errcode = '42501';
  end if;
  return coalesce((
    select array_agg(lm.profile_id)
    from private.live_pilot_members lm
    where lm.club_id = (select private.current_club_id())
  ), '{}'::uuid[]);
end;
$$;

create or replace function public.admin_set_live_pilot_members(p_profile_ids uuid[])
returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  v_club uuid := (select private.current_club_id());
begin
  if not private.is_admin() then
    raise exception 'Réservé aux administrateurs du club.' using errcode = '42501';
  end if;
  if v_club is null then
    raise exception 'Club introuvable.' using errcode = '42501';
  end if;

  delete from private.live_pilot_members where club_id = v_club;
  insert into private.live_pilot_members (club_id, profile_id)
  select distinct v_club, p.id
  from public.profiles p
  where p.id = any (coalesce(p_profile_ids, '{}'::uuid[]))
    and p.club_id = v_club
    and p.status = 'active';
end;
$$;

revoke all on function public.admin_get_live_pilot_members() from public, anon;
revoke all on function public.admin_set_live_pilot_members(uuid[]) from public, anon;
grant execute on function public.admin_get_live_pilot_members() to authenticated;
grant execute on function public.admin_set_live_pilot_members(uuid[]) to authenticated;

alter function public.can_pilot_match_live(uuid) owner to club_scope;
alter function public.admin_get_live_pilot_members() owner to club_scope;
alter function public.admin_set_live_pilot_members(uuid[]) owner to club_scope;

-- 4. Catalogue des réglages : le réglage accepte 0 à 3 ---------------------------
-- On part de la définition en place (elle contient 70 autres réglages) et on
-- ne change que cette ligne.
do $$
declare
  v_def text := pg_get_functiondef('private.club_rule_catalogue()'::regprocedure);
  v_new text;
begin
  v_new := replace(
    v_def,
    'Le coach de la saison et les administrateurs (par défaut), ou le coach seulement.',
    'Qui peut démarrer et piloter le direct : le coach seulement, le coach et les administrateurs (par défaut), les administrateurs seulement, ou le coach et des personnes que tu choisis. Un seul pilote à la fois.'
  );
  v_new := replace(
    v_new,
    '''mode'', ''Mode live'', 1, 0, 1, 121',
    '''mode'', ''Mode live'', 1, 0, 3, 121'
  );
  if v_new = v_def or position('''mode'', ''Mode live'', 1, 0, 3, 121' in v_new) = 0
     or position('Un seul pilote à la fois' in v_new) = 0 then
    raise exception 'club_rule_catalogue : ligne live_pilot_mode introuvable';
  end if;
  execute v_new;
end;
$$;

-- 5. Le Live dit qui pilote (« Pilote : Prénom ») ---------------------------------
do $$
declare
  v_def text := pg_get_functiondef('public.get_match_live_state(uuid)'::regprocedure);
  v_old text := '''pilot_is_me'', v_pilot_is_me';
  v_new text;
begin
  if position(v_old in v_def) = 0 then
    raise exception 'get_match_live_state : fin du résultat introuvable';
  end if;
  v_new := replace(
    v_def,
    v_old,
    v_old || E',\n    ''pilot_first_name'', case when v_pilot_active then (\n      select p.first_name from public.profiles p where p.id = v_pilot_profile_id\n    ) end'
  );
  execute v_new;
end;
$$;
