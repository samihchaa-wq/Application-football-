-- Un club de plus de 60 comptes ne pouvait enregistrer aucun résultat.
--
-- Au-delà de 60 comptes, les badges ne se recalculent pas pendant
-- l'enregistrement du résultat : le club est inscrit dans une file d'attente,
-- vidée chaque minute. Cette file protège ses lignes, mais personne n'avait le
-- droit d'y écrire : l'inscription était refusée, et tout l'enregistrement du
-- résultat avec elle. La file reçoit les deux règles que portent déjà les
-- autres tables du club : les fonctions de l'application y accèdent, et chacune
-- seulement pour son propre club.

create policy club_scope_access on private.badge_recalc_pending
  for all to club_scope
  using (true)
  with check (true);

create policy club_isolation on private.badge_recalc_pending
  as restrictive for all
  using (club_id = (select private.current_club_id()))
  with check (club_id = (select private.current_club_id()));
