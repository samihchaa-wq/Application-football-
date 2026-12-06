# RGPD : ré-effacer après une restauration de sauvegarde

Une restauration remet en vie les comptes supprimés depuis la sauvegarde. La
politique promet qu'ils sont « effacés de nouveau tout de suite » : voici comment.

## Principe

La table `private.terms_acceptance_proof` garde, pour chaque compte supprimé,
l'empreinte sha-256 de son identifiant (`user_hash`) et la date de suppression
(`account_deleted_at`), 5 ans. Elle sert aussi de liste des effacements.

## Procédure

1. Avant de remplacer la base abîmée (si elle répond encore), exporter la liste :
   `select user_hash from private.terms_acceptance_proof where account_deleted_at is not null;`
   La garder dans un fichier privé (empreintes seulement, aucun nom).
2. Restaurer (voir `docs/GUIDE_EXPLOITATION.md`).
3. Sur la base restaurée, charger la liste dans une table temporaire
   `deleted_hashes(user_hash text)`.
4. Voir qui revient : `select id from auth.users where private.terms_proof_hash(id) in (select user_hash from deleted_hashes);`
5. Pour chacun, refaire la suppression normale : fonction `manage-user`
   (action `delete-self` ou suppression par un admin), pour garder le même
   résultat que l'originale (« Ancien joueur », photo effacée, etc.).
6. Vérifier : la requête de l'étape 4 ne renvoie plus rien. Noter la date et le
   nombre de comptes traités dans le journal d'exploitation.

## Limite

Si l'ancienne base est perdue (étape 1 impossible), la liste est perdue aussi :
les suppressions faites après la sauvegarde sont à refaire d'après les demandes
reçues (e-mails, tickets). Garder ces demandes au moins jusqu'à la sauvegarde
suivante.
