-- Cérémonie : n'importe quel membre actif du club peut être nominé (coach
-- compris), choisi à la main par l'admin. Plus de sélection par statistiques.

create or replace function private.year_ceremony_candidates(
  p_year integer, p_category text
)
 returns table(profile_id uuid, name text, photo text)
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  select p.id,
         coalesce(nullif(btrim(p.surnom), ''), p.first_name, '')
           || case when coalesce(btrim(p.last_name), '') = '' then ''
                   else ' ' || upper(left(btrim(p.last_name), 1)) || '.' end as name,
         p.photo_url as photo
  from public.profiles p
  where p.club_id = private.current_club_id()
    and p.status = 'active'
    and coalesce(p.is_test_account, false) = false
  order by 2;
$function$;

create or replace function private.year_ceremony_nominees(
  p_year integer, p_category text
)
 returns table(profile_id uuid, name text, photo text, stats jsonb, rk integer)
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  select cand.profile_id, cand.name, cand.photo, '[]'::jsonb,
         (row_number() over (order by cand.name))::integer
  from private.year_ceremony_candidates(p_year, p_category) cand
  where cand.profile_id in (
    select n.profile_id from public.year_ceremony_nominees n
    where n.year = p_year and n.category = p_category
  )
  order by 5;
$function$;
