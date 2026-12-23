-- Console de gestion, fiche d'un club : « Total payé » comptait encore les
-- paiements remboursés, alors que la Caisse les déduit. Seules les trois sommes
-- changent (voir la version précédente de cette fonction).
CREATE OR REPLACE FUNCTION public.platform_control_overview()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_today date := (now() at time zone 'Europe/Paris')::date;
  v_clubs jsonb;
  v_totals jsonb;
  v_daily jsonb;
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;

  with members as (
    select profile.club_id, count(*) as members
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
  visits as (
    select visit.club_id,
           count(*) filter (where visit.day > v_today - 30) as visits_30d,
           count(distinct visit.profile_id) filter (where visit.day > v_today - 7) as people_7d,
           count(*) filter (where visit.day = v_today) as visits_today,
           max(visit.day) as last_visit_on
    from private.profile_daily_visits visit
    group by visit.club_id
  ),
  matches as (
    select match.club_id, count(*) as matches
    from public.matches match
    group by match.club_id
  ),
  payments as (
    select payment.club_id,
           sum(payment.amount_cents - payment.refunded_cents) as paid_cents,
           max(payment.received_on) as last_payment_on
    from public.club_payments payment
    group by payment.club_id
  ),
  rows as (
    select
      club.id, club.name, club.status, club.created_at,
      sub.status as subscription_status, sub.trial_ends_at, sub.current_period_end,
      sub.auto_suspended_at,
      case sub.status
        when 'trialing' then sub.trial_ends_at
        when 'active' then sub.current_period_end
      end as next_due_at,
      coalesce(members.members, 0) as members,
      coalesce(players.players, 0) as players,
      coalesce(visits.visits_30d, 0) as visits_30d,
      round(
        coalesce(visits.visits_30d, 0)::numeric
          / least(30, greatest(1, v_today - (club.created_at at time zone 'Europe/Paris')::date + 1)),
        1
      ) as visits_per_day,
      coalesce(visits.people_7d, 0) as people_7d,
      coalesce(visits.visits_today, 0) as visits_today,
      visits.last_visit_on,
      coalesce(matches.matches, 0) as matches,
      coalesce(payments.paid_cents, 0) as paid_cents,
      payments.last_payment_on,
      sub.base_price_cents,
      private.club_amount_due_cents(club.id) as amount_due_cents,
      case when club.status = 'suspended' and sub.auto_suspended_at is not null
        then sub.auto_suspended_at + private.unpaid_data_retention()
      end as deletion_at
    from public.clubs club
    left join public.club_subscriptions sub on sub.club_id = club.id
    left join members on members.club_id = club.id
    left join players on players.club_id = club.id
    left join visits on visits.club_id = club.id
    left join matches on matches.club_id = club.id
    left join payments on payments.club_id = club.id
  )
  select
    coalesce(jsonb_agg(jsonb_build_object(
      'id', r.id,
      'name', r.name,
      'status', r.status,
      'created_at', r.created_at,
      'subscription_status', r.subscription_status,
      'trial_ends_at', r.trial_ends_at,
      'current_period_end', r.current_period_end,
      'next_due_at', r.next_due_at,
      'members', r.members,
      'players', r.players,
      'visits_30d', r.visits_30d,
      'visits_per_day', r.visits_per_day,
      'people_7d', r.people_7d,
      'visits_today', r.visits_today,
      'last_visit_on', r.last_visit_on,
      'matches', r.matches,
      'paid_cents', r.paid_cents,
      'last_payment_on', r.last_payment_on,
      'base_price_cents', r.base_price_cents,
      'amount_due_cents', r.amount_due_cents,
      'deletion_at', r.deletion_at
    ) order by r.created_at desc), '[]'::jsonb),
    jsonb_build_object(
      'clubs', count(*),
      'trialing', count(*) filter (where r.status = 'active' and r.subscription_status = 'trialing'),
      'paying', count(*) filter (where r.status = 'active' and r.subscription_status = 'active'),
      'suspended', count(*) filter (where r.status = 'suspended'),
      'new_30d', count(*) filter (where r.created_at > now() - interval '30 days'),
      'trials_ending_7d', count(*) filter (
        where r.status = 'active' and r.subscription_status = 'trialing'
          and r.trial_ends_at between now() and now() + interval '7 days'),
      'due_30d', count(*) filter (
        where r.status = 'active' and r.next_due_at < now() + interval '30 days'),
      'due_30d_cents', coalesce(sum(r.amount_due_cents) filter (
        where r.status = 'active' and r.next_due_at < now() + interval '30 days'), 0),
      'expected_12m_cents', coalesce(sum(r.amount_due_cents) filter (
        where r.status = 'active' and r.next_due_at < now() + interval '1 year'), 0),
      'members', coalesce(sum(r.members), 0),
      'players', coalesce(sum(r.players), 0),
      'visits_today', coalesce(sum(r.visits_today), 0),
      'people_7d', coalesce(sum(r.people_7d), 0),
      'collected_total_cents', (select coalesce(sum(amount_cents - refunded_cents), 0) from public.club_payments),
      'collected_year_cents', (
        select coalesce(sum(amount_cents - refunded_cents), 0) from public.club_payments
        where extract(year from received_on) = extract(year from v_today)),
      'to_delete_90d', count(*) filter (where r.deletion_at < now() + interval '90 days')
    )
  into v_clubs, v_totals
  from rows r;

  select jsonb_agg(jsonb_build_object('day', series.day::date, 'visits', coalesce(daily.visits, 0))
                   order by series.day)
  into v_daily
  from generate_series(v_today - 29, v_today, interval '1 day') as series(day)
  left join (
    select visit.day, count(*) as visits
    from private.profile_daily_visits visit
    where visit.day > v_today - 30
    group by visit.day
  ) daily on daily.day = series.day::date;

  return jsonb_build_object(
    'generated_at', now(),
    'clubs', v_clubs,
    'totals', v_totals,
    'daily_visits', v_daily
  );
end;
$function$;
