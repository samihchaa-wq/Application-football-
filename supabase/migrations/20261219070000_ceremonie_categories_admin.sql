-- Cérémonie : l'administrateur crée lui-même les catégories (onglet « Ballon
-- d'or » de l'écran Saison) et choisit les nominés de chacune. Aucune
-- catégorie n'existe au départ. Remplace la liste « +40 ans » (plus de
-- catégorie figée).
begin;

create table public.year_ceremony_categories (
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  key text not null,
  label text not null,
  hint text not null default '',
  -- Type de joueurs et de statistiques : attaque (buts, passes), presence,
  -- gardien (gardiens seulement), general.
  kind text not null default 'general'
    check (kind in ('attaque', 'presence', 'gardien', 'general')),
  -- Sans nominés choisis à la main : les 5 meilleurs (vrai) ou aucun (faux).
  auto_nominees boolean not null default true,
  sort_order integer not null default 0,
  primary key (club_id, key)
);
create index year_ceremony_categories_club_id_idx on public.year_ceremony_categories (club_id);

alter table public.year_ceremony_categories enable row level security;
revoke all on public.year_ceremony_categories from public, anon, authenticated;
grant all on public.year_ceremony_categories to service_role;
grant select, insert, update, delete on public.year_ceremony_categories to club_scope;
create policy club_isolation on public.year_ceremony_categories
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on public.year_ceremony_categories
  for all to club_scope using (true) with check (true);
create policy active_authenticated_profile_only on public.year_ceremony_categories
  as restrictive for all to authenticated
  using ((select private.is_active_profile()))
  with check ((select private.is_active_profile()));

-- Les catégories du club.
create or replace function private.year_ceremony_setup()
 returns table(sort_order integer, key text, label text, hint text, kind text, auto_nominees boolean)
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  select c.sort_order, c.key, c.label, c.hint, c.kind, c.auto_nominees
  from public.year_ceremony_categories c
  where c.club_id = private.current_club_id()
  order by c.sort_order, c.key;
$function$;

create or replace function private.year_ceremony_categories()
 returns table(sort_order integer, key text, label text, hint text)
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  select s.sort_order, s.key, s.label, s.hint from private.year_ceremony_setup() s;
$function$;

-- Joueurs éligibles : tous les joueurs actifs de l'année ; les gardiens
-- seulement pour une catégorie « gardien ».
create or replace function private.year_ceremony_candidates(
  p_year integer, p_category text
)
 returns table(profile_id uuid, name text, photo text)
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  select w.profile_id,
         coalesce(nullif(btrim(p.surnom), ''), p.first_name, '')
           || case when coalesce(btrim(p.last_name), '') = '' then ''
                   else ' ' || upper(left(btrim(p.last_name), 1)) || '.' end as name,
         p.photo_url as photo
  from public.year_wrapped w
  join public.profiles p on p.id = w.profile_id
  where w.year = p_year
    and p.status = 'active'
    and coalesce(p.is_test_account, false) = false
    and (
      coalesce((select s.kind from private.year_ceremony_setup() s
                where s.key = p_category), 'general') <> 'gardien'
      or lower(coalesce(w.top_position, '')) like '%gardien%'
    )
  order by 2;
$function$;

