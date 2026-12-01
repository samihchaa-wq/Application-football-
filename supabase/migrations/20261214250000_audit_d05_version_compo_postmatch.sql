-- Audit D05 (MC3) : la composition réelle d'après match n'avait pas de
-- contrôle de version. Deux administrateurs qui l'ouvraient ensemble : le
-- second à enregistrer écrasait le premier sans rien voir.
--
-- Même règle que la composition d'avant match : le client envoie la version
-- qu'il a chargée, le serveur refuse (40001) si quelqu'un a enregistré
-- depuis. Paramètre facultatif : un ancien client sans version continue de
-- fonctionner, sans la protection.

drop function if exists public.admin_update_postmatch_composition(uuid, text, jsonb, boolean, text);

create function public.admin_update_postmatch_composition(
  p_match_id uuid,
  p_formation_code text,
  p_entries jsonb,
  p_allow_squad_size_exception boolean default false,
  p_reason text default null,
  p_expected_version integer default null
) returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
begin
  if not private.is_admin() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;
  perform private.lock_match_composition_version(p_match_id, p_expected_version);
  return private.update_postmatch_composition(
    p_match_id, p_formation_code, p_entries, p_allow_squad_size_exception, p_reason
  );
end;
$$;

alter function public.admin_update_postmatch_composition(uuid, text, jsonb, boolean, text, integer) owner to club_scope;
revoke all on function public.admin_update_postmatch_composition(uuid, text, jsonb, boolean, text, integer) from public, anon;
grant execute on function public.admin_update_postmatch_composition(uuid, text, jsonb, boolean, text, integer) to authenticated, service_role;
