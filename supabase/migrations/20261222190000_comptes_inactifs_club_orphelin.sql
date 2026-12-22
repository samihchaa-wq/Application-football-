-- Comptes inactifs : plus de club orphelin avec un abonnement payé.
--
-- Problème (liste du 21/12, défaut 9) : l'administrateur seul dans son club,
-- inactif depuis 2 ans, était supprimé par la tâche de nuit. Le club restait,
-- sans personne, avec un abonnement payé encore en cours (et personne pour le
-- gérer ni être remboursé). La suppression à la demande du membre
-- (manage-user, delete-self) bloque déjà ce cas ; pas celle pour inactivité.
--
-- Règle : le seul membre d'un club dont l'abonnement payé court encore n'est
-- ni prévenu ni supprimé (il redevient concerné à la fin de la période payée).
-- Seul membre d'un club sans abonnement payé : la fonction serveur
-- account-email efface aussi le club vide, comme delete-self.
-- Reprend la version de 20261217130000 (clubs suspendus) + ce filtre.
begin;

create or replace function public.internal_inactive_accounts(p_now timestamp with time zone default now())
 returns table(profile_id uuid, club_id uuid, action text, email text, first_name text, last_activity_at timestamp with time zone, deletion_on date)
 language plpgsql
 security definer
 set search_path to ''
as $function$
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
    -- conservation promise : ni avertissement ni suppression.
    and not exists (
      select 1 from public.clubs suspended_club
      where suspended_club.id = profile.club_id
        and suspended_club.status = 'suspended'
    )
    -- Seul membre d'un club à l'abonnement payé en cours : on ne laisse pas
    -- un club payé sans personne.
    and not (
      not exists (
        select 1 from public.profiles other
        where other.club_id = profile.club_id
          and other.id <> profile.id
          and not exists (
            select 1 from private.platform_operators other_operator
            where other_operator.user_id = other.id
          )
      )
      and exists (
        select 1 from public.club_subscriptions paid
        where paid.club_id = profile.club_id
          and paid.status in ('active', 'past_due')
          and paid.current_period_end > p_now
      )
    )
    and not exists (
      select 1 from private.platform_operators operator
      where operator.user_id = profile.id
    )
    and (
      -- À prévenir : il reste un mois ou moins avant le délai.
      (notice.profile_id is null
        and activity.last_activity_at
          <= p_now - private.inactive_account_delay() + private.inactive_account_notice())
      or
      -- À supprimer : délai passé, et prévenu depuis au moins un mois.
      (notice.profile_id is not null
        and activity.last_activity_at <= p_now - private.inactive_account_delay()
        and notice.notified_at <= p_now - private.inactive_account_notice())
    )
  order by activity.last_activity_at;
end;
$function$;

revoke all on function public.internal_inactive_accounts(timestamptz) from public, anon, authenticated;
grant execute on function public.internal_inactive_accounts(timestamptz) to service_role;

commit;
