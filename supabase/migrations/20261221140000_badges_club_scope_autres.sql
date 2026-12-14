-- Badges : les fonctions de texte, de seuil, d'attribution et de retrait ne
-- travaillent plus que sur les badges et les joueurs du club de l'administrateur.
--
-- Avant : ces fonctions cherchaient le badge par son code seul. Tous les clubs
-- ont les mêmes codes et les fonctions ignorent le cloisonnement : un admin
-- pouvait changer le texte ou le seuil d'un badge dans tous les clubs, et
-- attribuer ou retirer un badge à un joueur d'un autre club.
-- Maintenant : badge ET joueur doivent être du club de l'administrateur.
-- Même correction que l'image de badge (migration 20261221130000).
--
-- Ne change pas : droits d'accès, messages d'erreur, calculs, journal des
-- badges. Corps de départ = ceux de la production (md5 vérifiés le 14/12 ;
-- le texte garde l'errcode PT404 de la production).

create or replace function public.staff_award_badge(p_profile_id uuid, p_badge_code text)
returns boolean
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_badge_id uuid;
  v_badge_name text;
  v_occurred_at timestamptz := now();
  v_before jsonb;
  v_after jsonb;
begin
  if not private.can_manage_badges() then
    raise exception 'Badge administration access required' using errcode = '42501';
  end if;

  select id, name
  into v_badge_id, v_badge_name
  from public.badges
  where code = p_badge_code
    and club_id = (select private.current_club_id());

  if not found then
    raise exception 'Unknown badge' using errcode = '22023';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = p_profile_id and p.club_id = (select private.current_club_id())
  ) then
    raise exception 'Unknown profile' using errcode = '22023';
  end if;

  if p_badge_code = 'role_goalkeeper'
     and not exists (
       select 1
       from public.profiles p
       where p.id = p_profile_id
         and p.is_goalkeeper is true
     ) then
    raise exception 'Goalkeeper badge can only be awarded to a goalkeeper'
      using errcode = '22023';
  end if;

  select jsonb_build_object(
    'profile_id', pb.profile_id,
    'badge_id', pb.badge_id,
    'source', pb.source,
    'awarded_by', pb.awarded_by,
    'awarded_at', pb.awarded_at
  )
  into v_before
  from public.profile_badges pb
  where pb.profile_id = p_profile_id
    and pb.badge_id = v_badge_id;

  if v_before is not null and v_before ->> 'source' = 'manual' then
    return true;
  end if;

  insert into public.profile_badges(
    profile_id, badge_id, source, awarded_by, awarded_at
  )
  values (
    p_profile_id, v_badge_id, 'manual', private.uid(), v_occurred_at
  )
  on conflict (profile_id, badge_id) do update
  set source = 'manual',
      awarded_by = private.uid(),
      awarded_at = v_occurred_at
  returning jsonb_build_object(
    'profile_id', profile_id,
    'badge_id', badge_id,
    'source', source,
    'awarded_by', awarded_by,
    'awarded_at', awarded_at
  )
  into v_after;

  insert into private.profile_badge_audit_log(
    event_type,
    profile_id,
    badge_id,
    badge_code,
    badge_name,
    actor_profile_id,
    occurred_at,
    source,
    metadata,
    state_before,
    state_after
  )
  values (
    'award',
    p_profile_id,
    v_badge_id,
    p_badge_code,
    v_badge_name,
    private.uid(),
    v_occurred_at,
    'manual',
    jsonb_build_object(
      'reason',
      case when v_before is null then 'manual_award' else 'manual_override' end
    ),
    v_before,
    v_after
  );

  return true;
end;
$function$;

create or replace function public.staff_revoke_badge(p_profile_id uuid, p_badge_code text)
returns boolean
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_badge_id uuid;
  v_badge_name text;
  v_before jsonb;
  v_removed_source text;
  v_occurred_at timestamptz := now();
begin
  if not private.can_manage_badges() then
    raise exception 'Badge administration access required' using errcode = '42501';
  end if;

  select id, name
  into v_badge_id, v_badge_name
  from public.badges
  where code = p_badge_code
    and club_id = (select private.current_club_id());

  if not found then
    raise exception 'Unknown badge' using errcode = '22023';
  end if;

  delete from public.profile_badges
  where profile_id = p_profile_id
    and exists (select 1 from public.profiles p
                where p.id = p_profile_id and p.club_id = (select private.current_club_id()))
    and badge_id = v_badge_id
  returning
    source,
    jsonb_build_object(
      'profile_id', profile_id,
      'badge_id', badge_id,
      'source', source,
      'awarded_by', awarded_by,
      'awarded_at', awarded_at
    )
  into v_removed_source, v_before;

  if found then
    insert into private.profile_badge_audit_log(
      event_type,
      profile_id,
      badge_id,
      badge_code,
      badge_name,
      actor_profile_id,
      occurred_at,
      source,
      metadata,
      state_before,
      state_after
    )
    values (
      'revoke',
      p_profile_id,
      v_badge_id,
      p_badge_code,
      v_badge_name,
      private.uid(),
      v_occurred_at,
      v_removed_source,
      jsonb_build_object('reason', 'manual_revoke'),
      v_before,
      null
    );
  end if;

  perform public.recalculate_profile_badges(p_profile_id);
  return true;
