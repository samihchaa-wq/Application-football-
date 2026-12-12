-- Récap de l'année : une notification par joueur, une seule fois par année,
-- quand son récap devient disponible (ouverture automatique ou interrupteur
-- « ouvrir dès maintenant »). Coupe-circuit du club respecté
-- (notifications_paused). Reçoit : tout compte actif dont le récap existe,
-- donc tout joueur avec un compte ayant au moins un match dans l'année, même
-- s'il n'est plus dans l'effectif de la saison en cours.

create table private.year_wrapped_notified (
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  year integer not null,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  notified_at timestamptz not null default now(),
  primary key (club_id, year, profile_id)
);
create index year_wrapped_notified_profile_id_idx
  on private.year_wrapped_notified (profile_id);
alter table private.year_wrapped_notified enable row level security;
revoke all on private.year_wrapped_notified from public, anon, authenticated;
grant select, insert, update, delete on private.year_wrapped_notified to club_scope;
grant all on private.year_wrapped_notified to service_role;
create policy club_isolation on private.year_wrapped_notified
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on private.year_wrapped_notified
  for all to club_scope using (true) with check (true);

create or replace function private.notify_year_wrapped_ready(p_year integer)
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_token text;
  v_ids uuid[];
begin
  if private.is_feature_enabled('notifications_paused') then
    return 0;
  end if;

  select secret.decrypted_secret into v_token
  from private.vault_secrets() secret
  where secret.name = 'push_internal_token';
  if v_token is null then
    return 0;
  end if;

  -- Comptes actifs dont le récap existe et qui n'ont pas encore été prévenus ;
  -- la ligne « prévenu » est posée avant l'envoi : jamais deux fois.
  with fresh as (
    insert into private.year_wrapped_notified (year, profile_id)
    select w.year, w.profile_id
    from public.year_wrapped w
    join public.profiles p on p.id = w.profile_id
    where w.year = p_year
      and p.status = 'active'
      and coalesce(p.is_test_account, false) = false
    on conflict do nothing
    returning profile_id
  )
  select coalesce(array_agg(profile_id), '{}'::uuid[]) into v_ids from fresh;

  if coalesce(array_length(v_ids, 1), 0) = 0 then
    return 0;
  end if;

  perform private.http_post(
    url := private.edge_function_url('send-push'),
    body := jsonb_build_object(
      'kind', 'custom',
      'log_kind', 'year_wrapped',
      'profile_ids', to_jsonb(v_ids),
      'title', 'Revis ton année ' || p_year || ' ⚽',
      'message', 'Tes matchs, tes buts, ton onze type… ton récap est prêt. Touche pour le découvrir.',
      'url', 'wrapped'
    ),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-token', v_token
    ),
    timeout_milliseconds := 10000
  );
  return array_length(v_ids, 1);
exception when others then
  raise warning 'notify_year_wrapped_ready: %', sqlerrm;
  return 0;
end;
$function$;

revoke all on function private.notify_year_wrapped_ready(integer) from public;
alter function private.notify_year_wrapped_ready(integer) owner to club_scope;
grant execute on function private.notify_year_wrapped_ready(integer) to club_scope;

-- Le travail de fond prévient aussi les joueurs (même quand le récap est déjà
-- à jour : les nouveaux comptes actifs sont prévenus à leur tour, une fois).
create or replace function private.process_year_wrapped()
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
  v_last timestamptz;
  v_done integer := 0;
begin
  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    return 0;
  end if;

  select max(m.updated_at) into v_last
  from public.matches m
  where m.kickoff_at >= make_timestamptz(v_year, 1, 1, 0, 0, 0, 'Europe/Paris')
    and m.kickoff_at < make_timestamptz(v_year + 1, 1, 1, 0, 0, 0, 'Europe/Paris')
    and m.status in ('termine', 'archive');

  if not exists (
    select 1 from public.year_wrapped w
    where w.year = v_year and w.computed_at >= v_last
  ) then
    v_done := private.build_year_wrapped(v_year);
    perform private.build_year_wrapped_xi(v_year);
  end if;

  perform private.notify_year_wrapped_ready(v_year);
  return v_done;
end;
$function$;
