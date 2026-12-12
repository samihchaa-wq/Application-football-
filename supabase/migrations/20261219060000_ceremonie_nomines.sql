-- Nominés de la cérémonie : tout le monde n'est pas nominé. Par défaut, les 5
-- meilleurs de chaque catégorie selon leurs statistiques de l'année ; un
-- administrateur peut choisir la liste à la main. Chaque nominé porte ses
-- statistiques principales, adaptées à la catégorie.
begin;

create table public.year_ceremony_nominees (
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  year integer not null,
  category text not null,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  primary key (club_id, year, category, profile_id)
);
create index year_ceremony_nominees_club_id_idx on public.year_ceremony_nominees (club_id);
create index year_ceremony_nominees_profile_idx on public.year_ceremony_nominees (profile_id);

alter table public.year_ceremony_nominees enable row level security;
revoke all on public.year_ceremony_nominees from public, anon, authenticated;
grant all on public.year_ceremony_nominees to service_role;
grant select, insert, update, delete on public.year_ceremony_nominees to club_scope;
create policy club_isolation on public.year_ceremony_nominees
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on public.year_ceremony_nominees
  for all to club_scope using (true) with check (true);
create policy active_authenticated_profile_only on public.year_ceremony_nominees
  as restrictive for all to authenticated
  using ((select private.is_active_profile()))
  with check ((select private.is_active_profile()));

create or replace function private.year_ceremony_nominees(
  p_year integer, p_category text
)
 returns table(profile_id uuid, name text, photo text, stats jsonb, rk integer)
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  with scored as (
    select cand.profile_id, cand.name, cand.photo,
      case p_category
        when 'ballon_dor' then (w.goals + w.assists + 2 * w.motm) * 1000 + w.matches_played
        when 'team_spirit' then w.matches_played * 1000
          - least(coalesce(w.avg_response_hours, 999), 999)
        when 'revelation' then (w.goals + w.assists + w.motm)::numeric
          / greatest(w.matches_played, 1) * 1000
        when 'yashin' then w.clean_matches * 1000 + w.matches_played
        else w.matches_played
      end as score,
      case p_category
        when 'ballon_dor' then jsonb_build_array(
          jsonb_build_object('l', 'Buts', 'v', w.goals::text),
          jsonb_build_object('l', 'Passes', 'v', w.assists::text),
          jsonb_build_object('l', 'Meilleur', 'v', w.motm::text),
          jsonb_build_object('l', 'Victoires', 'v', coalesce(round(w.win_pct)::text || ' %', '–')))
        when 'team_spirit' then jsonb_build_array(
          jsonb_build_object('l', 'Matchs', 'v', w.matches_played::text),
          jsonb_build_object('l', 'Réponse moy.', 'v',
            coalesce(round(w.avg_response_hours, 1)::text || ' h', '–')),
          jsonb_build_object('l', 'Badges', 'v', w.badge_count::text))
        when 'yashin' then jsonb_build_array(
          jsonb_build_object('l', 'Matchs', 'v', w.matches_played::text),
          jsonb_build_object('l', 'Clean sheets', 'v', w.clean_matches::text),
          jsonb_build_object('l', 'Victoires', 'v', coalesce(round(w.win_pct)::text || ' %', '–')))
        when 'revelation' then jsonb_build_array(
          jsonb_build_object('l', 'Matchs', 'v', w.matches_played::text),
          jsonb_build_object('l', 'Buts', 'v', w.goals::text),
          jsonb_build_object('l', 'Passes', 'v', w.assists::text),
          jsonb_build_object('l', 'Meilleur', 'v', w.motm::text))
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
    when p_category = 'over40' then true
    else r.rn <= 5
  end
  order by r.rn;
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
    from private.year_ceremony_categories() c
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

create or replace function public.cast_year_ceremony_vote(
  p_category text, p_candidate uuid
)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
  v_uid uuid := private.uid();
  v_phase text;
begin
  if not public.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  v_year := private.year_ceremony_year();
  select phase.phase into v_phase from private.year_ceremony_phase(v_year) phase;
  if v_phase is distinct from 'voting' then
    raise exception 'Le vote est terminé.' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.year_wrapped w
    where w.year = v_year and w.profile_id = v_uid
  ) then
    raise exception 'Seuls les joueurs ayant joué en %, peuvent voter.', v_year
      using errcode = '42501';
  end if;
  if p_candidate = v_uid then
    raise exception 'Tu ne peux pas voter pour toi.' using errcode = '22023';
  end if;
  if not exists (
    select 1 from private.year_ceremony_nominees(v_year, p_category) cand
    where cand.profile_id = p_candidate
  ) then
    raise exception 'Ce joueur n’est pas nominé dans cette catégorie.'
      using errcode = '22023';
  end if;

  insert into public.year_ceremony_votes (year, category, voter_profile_id, candidate_profile_id)
  values (v_year, p_category, v_uid, p_candidate)
  on conflict (club_id, year, category, voter_profile_id)
  do update set candidate_profile_id = excluded.candidate_profile_id,
                voted_at = now();
  return jsonb_build_object('ok', true);