create or replace function private.year_ceremony_nominees(
  p_year integer, p_category text
)
 returns table(profile_id uuid, name text, photo text, stats jsonb, rk integer)
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  with cat as (
    select s.kind, s.auto_nominees from private.year_ceremony_setup() s
    where s.key = p_category
  ),
  scored as (
    select cand.profile_id, cand.name, cand.photo,
      case coalesce((select kind from cat), 'general')
        when 'attaque' then (w.goals + w.assists + 2 * w.motm) * 1000 + w.matches_played
        when 'presence' then w.matches_played * 1000
          - least(coalesce(w.avg_response_hours, 999), 999)
        when 'gardien' then w.clean_matches * 1000 + w.matches_played
        else w.matches_played
      end as score,
      case coalesce((select kind from cat), 'general')
        when 'attaque' then jsonb_build_array(
          jsonb_build_object('l', 'Buts', 'v', w.goals::text),
          jsonb_build_object('l', 'Passes', 'v', w.assists::text),
          jsonb_build_object('l', 'Meilleur', 'v', w.motm::text),
          jsonb_build_object('l', 'Victoires', 'v', coalesce(round(w.win_pct)::text || ' %', '–')))
        when 'presence' then jsonb_build_array(
          jsonb_build_object('l', 'Matchs', 'v', w.matches_played::text),
          jsonb_build_object('l', 'Réponse moy.', 'v',
            coalesce(round(w.avg_response_hours, 1)::text || ' h', '–')),
          jsonb_build_object('l', 'Badges', 'v', w.badge_count::text))
        when 'gardien' then jsonb_build_array(
          jsonb_build_object('l', 'Matchs', 'v', w.matches_played::text),
          jsonb_build_object('l', 'Clean sheets', 'v', w.clean_matches::text),
          jsonb_build_object('l', 'Victoires', 'v', coalesce(round(w.win_pct)::text || ' %', '–')))
        else jsonb_build_array(
          jsonb_build_object('l', 'Matchs', 'v', w.matches_played::text),
          jsonb_build_object('l', 'Buts', 'v', w.goals::text),
          jsonb_build_object('l', 'Passes', 'v', w.assists::text),
          jsonb_build_object('l', 'Victoires', 'v', coalesce(round(w.win_pct)::text || ' %', '–')))
      end as stats
    from private.year_ceremony_candidates(p_year, p_category) cand
    join public.year_wrapped w
      on w.profile_id = cand.profile_id and w.year = p_year
  ),
  ranked as (
    select s.*, (row_number() over (order by s.score desc, s.name))::integer as rn
    from scored s
  ),
  custom as (
    select n.profile_id from public.year_ceremony_nominees n
    where n.year = p_year and n.category = p_category
  )
  select r.profile_id, r.name, r.photo, r.stats, r.rn
  from ranked r
  where case
    when exists (select 1 from custom) then r.profile_id in (select profile_id from custom)
    when coalesce((select auto_nominees from cat), false) then r.rn <= 5
    else false
  end
  order by r.rn;
$function$;

-- Année visée par la cérémonie : celle du récap s'il est ouvert, sinon l'année
-- en cours. La cérémonie ne dépend pas de l'ouverture du récap.
create or replace function private.year_ceremony_target_year()
 returns integer
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  select coalesce(
    (select open_year.year from private.year_wrapped_open_year() open_year),
    extract(year from now() at time zone 'Europe/Paris')::integer
  );
$function$;

-- Ouverte par son propre interrupteur, et seulement si le club a créé au moins
-- une catégorie.
create or replace function private.year_ceremony_year()
 returns integer
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  select private.year_ceremony_target_year()
  where coalesce(private.club_rule('year_ceremony_enabled'), 0) = 1
    and private.year_ceremony_target_year() >= 2026
    and exists (
      select 1 from public.year_ceremony_categories c
      where c.club_id = private.current_club_id()
    );
$function$;

create or replace function public.admin_get_year_ceremony_setup()
 returns jsonb
 language plpgsql
 stable
 security definer
 set search_path to ''
as $function$
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'key', s.key, 'label', s.label, 'hint', s.hint,
      'kind', s.kind, 'auto', s.auto_nominees
    ) order by s.sort_order, s.key)
    from private.year_ceremony_setup() s
  ), '[]'::jsonb);
end;
$function$;

-- p_key nul : nouvelle catégorie, ajoutée à la fin (la dernière est dévoilée
-- en finale).
create or replace function public.admin_save_year_ceremony_category(
  p_key text, p_label text, p_hint text, p_kind text, p_auto boolean
)
 returns text
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_key text := nullif(btrim(coalesce(p_key, '')), '');
  v_label text := btrim(coalesce(p_label, ''));
  v_max integer;
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  if v_label = '' or length(v_label) > 60 then
    raise exception 'Donne un nom à la catégorie (60 caractères maximum).'
      using errcode = '22023';
  end if;
  if p_kind not in ('attaque', 'presence', 'gardien', 'general') then
    raise exception 'Type de catégorie inconnu.' using errcode = '22023';
  end if;
  if v_key is null then
    v_key := 'c_' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 8);
    select coalesce(max(c.sort_order), 0) + 1 into v_max
    from public.year_ceremony_categories c;
    insert into public.year_ceremony_categories
      (key, label, hint, kind, auto_nominees, sort_order)
    values (v_key, v_label, left(btrim(coalesce(p_hint, '')), 120), p_kind,
            coalesce(p_auto, true), v_max);
  else
    update public.year_ceremony_categories c
    set label = v_label, hint = left(btrim(coalesce(p_hint, '')), 120),
        kind = p_kind, auto_nominees = coalesce(p_auto, true)
    where c.key = v_key;
    if not found then
      raise exception 'Catégorie introuvable.' using errcode = 'P0002';
    end if;
  end if;
  return v_key;
