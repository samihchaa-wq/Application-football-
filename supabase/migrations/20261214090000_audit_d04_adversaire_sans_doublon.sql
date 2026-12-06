-- D04 : « get_or_create_opponent » créait toujours un nouvel adversaire,
-- même si le club en avait déjà un du même nom (2 saisies = 2 « Les Aigles »,
-- statistiques scindées). Elle cherche maintenant d'abord, sans tenir compte
-- des majuscules ni des espaces autour, dans le club courant.
-- Les doublons déjà présents ne sont PAS fusionnés ici : fusion et index
-- d'unicité feront l'objet d'une migration séparée, après relecture des cas.

create or replace function public.get_or_create_opponent(p_name text)
returns uuid
language plpgsql
security definer
set search_path to ''
as $$
declare
  normalized_name text := btrim(coalesce(p_name, ''));
  opponent_id uuid;
begin
  if not public.is_match_staff() then
    raise exception 'Staff role required';
  end if;

  if length(normalized_name) < 2 then
    raise exception 'Opponent name must contain at least 2 characters';
  end if;

  select o.id
    into opponent_id
  from public.opponents o
  where o.club_id = private.current_club_id()
    and lower(btrim(o.name)) = lower(normalized_name)
  order by o.created_at, o.id
  limit 1;

  if opponent_id is not null then
    return opponent_id;
  end if;

  insert into public.opponents(name)
  values (normalized_name)
  returning id into opponent_id;

  return opponent_id;
end;
$$;

revoke all on function public.get_or_create_opponent(text) from public;
grant execute on function public.get_or_create_opponent(text) to authenticated, service_role;
