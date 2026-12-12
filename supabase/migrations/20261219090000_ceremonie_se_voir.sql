-- Un nominé se voit dans la liste (grisé, non votable : le vote pour soi
-- reste refusé par cast_year_ceremony_vote).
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
            'stats', cand.stats, 'me', cand.profile_id = v_uid
          ) order by cand.rk, cand.name)
          from private.year_ceremony_nominees(v_year, c.key) cand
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
