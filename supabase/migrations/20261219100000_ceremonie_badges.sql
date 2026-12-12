-- Badge du vainqueur de chaque catégorie du Ballon d'or. Le badge est créé
-- avec le formulaire des badges ; il n'est décerné au gagnant qu'après qu'il a
-- vu sa récompense dans la cérémonie.

alter table public.year_ceremony_categories add column badge_code text;

-- Badge lié à chaque catégorie (pour les réglages).
create or replace function public.admin_get_year_ceremony_badges()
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
      'key', c.key, 'code', bd.code, 'name', bd.name,
      'image_url', bd.image_url, 'color', bd.color, 'description', bd.description
    ))
    from public.year_ceremony_categories c
    join public.badges bd on bd.code = c.badge_code
  ), '[]'::jsonb);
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
  if not found then
    raise exception 'Catégorie introuvable.' using errcode = 'P0002';
  end if;
end;
$function$;

-- Le gagnant vient de voir sa récompense : il reçoit son badge (une seule
-- fois). Refusé tant que le vote n'est pas clos ou si ce n'est pas lui.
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
        'badge', (
          select jsonb_build_object('name', bd.name, 'image_url', bd.image_url,
                                    'color', bd.color)
          from public.year_ceremony_categories yc
          join public.badges bd on bd.code = yc.badge_code
          where yc.key = c.key
        ),
        'podium', (
          select coalesce(jsonb_agg(jsonb_build_object(
            'id', ranked.candidate_profile_id,
            'name', cand.name,
            'photo', cand.photo,
            'votes', ranked.votes,
            'rank', ranked.rank,
            'me', ranked.candidate_profile_id = private.uid()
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

revoke all on function public.admin_get_year_ceremony_badges() from public, anon;
revoke all on function public.admin_set_year_ceremony_category_badge(text, text) from public, anon;
revoke all on function public.claim_year_ceremony_badge(text) from public, anon;
alter function public.admin_get_year_ceremony_badges() owner to club_scope;
alter function public.admin_set_year_ceremony_category_badge(text, text) owner to club_scope;
alter function public.claim_year_ceremony_badge(text) owner to club_scope;
grant execute on function public.admin_get_year_ceremony_badges() to authenticated, service_role;
grant execute on function public.admin_set_year_ceremony_category_badge(text, text) to authenticated, service_role;
grant execute on function public.claim_year_ceremony_badge(text) to authenticated, service_role;
