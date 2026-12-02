-- Audit #19 et #67.
-- 1) Retire l'accès « compte connecté » aux 3 dernières anciennes versions
--    de fonctions que l'appli n'appelle plus (verrouillé par
--    test/architecture/retired_rpc_versions_test.dart). Rien n'est supprimé.
--    Retour arrière : grant execute on function … to authenticated;
-- 2) Fixe le chemin de recherche de grinta_sync.ping (alerte Supabase).
-- Signatures explicites : échec en bloc si l'une n'existe pas.

revoke execute on function public.admin_save_internal_composition_v2(uuid,text,text,text,text,jsonb) from authenticated;
revoke execute on function public.admin_update_match_complete_v2(uuid,uuid,uuid,date,time without time zone,text,text,numeric,numeric,numeric,timestamp with time zone,integer,text,boolean,text,text,timestamp with time zone) from authenticated;
revoke execute on function public.update_internal_match_v2(uuid,uuid,date,time without time zone,text,timestamp with time zone,timestamp with time zone) from authenticated;

-- grinta_sync n'existe qu'en production (reste de l'ancien projet) : on
-- n'agit que si la fonction est là.
do $$
begin
  if to_regprocedure('grinta_sync.ping()') is not null then
    alter function grinta_sync.ping() set search_path = '';
  end if;
end $$;