end;
$function$;

create or replace function public.staff_update_badge_text(p_badge_code text, p_name text, p_description text default ''::text)
returns boolean
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if not private.can_manage_badges() then
    raise exception 'Badge administration access required' using errcode = '42501';
  end if;

  if nullif(btrim(p_badge_code), '') is null then
    raise exception 'Badge code is required' using errcode = '22023';
  end if;

  if nullif(btrim(p_name), '') is null then
    raise exception 'Badge name is required' using errcode = '22023';
  end if;

  if char_length(btrim(p_name)) > 60 then
    raise exception 'Badge name is too long' using errcode = '22023';
  end if;

  if char_length(btrim(coalesce(p_description, ''))) > 300 then
    raise exception 'Badge description is too long' using errcode = '22023';
  end if;

  update public.badges
  set name = btrim(p_name),
      description = btrim(coalesce(p_description, ''))
  where code = btrim(p_badge_code)
    and club_id = (select private.current_club_id());

  if not found then
    raise exception 'Badge not found' using errcode = 'PT404';
  end if;

  return true;
end;
$function$;

create or replace function public.staff_update_badge_threshold(p_badge_code text, p_threshold integer)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_badge record;
  v_lower integer;
  v_higher integer;
  v_description text;
begin
  if not (select private.can_manage_badges()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  if p_threshold is null or p_threshold < 1 or p_threshold > 10000 then
    raise exception 'Le seuil doit être compris entre 1 et 10 000.'
      using errcode = '22023';
  end if;

  -- La règle de cloisonnement ne laisse voir que les badges du club courant.
  select badge.id, badge.code, badge.metric, badge.threshold, badge.description
  into v_badge
  from public.badges badge
  where badge.code = p_badge_code
    and badge.club_id = (select private.current_club_id())
    and badge.auto
    and badge.kind = 'tier'
    and badge.metric is not null
    and badge.threshold is not null
  for update;

  if not found
     or v_badge.metric in ('max_match_goals', 'max_match_assists',
                           'seasons_complete', 'bet_against_grinta')
     or v_badge.metric like 'title\_%' then
    raise exception 'Ce badge n’a pas de seuil réglable.' using errcode = '22023';
  end if;

  if p_threshold = v_badge.threshold then
    return jsonb_build_object('code', v_badge.code, 'threshold', v_badge.threshold);
  end if;

  select max(other.threshold) into v_lower
  from public.badges other
  where other.club_id = (select private.current_club_id())
    and other.kind = 'tier' and other.metric = v_badge.metric
    and other.id <> v_badge.id and other.threshold < v_badge.threshold;
  select min(other.threshold) into v_higher
  from public.badges other
  where other.club_id = (select private.current_club_id())
    and other.kind = 'tier' and other.metric = v_badge.metric
    and other.id <> v_badge.id and other.threshold > v_badge.threshold;

  if (v_lower is not null and p_threshold <= v_lower)
     or (v_higher is not null and p_threshold >= v_higher) then
    raise exception 'Le seuil doit rester entre les paliers voisins (% et %).',
      coalesce(v_lower::text, '1'), coalesce(v_higher::text, '10 000')
      using errcode = '22023';
  end if;

  -- La description suit le nouveau nombre quand elle citait l'ancien.
  v_description := v_badge.description;
  if v_description ~ ('(^|[^0-9])' || v_badge.threshold || '([^0-9]|$)') then
    v_description := regexp_replace(
      v_description,
      '(^|[^0-9])' || v_badge.threshold || '([^0-9]|$)',
      '\1' || p_threshold || '\2'
    );
  end if;

  update public.badges
  set threshold = p_threshold,
      description = v_description
  where id = v_badge.id;

  -- Décerne le badge à ceux qui atteignent désormais le seuil (club courant).
  perform public.recalculate_all_badges();

  return jsonb_build_object('code', v_badge.code, 'threshold', p_threshold);
end;
$function$;

