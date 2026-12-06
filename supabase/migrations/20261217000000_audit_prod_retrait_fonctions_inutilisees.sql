-- Audit prod du 06/12/2026 : retire le droit d'exécution aux comptes connectés
-- pour les fonctions que l'appli n'appelle plus (ou n'a jamais appelées) et
-- dont aucune règle de sécurité, vue, valeur par défaut ni autre fonction
-- exécutée par le compte connecté ne dépend.
--
-- Rien n'est supprimé : les fonctions restent utilisables par le service
-- interne (service_role) et par leur propriétaire, comme pour la migration
-- 20261125000000. Les tests qui s'en servent comme outil de préparation
-- redonnent le droit dans leur propre transaction (annulée à la fin).
--

-- l'éditeur SQL avec le rôle propriétaire (docs/exploitation.md).

do $$
declare
  r record;
begin
  for r in
    select p.oid::regprocedure as sig
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where p.prokind = 'f'
      and (n.nspname, p.proname) in (
        -- API publique : ancienne entrée plus appelée par l'appli
        ('public', 'get_match_live_timeline'),
        -- API publique : outils éditeur lancés en SQL, pas par l'appli
        ('public', 'platform_list_clubs'),
        ('public', 'platform_update_club'),
        ('public', 'platform_record_offline_payment'),
        -- Aides internes sans aucun appelant côté compte connecté
        ('private', 'club_rule_catalogue'),
        ('private', 'club_module_keys'),
        ('private', 'is_club_bucket'),
        ('private', 'is_platform_operator'),
        ('private', 'jwt'),
        ('private', 'role')
      )
  loop
    execute format('revoke all on function %s from public, anon, authenticated', r.sig);
  end loop;
end
$$;