end;
$function$;

create or replace function public.admin_delete_year_ceremony_category(p_key text)
 returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  delete from public.year_ceremony_votes v where v.category = p_key;
  delete from public.year_ceremony_nominees n where n.category = p_key;
  delete from public.year_ceremony_categories c where c.key = p_key;
end;
$function$;

create or replace function public.get_year_ceremony_state()
 returns jsonb
 language plpgsql
 stable
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
  v_uid uuid := private.uid();
  v_phase record;
  v_electorate integer;
  v_voters integer;
  v_can_vote boolean;
  v_categories jsonb;
begin
  if not public.is_active_profile() then
    return jsonb_build_object('enabled', false);
  end if;
  v_year := private.year_ceremony_year();
  if v_year is null then
    return jsonb_build_object('enabled', false);
  end if;
  select * into v_phase from private.year_ceremony_phase(v_year);
  if v_phase.phase = 'none' then
    return jsonb_build_object('enabled', false);
  end if;

  select count(*)::integer into v_electorate
  from private.year_ceremony_candidates(v_year, 'revelation');
  select count(distinct vote.voter_profile_id)::integer into v_voters
  from public.year_ceremony_votes vote
  where vote.year = v_year;
  v_can_vote := exists (
    select 1 from public.year_wrapped w
    where w.year = v_year and w.profile_id = v_uid
  );

  select coalesce(jsonb_agg(category.item order by category.sort_order), '[]'::jsonb)
  into v_categories
  from (
    select c.sort_order,
      jsonb_build_object(
        'key', c.key,
        'label', c.label,
        'hint', c.hint,
        'kind', c.kind,
        'my_vote', (
          select vote.candidate_profile_id
          from public.year_ceremony_votes vote
          where vote.year = v_year and vote.category = c.key
            and vote.voter_profile_id = v_uid
        ),
        'candidates', coalesce((
          select jsonb_agg(jsonb_build_object(
            'id', cand.profile_id, 'name', cand.name, 'photo', cand.photo,
            'stats', cand.stats
          ) order by cand.rk, cand.name)
          from private.year_ceremony_nominees(v_year, c.key) cand
          where cand.profile_id <> v_uid
        ), '[]'::jsonb)
      ) as item
    from private.year_ceremony_setup() c
  ) category
  where jsonb_array_length(category.item -> 'candidates') > 0;

  return jsonb_build_object(
    'enabled', true,
    'year', v_year,
    'phase', v_phase.phase,
    'closes_at', v_phase.closes_at,
    'can_vote', v_can_vote,
    'voters', v_voters,
    'electorate', v_electorate,
    'categories', v_categories
  );
end;
$function$;

create or replace function public.get_year_ceremony_results()
 returns jsonb
 language plpgsql
 stable
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
  v_phase record;
  v_voters integer;
  v_results jsonb;
begin
  if not public.is_active_profile() then
    return jsonb_build_object('available', false);
  end if;
  v_year := private.year_ceremony_year();
  if v_year is null then
    return jsonb_build_object('available', false);
  end if;
  select * into v_phase from private.year_ceremony_phase(v_year);
  if v_phase.phase is distinct from 'closed' then
    return jsonb_build_object('available', false);
  end if;

  select count(distinct vote.voter_profile_id)::integer into v_voters
  from public.year_ceremony_votes vote where vote.year = v_year;

  select coalesce(jsonb_agg(category.item order by category.sort_order), '[]'::jsonb)
  into v_results
  from (
    select c.sort_order,
      jsonb_build_object(
        'key', c.key,
        'label', c.label,
        'kind', c.kind,
        'podium', (
          select coalesce(jsonb_agg(jsonb_build_object(
            'id', ranked.candidate_profile_id,
            'name', cand.name,
            'photo', cand.photo,
            'votes', ranked.votes,
            'rank', ranked.rank
          ) order by ranked.rank, cand.name), '[]'::jsonb)
          from (
            select tally.candidate_profile_id, tally.votes,
                   rank() over (order by tally.votes desc)::integer as rank
            from (
              select vote.candidate_profile_id, count(*)::integer as votes
              from public.year_ceremony_votes vote
              where vote.year = v_year and vote.category = c.key
              group by vote.candidate_profile_id
            ) tally
          ) ranked
          join private.year_ceremony_candidates(v_year, c.key) cand
            on cand.profile_id = ranked.candidate_profile_id
          where ranked.rank <= 3
        )
      ) as item
    from private.year_ceremony_setup() c
  ) category
  where jsonb_array_length(category.item -> 'podium') > 0;

  return jsonb_build_object(
    'available', true,
    'year', v_year,
    'voters', v_voters,
    'results', v_results
  );