end;
$function$;

create or replace function public.admin_get_year_ceremony_nominees(p_category text)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  v_year := private.year_ceremony_target_year();
  -- Les chiffres de l'année peuvent ne pas encore exister (récap pas ouvert).
  if not exists (select 1 from public.year_wrapped w where w.year = v_year) then
    perform private.build_year_wrapped(v_year);
  end if;
  return jsonb_build_object(
    'custom', exists (
      select 1 from public.year_ceremony_nominees n
      where n.year = v_year and n.category = p_category
    ),
    'players', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', cand.profile_id,
        'name', cand.name,
        'nominated', exists (
          select 1 from private.year_ceremony_nominees(v_year, p_category) nom
          where nom.profile_id = cand.profile_id
        )
      ) order by cand.name)
      from private.year_ceremony_candidates(v_year, p_category) cand
    ), '[]'::jsonb)
  );
end;
$function$;

-- Liste vide = retour à la sélection automatique.
create or replace function public.admin_set_year_ceremony_nominees(
  p_category text, p_profile_ids uuid[]
)
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  v_year := private.year_ceremony_target_year();
  -- Les chiffres de l'année peuvent ne pas encore exister (récap pas ouvert).
  if not exists (select 1 from public.year_wrapped w where w.year = v_year) then
    perform private.build_year_wrapped(v_year);
  end if;
  delete from public.year_ceremony_nominees n
  where n.year = v_year and n.category = p_category;
  insert into public.year_ceremony_nominees (year, category, profile_id)
  select v_year, p_category, cand.profile_id
  from private.year_ceremony_candidates(v_year, p_category) cand
  where cand.profile_id = any (coalesce(p_profile_ids, '{}'::uuid[]));
  -- Un joueur sorti de la liste perd les voix déjà reçues dans la catégorie.
  delete from public.year_ceremony_votes v
  where v.year = v_year and v.category = p_category
    and not exists (
      select 1 from private.year_ceremony_nominees(v_year, p_category) nom
      where nom.profile_id = v.candidate_profile_id
    );
  return coalesce(array_length(p_profile_ids, 1), 0);
end;
$function$;

revoke all on function private.year_ceremony_nominees(integer, text) from public;
revoke all on function public.admin_get_year_ceremony_nominees(text) from public, anon;
revoke all on function public.admin_set_year_ceremony_nominees(text, uuid[]) from public, anon;
alter function private.year_ceremony_nominees(integer, text) owner to club_scope;
alter function public.get_year_ceremony_state() owner to club_scope;
alter function public.cast_year_ceremony_vote(text, uuid) owner to club_scope;
alter function public.admin_get_year_ceremony_nominees(text) owner to club_scope;
alter function public.admin_set_year_ceremony_nominees(text, uuid[]) owner to club_scope;
grant execute on function private.year_ceremony_nominees(integer, text) to club_scope;
grant execute on function public.get_year_ceremony_state() to authenticated, service_role;
grant execute on function public.cast_year_ceremony_vote(text, uuid) to authenticated, service_role;
grant execute on function public.admin_get_year_ceremony_nominees(text) to authenticated, service_role;
grant execute on function public.admin_set_year_ceremony_nominees(text, uuid[]) to authenticated, service_role;

commit;
