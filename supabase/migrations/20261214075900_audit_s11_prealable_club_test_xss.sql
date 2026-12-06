-- Préalable à S11 : un club de test de l'audit (nom avec balises) bloquait la
-- mise à jour de tous les clubs, car la règle « pas de < ni > » (migration
-- 20261214060000) est revérifiée à chaque modification de ligne. On le
-- renomme avant la migration S11. Sans effet si aucun club n'est concerné.
update public.clubs
set name = 'Club de test (à supprimer)'
where name ~ '[<>]';

update public.clubs
set short_name = 'TEST'
where short_name ~ '[<>]';
