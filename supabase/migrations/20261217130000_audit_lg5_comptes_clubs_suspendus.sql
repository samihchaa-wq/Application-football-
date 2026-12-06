-- Audit de logique du 06/12/2026 : LG5.
-- Les CGV et la politique de confidentialité promettent de garder les données
-- d'un club suspendu 3 ans. Le ménage des comptes inactifs (2 ans) ne
-- regardait pas l'état du club : il supprimait les membres d'un club suspendu.
-- Les comptes d'un club suspendu sont désormais exclus (ni avertissement, ni
-- suppression). Ils redeviennent concernés si le club est réactivé.
begin;

CREATE OR REPLACE FUNCTION public.internal_inactive_accounts(p_now timestamp with time zone DEFAULT now())
 RETURNS TABLE(profile_id uuid, club_id uuid, action text, email text, first_name text, last_activity_at timestamp with time zone, deletion_on date)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  -- La personne est revenue depuis l'avertissement : on repart de zéro.
  delete from private.inactive_account_notices notice
  using private.account_last_activity() activity
  where activity.profile_id = notice.profile_id
    and activity.last_activity_at > notice.activity_at;

  return query
  select profile.id,
    profile.club_id,
    case when notice.profile_id is null then 'notify' else 'delete' end,
    coalesce(profile.contact_email, profile.pending_contact_email),
    profile.first_name,
    activity.last_activity_at,
    (greatest(
      activity.last_activity_at + private.inactive_account_delay(),
      coalesce(notice.notified_at, p_now) + private.inactive_account_notice()
    ) at time zone 'Europe/Paris')::date
  from public.profiles profile
  join private.account_last_activity() activity on activity.profile_id = profile.id
  left join private.inactive_account_notices notice on notice.profile_id = profile.id
  where profile.id <> '00000000-0000-0000-0000-000000000001'
    -- LG5 : un club suspendu garde ses comptes pendant toute la durée de
    -- conservation promise (3 ans) : ni avertissement ni suppression.
    and not exists (
      select 1 from public.clubs suspended_club
      where suspended_club.id = profile.club_id
        and suspended_club.status = 'suspended'
    )
    and not exists (
      select 1 from private.platform_operators operator
      where operator.user_id = profile.id
    )
    and (
      -- À prévenir : il reste un mois ou moins avant les 3 ans.
      (notice.profile_id is null
        and activity.last_activity_at
          <= p_now - private.inactive_account_delay() + private.inactive_account_notice())
      or
      -- À supprimer : 3 ans passés, et prévenu depuis au moins un mois.
      (notice.profile_id is not null
        and activity.last_activity_at <= p_now - private.inactive_account_delay()
        and notice.notified_at <= p_now - private.inactive_account_notice())
    )
  order by activity.last_activity_at;
end;
$function$;

commit;
