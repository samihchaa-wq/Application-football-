# Exercice M09 depuis une copie externe

L’exercice manuel vérifie une copie chiffrée hors du projet commercial sans
lire le coffre Supabase ni interroger les points de version du projet.
Le planning hebdomadaire continue à tester le coffre privé.

## Avant une panne

1. Vérifier dans le bilan de **Production backup** que la copie indépendante
   a été envoyée et relue. Conserver le numéro de cette exécution de sauvegarde
   (dans son URL GitHub Actions) avec la date de la copie.
2. Conserver aussi les versions Auth et Storage en service, au format
   `vX.Y.Z`, relevées par l’étape de lecture des versions de M09 sur le coffre
   privé. Les vérifier à nouveau après une mise à jour des services.
3. Dans les secrets Actions, conserver la destination HTTPS et le compartiment
   de la sauvegarde (`OFFSITE_S3_ENDPOINT` et `OFFSITE_S3_BUCKET`). Prévoir
   une clé de lecture distincte (`OFFSITE_RESTORE_KEY_ID` et
   `OFFSITE_RESTORE_SECRET`) limitée à la lecture des archives et de leurs
   empreintes sous `backups/`. Aucun droit de liste, de suppression ou
   d’écriture n’est nécessaire à l’exercice. La phrase `BACKUP_PASSPHRASE`
   déjà utilisée par M09 doit rester disponible indépendamment du projet.
   Ne jamais saisir de secret dans les paramètres de lancement.

## Vérification manuelle après fusion

Dans Actions, lancer **M09** sur `main`. Choisir `offsite`, indiquer le numéro
de sauvegarde et les deux versions. La source privée reste le choix par défaut.
En mode externe, toute erreur arrête l’exercice sans basculer sur le coffre
privé. Le téléchargement est limité à l’archive indiquée et à son empreinte.

Vérifier dans le bilan la source `offsite`, le numéro attendu, la date de dépôt,
les comparaisons de tables et de fichiers et le résultat des connexions de
contrôle. Conserver le lien de l’exécution et la durée totale, téléchargement
inclus. La date de dépôt peut différer de la date des données.

Cet exercice utilise une pile jetable isolée. Il ne remet pas en service
l’application, les fonctions, le domaine, la configuration Auth hébergée ni les
secrets hors base. Il ne vérifie pas le rejeu des suppressions intervenues
depuis la copie. Ces contrôles restent nécessaires avant toute reprise réelle.
