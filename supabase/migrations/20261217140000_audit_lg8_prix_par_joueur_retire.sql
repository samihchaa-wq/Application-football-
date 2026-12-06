-- Audit de logique du 06/12/2026 : LG8.
-- Le « prix par joueur » n'est plus utilisé : le montant dû ne dépend que du
-- forfait du club. Le « montant annuel » affiché (résumé du club, liste de la
-- console éditeur) divergeait dès qu'un prix par joueur était saisi.
-- Désormais : montant annuel = forfait. La colonne reste (historique) mais
-- vaut 0 et le paramètre p_price_per_player_cents de platform_update_club est
-- accepté puis ignoré, pour ne pas casser la console éditeur déjà déployée.
begin;

update public.club_subscriptions set price_per_player_cents = 0
where price_per_player_cents <> 0;

CREATE OR REPLACE FUNCTION private.club_subscription_summary()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_sub public.club_subscriptions;
  v_players integer := private.club_billable_players();
  v_state text;
begin
  select * into v_sub
  from public.club_subscriptions sub
  where sub.club_id = private.current_club_id();

  if not found then
    return null;
  end if;

  v_state := case
    when v_sub.status = 'trialing' and v_sub.trial_ends_at > now() + interval '7 days' then 'trial'
    when v_sub.status = 'trialing' and v_sub.trial_ends_at > now() then 'trial_ending'
    when v_sub.status = 'trialing' then 'to_pay'
    else v_sub.status
  end;

  return jsonb_build_object(
    'state', v_state,
    'status', v_sub.status,
    'trial_ends_at', v_sub.trial_ends_at,
    'trial_days_left', greatest(0, ceil(extract(epoch from v_sub.trial_ends_at - now()) / 86400))::integer,
    'current_period_end', v_sub.current_period_end,
    'billable_players', v_players,
    'base_price_cents', v_sub.base_price_cents,
    'yearly_amount_cents', v_sub.base_price_cents,
    'referral_discount_percent', private.club_referral_discount_percent(v_sub.club_id),
    'amount_due_cents', private.club_amount_due_cents(v_sub.club_id),
    'suspension_on', private.club_suspension_due_at(
      v_sub.status, v_sub.trial_ends_at, v_sub.current_period_end)
  );
end;
$function$;
CREATE OR REPLACE FUNCTION public.platform_list_clubs()
 RETURNS TABLE(id uuid, name text, status text, created_at timestamp with time zone, members bigint, billable_players bigint, subscription_status text, trial_ends_at timestamp with time zone, current_period_end timestamp with time zone, yearly_amount_cents bigint, storage_used_bytes bigint, storage_quota_bytes bigint, last_activity_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;

  return query
  with members as (
    select profile.club_id, count(*) as members, max(profile.updated_at) as last_profile_at
    from public.profiles profile
    where profile.status = 'active'
    group by profile.club_id
  ),
  players as (
    select season_player.club_id, count(distinct season_player.player_id) as players
    from public.season_players season_player
    join public.seasons season on season.id = season_player.season_id
    where season.status = 'open' and season_player.is_active
    group by season_player.club_id
  ),
  files as (
    select profile.club_id,
           sum(coalesce((object.metadata ->> 'size')::bigint, 0))::bigint as used
    from storage.objects object
    join public.profiles profile on profile.id::text = object.owner_id
    where object.bucket_id in ('profile-photos', 'badge-images')
    group by profile.club_id
  ),
  activity as (
    select match.club_id, max(match.updated_at) as last_match_at
    from public.matches match
    group by match.club_id
  )
  select
    club.id, club.name, club.status, club.created_at,
    coalesce(members.members, 0),
    coalesce(players.players, 0),
    sub.status, sub.trial_ends_at, sub.current_period_end,
    coalesce(sub.base_price_cents, 0)::bigint,
    coalesce(files.used, 0),
    club.storage_quota_bytes,
    greatest(members.last_profile_at, activity.last_match_at)
  from public.clubs club
  left join public.club_subscriptions sub on sub.club_id = club.id
  left join members on members.club_id = club.id
  left join players on players.club_id = club.id
  left join files on files.club_id = club.id
  left join activity on activity.club_id = club.id
  order by club.created_at desc;
end;
$function$;
CREATE OR REPLACE FUNCTION public.platform_update_club(p_club_id uuid, p_status text DEFAULT NULL::text, p_subscription_status text DEFAULT NULL::text, p_trial_ends_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_current_period_end timestamp with time zone DEFAULT NULL::timestamp with time zone, p_price_per_player_cents integer DEFAULT NULL::integer, p_base_price_cents integer DEFAULT NULL::integer, p_storage_quota_bytes bigint DEFAULT NULL::bigint, p_notes text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;
  if not exists (select 1 from public.clubs where id = p_club_id) then
    raise exception 'Club inconnu.' using errcode = 'PT404';
  end if;

  insert into private.platform_audit_log (operator_id, club_id, action, details)
  values (
    (select private.uid()),
    p_club_id,
    'platform_update_club',
    jsonb_strip_nulls(jsonb_build_object(
      'status', p_status,
      'subscription_status', p_subscription_status,
      'trial_ends_at', p_trial_ends_at,
      'current_period_end', p_current_period_end,
      'base_price_cents', p_base_price_cents,
      'storage_quota_bytes', p_storage_quota_bytes,
      'notes_changed', p_notes is not null
    ))
  );

  update public.clubs
  set status = coalesce(p_status, status),
      storage_quota_bytes = coalesce(p_storage_quota_bytes, storage_quota_bytes)
  where id = p_club_id;

  update public.club_subscriptions
  set status = coalesce(p_subscription_status, status),
      trial_ends_at = coalesce(p_trial_ends_at, trial_ends_at),
      current_period_end = coalesce(p_current_period_end, current_period_end),
      base_price_cents = coalesce(p_base_price_cents, base_price_cents),
      notes = coalesce(p_notes, notes),
      updated_at = now()
  where club_id = p_club_id;
end;
$function$;

commit;
