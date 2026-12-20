-- Récap de l'année : enregistre qui l'ouvre et quand ; l'admin voit la liste.
begin;

create table public.year_wrapped_opens (
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  year integer not null,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  first_opened_at timestamptz not null default now(),
  last_opened_at timestamptz not null default now(),
  open_count integer not null default 1,
  primary key (club_id, year, profile_id)
);
create index year_wrapped_opens_profile_id_idx on public.year_wrapped_opens (profile_id);
alter table public.year_wrapped_opens enable row level security;
revoke all on public.year_wrapped_opens from public, anon, authenticated;
grant all on public.year_wrapped_opens to service_role;
grant select, insert, update, delete on public.year_wrapped_opens to club_scope;
create policy club_isolation on public.year_wrapped_opens
  as restrictive for all to public
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
create policy club_scope_access on public.year_wrapped_opens
  for all to club_scope using (true) with check (true);

create policy active_authenticated_profile_only on public.year_wrapped_opens
  as restrictive for all to authenticated
  using ((select private.is_active_profile()))
  with check ((select private.is_active_profile()));

create or replace function public.record_year_wrapped_open()
 returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
begin
  if not public.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    return;
  end if;
  insert into public.year_wrapped_opens (year, profile_id)
  values (v_year, (select auth.uid()))
  on conflict (club_id, year, profile_id) do update
    set last_opened_at = now(), open_count = public.year_wrapped_opens.open_count + 1;
end;
$function$;

create or replace function public.admin_get_year_wrapped_opens()
 returns jsonb
 language plpgsql
 stable
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    return jsonb_build_object('year', null, 'players', '[]'::jsonb);
  end if;
  return jsonb_build_object('year', v_year, 'players', coalesce((
    select jsonb_agg(jsonb_build_object(
      'name', coalesce(nullif(btrim(profile.surnom), ''),
        nullif(btrim(concat_ws(' ', profile.first_name, profile.last_name)), ''), 'Joueur'),
      'first_opened_at', opens.first_opened_at,
      'last_opened_at', opens.last_opened_at,
      'count', opens.open_count
    ) order by opens.first_opened_at is null, opens.first_opened_at)
    from public.year_wrapped w
    join public.profiles profile on profile.id = w.profile_id
    left join public.year_wrapped_opens opens
      on opens.year = w.year and opens.profile_id = w.profile_id
    where w.year = v_year
  ), '[]'::jsonb));
end;
$function$;

revoke all on function public.record_year_wrapped_open() from public, anon;
revoke all on function public.admin_get_year_wrapped_opens() from public, anon;
alter function public.record_year_wrapped_open() owner to club_scope;
alter function public.admin_get_year_wrapped_opens() owner to club_scope;
grant execute on function public.record_year_wrapped_open() to authenticated, service_role;
grant execute on function public.admin_get_year_wrapped_opens() to authenticated, service_role;

commit;
