-- Ballon d'or d'une année à l'autre.
-- - Les catégories (et leur badge) restent ; les nominés sont par année, donc
--   vides l'année suivante. La cérémonie ne s'ouvre que si au moins une
--   catégorie a des nominés pour l'année visée.
-- - Un gagnant qui regagne une catégorie garde le même badge, avec une étoile
--   de plus par victoire (comme les badges de fin de saison).
-- - Une catégorie est reconnue par son nom, sans majuscules ni accents : la
--   supprimer puis la recréer à l'identique reprend le même badge.

create or replace function private.ballondor_norm(p_text text)
 returns text
 language sql
 immutable
 set search_path to ''
as $function$
  select btrim(regexp_replace(
    lower(translate(coalesce(p_text, ''),
      'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæÀÂÄÁÃÅÇÉÈÊËÍÌÎÏÑÓÒÔÖÕÚÙÛÜÝŸŒÆ',
      'aaaaaaceeeeiiiinooooouuuuyyoaAAAAAACEEEEIIIINOOOOOUUUUYYOA')),
    '[^a-z0-9]+', ' ', 'g'));
$function$;
alter function private.ballondor_norm(text) owner to club_scope;
grant execute on function private.ballondor_norm(text) to club_scope;

create table public.year_ceremony_badge_awards (
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  year integer not null,
  badge_code text not null,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  primary key (club_id, year, badge_code, profile_id)
);
create index year_ceremony_badge_awards_club_id_idx on public.year_ceremony_badge_awards (club_id);
create index year_ceremony_badge_awards_profile_idx on public.year_ceremony_badge_awards (profile_id);

alter table public.year_ceremony_badge_awards enable row level security;
revoke all on public.year_ceremony_badge_awards from public, anon, authenticated;
grant all on public.year_ceremony_badge_awards to service_role;
grant select, insert, update, delete on public.year_ceremony_badge_awards to club_scope;
create policy club_isolation on public.year_ceremony_badge_awards
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on public.year_ceremony_badge_awards
  for all to club_scope using (true) with check (true);
create policy active_authenticated_profile_only on public.year_ceremony_badge_awards
  as restrictive for all to authenticated
  using ((select private.is_active_profile()))
  with check ((select private.is_active_profile()));

-- Les badges Ballon d'or déjà créés prennent leurs étoiles.
update public.badges set has_star = true where code like 'ballondor\_%';

-- Ouverture : seulement quand une catégorie a des nominés pour l'année visée.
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
    )
    and exists (
      select 1 from public.year_ceremony_nominees n
      join public.year_ceremony_categories c on c.key = n.category
      where n.year = private.year_ceremony_target_year()
    );
$function$;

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
    -- Une catégorie recréée avec le même nom (sans majuscules ni accents)
    -- reprend le badge d'avant : l'historique des victoires et les étoiles
    -- continuent.
    update public.year_ceremony_categories c
    set badge_code = (
      select b.code from public.badges b
      where b.code like 'ballondor\_%'
        and private.ballondor_norm(b.name) = private.ballondor_norm(v_label)
        and not exists (
          select 1 from public.year_ceremony_categories o
          where o.badge_code = b.code and o.key <> v_key
        )
      order by b.code limit 1
    )
    where c.key = v_key;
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

create or replace function public.claim_year_ceremony_badge(p_category text)
 returns boolean
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_uid uuid := private.uid();
  v_year integer;
  v_phase text;
  v_code text;
  v_badge_id uuid;
  v_badge_name text;
  v_inserted integer;
begin
  if v_uid is null or not public.is_active_profile() then
    return false;
  end if;
  v_year := private.year_ceremony_year();
  if v_year is null then
    return false;
  end if;
  select phase.phase into v_phase from private.year_ceremony_phase(v_year) phase;
  if v_phase is distinct from 'closed' then
    return false;
  end if;
  select c.badge_code into v_code
  from public.year_ceremony_categories c where c.key = p_category;
  if v_code is null then
    return false;
  end if;
  -- Gagnant = le plus de votes ; les ex æquo gagnent tous.
  if not exists (
    select 1
    from (
      select vote.candidate_profile_id,
             rank() over (order by count(*) desc) as rnk
      from public.year_ceremony_votes vote
      where vote.year = v_year and vote.category = p_category
      group by vote.candidate_profile_id
    ) tally
    where tally.rnk = 1 and tally.candidate_profile_id = v_uid
  ) then
    return false;
  end if;
  select b.id, b.name into v_badge_id, v_badge_name
  from public.badges b where b.code = v_code;
  if v_badge_id is null then
    return false;
  end if;
  insert into public.profile_badges (profile_id, badge_id, source, awarded_by)
  values (v_uid, v_badge_id, 'manual', null)
  on conflict (profile_id, badge_id) do nothing;
  get diagnostics v_inserted = row_count;
  -- Une étoile par victoire : une ligne par année et par badge.
  insert into public.year_ceremony_badge_awards (year, badge_code, profile_id)
  values (v_year, v_code, v_uid)
  on conflict do nothing;
  if v_inserted > 0 then
    insert into private.profile_badge_audit_log (
      event_type, profile_id, badge_id, badge_code, badge_name,
      actor_profile_id, source, metadata
    ) values (
      'award', v_uid, v_badge_id, v_code, v_badge_name,
      null, 'manual', jsonb_build_object('reason', 'ceremony', 'year', v_year)
    );
  end if;
  return true;