end;
$function$;

-- Ordre d'apparition : p_delta = -1 monte la catégorie, +1 la descend. La
-- dernière est celle qui est dévoilée en finale.
create or replace function public.admin_move_year_ceremony_category(
  p_key text, p_delta integer
)
 returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_pos integer;
  v_other text;
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  -- Numérotation propre 1..n avant d'échanger deux voisines.
  update public.year_ceremony_categories c
  set sort_order = ranked.rn
  from (
    select x.key, (row_number() over (order by x.sort_order, x.key))::integer as rn
    from public.year_ceremony_categories x
  ) ranked
  where ranked.key = c.key;
  select c.sort_order into v_pos from public.year_ceremony_categories c where c.key = p_key;
  if v_pos is null then
    raise exception 'Catégorie introuvable.' using errcode = 'P0002';
  end if;
  select c.key into v_other from public.year_ceremony_categories c
  where c.sort_order = v_pos + sign(p_delta)::integer;
  if v_other is null then
    return;
  end if;
  update public.year_ceremony_categories c
  set sort_order = case when c.key = p_key then v_pos + sign(p_delta)::integer else v_pos end
  where c.key in (p_key, v_other);
end;
$function$;

revoke all on function public.admin_move_year_ceremony_category(text, integer) from public, anon;
alter function public.admin_move_year_ceremony_category(text, integer) owner to club_scope;
grant execute on function public.admin_move_year_ceremony_category(text, integer) to authenticated, service_role;

-- Plus de liste « +40 ans » : c'est une catégorie comme les autres.
drop function public.admin_get_year_ceremony_over40();
drop function public.admin_set_year_ceremony_over40(uuid[]);
drop table public.year_ceremony_over40;

revoke all on function private.year_ceremony_setup() from public;
revoke all on function public.admin_get_year_ceremony_setup() from public, anon;
revoke all on function public.admin_save_year_ceremony_category(text, text, text, text, boolean) from public, anon;
revoke all on function public.admin_delete_year_ceremony_category(text) from public, anon;
alter function private.year_ceremony_year() owner to club_scope;
grant execute on function private.year_ceremony_year() to club_scope;
revoke all on function private.year_ceremony_target_year() from public;
alter function private.year_ceremony_target_year() owner to club_scope;
grant execute on function private.year_ceremony_target_year() to club_scope;
alter function private.year_ceremony_setup() owner to club_scope;
alter function public.get_year_ceremony_state() owner to club_scope;
alter function public.get_year_ceremony_results() owner to club_scope;
grant execute on function public.get_year_ceremony_state() to authenticated, service_role;
grant execute on function public.get_year_ceremony_results() to authenticated, service_role;
alter function private.year_ceremony_categories() owner to club_scope;
alter function private.year_ceremony_candidates(integer, text) owner to club_scope;
alter function private.year_ceremony_nominees(integer, text) owner to club_scope;
alter function public.admin_get_year_ceremony_setup() owner to club_scope;
alter function public.admin_save_year_ceremony_category(text, text, text, text, boolean) owner to club_scope;
alter function public.admin_delete_year_ceremony_category(text) owner to club_scope;
grant execute on function private.year_ceremony_setup() to club_scope;
grant execute on function private.year_ceremony_categories() to club_scope;
grant execute on function private.year_ceremony_candidates(integer, text) to club_scope;
grant execute on function private.year_ceremony_nominees(integer, text) to club_scope;
grant execute on function public.admin_get_year_ceremony_setup() to authenticated, service_role;
grant execute on function public.admin_save_year_ceremony_category(text, text, text, text, boolean) to authenticated, service_role;
grant execute on function public.admin_delete_year_ceremony_category(text) to authenticated, service_role;

commit;
