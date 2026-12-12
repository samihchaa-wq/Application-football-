-- Cérémonie : afficher le vrai prénom (et l'initiale du nom), jamais le surnom.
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
         coalesce(nullif(btrim(p.first_name), ''), nullif(btrim(p.surnom), ''), '')
           || case when coalesce(btrim(p.last_name), '') = '' then ''
                   else ' ' || upper(left(btrim(p.last_name), 1)) || '.' end as name,
         p.photo_url as photo
  from public.profiles p
  where p.club_id = private.current_club_id()
    and p.status = 'active'
    and coalesce(p.is_test_account, false) = false
  order by 2;
$function$;
