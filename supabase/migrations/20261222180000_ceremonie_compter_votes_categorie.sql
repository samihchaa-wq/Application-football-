-- Nombre de votes déjà donnés dans une catégorie du Ballon d'or : sert à prévenir
-- l'administrateur avant la suppression de la catégorie. Seul le total est
-- renvoyé, les votes restent secrets.
begin;

create or replace function public.admin_count_year_ceremony_category_votes(p_key text)
 returns integer
 language plpgsql
 stable
 security definer
 set search_path to ''
as $function$
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  return (select count(*)::integer from public.year_ceremony_votes v where v.category = p_key);
end;
$function$;

revoke all on function public.admin_count_year_ceremony_category_votes(text) from public, anon;
alter function public.admin_count_year_ceremony_category_votes(text) owner to club_scope;
grant execute on function public.admin_count_year_ceremony_category_votes(text) to authenticated, service_role;

commit;
