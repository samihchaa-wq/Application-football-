-- Photos AS Grinta illisibles (audit n°69).
--
-- Les fichiers recopiés d'AS Grinta ont été envoyés avec la clé serveur : leur
-- propriétaire (owner_id) est vide. La règle club_files_isolation exige un
-- propriétaire membre du club courant, donc tout compte connecté était refusé.
--
-- Réparation : rattacher chaque fichier sans propriétaire des dossiers de
-- clubs à un profil du club AS Grinta (administrateur d'abord). Aucun fichier
-- supprimé ni déplacé ; un fichier qui a déjà un propriétaire n'est pas touché.
-- La fonction sync-as-grinta fait désormais la même chose à chaque copie.
update storage.objects
   set owner_id = (select id::text from public.profiles
                    where club_id = 'd309a2dd-5060-42e1-9d07-a2153a5f2519'
                    order by (role::text = 'admin') desc, id limit 1)
 where bucket_id in ('profile-photos', 'badge-images')
   and owner_id is null
   and exists (select 1 from public.profiles
                where club_id = 'd309a2dd-5060-42e1-9d07-a2153a5f2519');