end;
$function$;

create or replace function public.admin_set_year_ceremony_category_badge(
  p_key text, p_code text
)
 returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  if p_code is not null and not exists (
    select 1 from public.badges b where b.code = p_code
  ) then
    raise exception 'Badge introuvable.' using errcode = 'P0002';
  end if;
  update public.year_ceremony_categories c
  set badge_code = p_code
  where c.key = p_key;
  -- Étoiles comme les badges de fin de saison.
  if p_code is not null then
    update public.badges set has_star = true where code = p_code;
  end if;
  if not found then
    raise exception 'Catégorie introuvable.' using errcode = 'P0002';
  end if;
end;
$function$;

CREATE OR REPLACE FUNCTION "private"."profile_badge_stars"("p_profile_id" "uuid") RETURNS TABLE("badge_code" "text", "stars" integer)
    LANGUAGE "sql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
  with metrics as (
    select to_jsonb(t) as v from private.profile_badge_metrics(p_profile_id) t
  ), pm as (
    select m.season_id,
           (m.score_as_grinta > m.score_adverse) as win,
           coalesce(st.goals, 0) as g,
           coalesce(st.assists, 0) as a,
           coalesce(st.clean_sheet, false) as cs
    from public.season_players sp
    join public.matches m
      on m.season_id = sp.season_id and m.status in ('termine', 'archive')
    left join public.match_player_stats st
      on st.season_player_id = sp.id and st.match_id = m.id
    left join public.match_attendance att
      on att.season_player_id = sp.id and att.match_id = m.id
    left join public.match_man_of_match mv
      on mv.season_player_id = sp.id and mv.match_id = m.id
    where sp.profile_id = p_profile_id
      and (st.match_id is not null or att.match_id is not null or mv.match_id is not null)
  ), ps as (
    select season_id,
           count(*) as mp,
           count(*) filter (where win) as w,
           sum(g) as gg,
           sum(a) as aa,
           count(*) filter (where cs) as csn
    from pm group by season_id
  ), seasonal as (
    select b.code as badge_code, count(*)::int as stars
    from public.badges b
    join ps on (
         (b.metric = 'goals_season' and ps.gg >= b.threshold)
      or (b.metric = 'assists_season' and ps.aa >= b.threshold)
      or (b.metric = 'wins_season' and ps.w >= b.threshold)
      or (b.metric = 'matches_played_season' and ps.mp >= b.threshold)
      or (b.metric = 'clean_sheets_season' and ps.csn >= b.threshold)
    )
    where b.has_star and b.category = 'joueur_saison'
    group by b.code
  ), palmares as (
    select b.code as badge_code, count(sa.*)::int as stars
    from public.badges b
    join public.season_awards sa
      on sa.profile_id = p_profile_id
     and sa.award_type = case
           when b.metric = 'seasons_complete' then 'season_complete'
           else substring(b.metric from 7)
         end
    where b.has_star and b.category = 'palmares'
    group by b.code
  ), ballondor as (
    select aw.badge_code, count(*)::int as stars
    from public.year_ceremony_badge_awards aw
    where aw.profile_id = p_profile_id
    group by aw.badge_code
  ), career as (
    select b.code as badge_code,
           (coalesce((m.v ->> b.metric)::int, 0) / b.threshold)::int as stars
    from public.badges b
    cross join metrics m
    where b.has_star
      and b.category in ('joueur_all_time', 'pronos_all_time')
      and b.metric is not null
      and b.threshold is not null and b.threshold > 0
      and coalesce((m.v ->> b.metric)::int, 0) >= b.threshold
  )
  select badge_code, stars from seasonal
  union all
  select badge_code, stars from palmares
  union all
  select badge_code, stars from ballondor
  union all
  select badge_code, stars from career;
$$;

alter function public.admin_save_year_ceremony_category(text, text, text, text, boolean) owner to club_scope;
alter function public.claim_year_ceremony_badge(text) owner to club_scope;
alter function public.admin_set_year_ceremony_category_badge(text, text) owner to club_scope;
