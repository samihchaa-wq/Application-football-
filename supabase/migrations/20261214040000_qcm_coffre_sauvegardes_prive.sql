-- URG-03 : coffre PRIVÉ pour les sauvegardes chiffrées (au lieu d'artefacts
-- GitHub publics). Aucun accès applicatif : pas de politique Storage, donc
-- seule la clé de service (workflow de sauvegarde) peut lire ou écrire.
insert into storage.buckets (id, name, public, file_size_limit)
values ('sauvegardes', 'sauvegardes', false, 52428800)
on conflict (id) do update set public = false, file_size_limit = 52428800;
