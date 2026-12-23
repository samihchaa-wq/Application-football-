-- Un téléphone passe d'un compte à l'autre, même quand les deux comptes sont
-- dans deux clubs différents.
--
-- Un téléphone n'a qu'un seul point d'envoi des notifications. Quand un autre
-- compte du même club l'enregistrait, il lui était rattaché. Quand c'était un
-- compte d'un autre club, la règle de cloisonnement cachait l'ancienne ligne :
-- l'enregistrement échouait en silence, la cloche restait allumée et le
-- téléphone continuait de recevoir les messages de l'ancien club.

-- Seul accès, hors cloisonnement, à la ligne d'un autre club : l'effacer quand
-- le téléphone lui-même s'enregistre. Le point d'envoi est une adresse longue et
-- secrète que seul ce téléphone connaît.
create or replace function private.release_push_endpoint(p_endpoint text)
returns void
language sql
security definer
set search_path to ''
as $$
  delete from public.push_subscriptions subscription
  where subscription.endpoint = p_endpoint
    and subscription.club_id is distinct from (select private.current_club_id());
$$;

revoke all on function private.release_push_endpoint(text) from public, anon, authenticated;
grant execute on function private.release_push_endpoint(text) to club_scope;

create or replace function public.register_push_subscription(
  p_endpoint text,
  p_p256dh text,
  p_auth text,
  p_user_agent text default null
)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  actor_id uuid := (select private.uid());
begin
  if actor_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.profiles p
    where p.id = actor_id
      and p.status = 'active'
  ) then
    raise exception 'Active profile not found' using errcode = '42501';
  end if;

  if btrim(coalesce(p_endpoint, '')) = ''
     or btrim(coalesce(p_p256dh, '')) = ''
     or btrim(coalesce(p_auth, '')) = '' then
    raise exception 'Invalid push subscription' using errcode = '22023';
  end if;

  if length(p_endpoint) > 2048
     or length(p_p256dh) > 512
     or length(p_auth) > 512
     or length(coalesce(p_user_agent, '')) > 512 then
    raise exception 'Push subscription fields are too long' using errcode = '22001';
  end if;

  -- Ce téléphone était rattaché à un compte d'un autre club.
  perform private.release_push_endpoint(p_endpoint);

  insert into public.push_subscriptions(
    profile_id,
    endpoint,
    p256dh,
    auth,
    user_agent
  )
  values (
    actor_id,
    p_endpoint,
    p_p256dh,
    p_auth,
    p_user_agent
  )
  on conflict (endpoint) do update
  set profile_id = excluded.profile_id,
      p256dh = excluded.p256dh,
      auth = excluded.auth,
      user_agent = excluded.user_agent,
      updated_at = now();

  delete from public.push_subscriptions ps
  using (
    select id
    from (
      select
        id,
        row_number() over (order by updated_at desc, created_at desc, id desc) as rn
      from public.push_subscriptions
      where profile_id = actor_id
    ) ranked
    where rn > 5
  ) old
  where ps.id = old.id;
end;
$function$;
