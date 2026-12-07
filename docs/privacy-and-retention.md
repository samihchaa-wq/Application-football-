# Données personnelles et conservation

Ce document décrit le comportement technique actuel de l’application. Il ne remplace pas les obligations juridiques du club (responsable du traitement) ni de l’éditeur (sous-traitant) : voir `docs/legal/README.md`.

## Données rattachées à un compte

L’application peut conserver :

- identité affichée, identifiant, surnom et photo facultative ;
- rôle, statut et préférences de notification ;
- pronostics de matchs ;
- badges et sélections mises en avant ;
- liens avec les effectifs et les feuilles de match ;
- abonnements Web Push et journaux techniques de livraison ;
- historique des notifications reçues (titre, texte, écran ouvert, date d’envoi et de lecture), conservé 90 jours ;
- bulletins Homme du match, isolés des lectures client et administrateur ordinaires ;
- indisponibilités déclarées, avec leur période et leur raison en texte libre.

Les mots de passe ne sont pas stockés dans les tables applicatives. L’authentification est gérée par Supabase Auth.

## Consultation, correction et demandes personnelles

Depuis son profil (section « Mes données »), chaque membre peut télécharger ses données (`public.export_my_data()`, fichier JSON sans les secrets de notification) et supprimer son compte (fonction `manage-user`).

Pour une correction ou une anonymisation des faits sportifs historiques, le membre s’adresse à un administrateur du club ou à l’éditeur. Une demande doit être traitée en vérifiant séparément les données de compte et les faits sportifs historiques.

## Suppression d’un compte

La suppression administrative retire le compte de connexion et les données directement liées selon les contraintes réellement configurées, notamment les éléments personnels qui peuvent être supprimés par cascade.

Les faits sportifs déjà validés peuvent rester dans l’historique du club afin de préserver les feuilles de match et les statistiques. Lorsqu’un lien vers un compte est configuré en `ON DELETE SET NULL`, le fait sportif peut subsister sans compte associé.

Les noms présents dans les effectifs, invités ou imports historiques ne sont pas automatiquement anonymisés par la seule suppression du compte. Une demande d’anonymisation complète doit donc être traitée séparément et vérifiée sur les statistiques et feuilles de match.

## Effacement d'un club impayé (3 ans)

Un club suspendu pour impayé depuis 3 ans est effacé automatiquement
(`private.purge_expired_clubs`), testé dans
`supabase/tests/database/audit_l10_effacement_club.test.sql`.

Avertissement : les administrateurs reçoivent un e-mail 30 jours avant
(`private.send_club_purge_warnings`, tâche quotidienne, action `club-purge-warning`
de `account-email`). Sans adresse d'administrateur, une alerte « À faire » prévient l'éditeur.

| Donnée | Sort |
|---|---|
| Club, effectif, matchs, pronostics, notifications, réglages | supprimés |
| Comptes de connexion des membres (sauf l'éditeur) | supprimés |
| Photos et badges des membres (stockage) | lignes supprimées avec les comptes |
| Factures et avoirs | conservés 10 ans (obligation comptable), sans lien vers le club |
| Export des données (« Mes données ») | impossible après l'effacement : le club doit exporter avant (parcours « Exporter les données du club ») |
| Sauvegardes | les données effacées disparaissent des sauvegardes à leur expiration |

Limite connue : la suppression des lignes de stockage retire l'accès aux
fichiers ; les fichiers eux-mêmes sont ramassés par Supabase Storage. Un
contrôle périodique des fichiers orphelins reste prévu (voir plus haut).

## Photos

Les photos sont facultatives. Les uploads applicatifs sont limités à 5 Mo et aux formats JPEG, PNG ou WebP par les contrôles Storage concernés.

Lors d’un remplacement ou d’une suppression, le nettoyage des anciens objets doit rester cohérent avec la donnée métier. Un contrôle des objets orphelins doit précéder toute suppression en masse dans Storage.

## Notifications

La désinscription retire l’abonnement du navigateur concerné. La suppression d’un compte doit également supprimer ou rendre inexploitables les abonnements qui lui sont rattachés selon les contraintes courantes.

L’historique des notifications garde, pour chaque joueur, le texte de chaque notification envoyée par le club, même si aucun téléphone ne l’a affichée. Il est conservé 90 jours : au-delà, une ligne n’est plus jamais rendue et elle est supprimée au fil des envois suivants. Le joueur peut supprimer une ligne lui-même ; la suppression vaut pour tous ses appareils. La suppression du compte efface tout son historique (cascade sur le profil). Les notifications d’essai n’y sont jamais rangées.

Les journaux de livraison ne doivent jamais contenir les secrets Web Push du navigateur. Ils ne doivent conserver que les informations techniques nécessaires au diagnostic et à l’idempotence prévues par le schéma actuel.

## Indisponibilités déclarées

La raison d’une indisponibilité est saisie librement par le joueur. Elle peut
donc contenir un motif personnel, y compris de santé : elle doit rester traitée
comme une donnée sensible.

- la table n’est lisible ni par `anon` ni directement par les clients
  `authenticated` ;
- un joueur ne lit que ses propres périodes ;
- seuls les administrateurs lisent l’ensemble, et uniquement en lecture ;
- la raison n’apparaît jamais dans le tableau des disponibilités d’un match ni
  pour les autres joueurs ;
- pendant une période active, la raison est recopiée dans le commentaire privé
  de la participation au match concerné, qui suit le même régime d’accès ;
- la suppression d’un compte supprime ses périodes par cascade.

## Homme du match

La table des bulletins n’est directement lisible ni par `anon` ni par les clients `authenticated`. Les résultats exposés à l’application sont agrégés sans rendre l’identité des votants consultable.

## Contrôles périodiques

- vérifier qu’aucune vue ou RPC client n’expose l’identité d’un votant ;
- vérifier qu’aucune lecture client n’expose la raison d’une indisponibilité en dehors de son auteur et des administrateurs ;
- vérifier l’absence de secrets Push dans les journaux ;
- tester les parcours de suppression sur un environnement isolé avant toute modification sensible ;
- contrôler les fichiers photo orphelins ;
- revoir les durées de conservation avec le responsable du club ;
- consigner les demandes de consultation, correction, suppression ou anonymisation selon le processus du club.

## Sauvegardes et sous-traitants (audit RGPD RG3, RG4)

- Rétention réelle (`tool/qa/backup_retention.py`) : les 7 plus récentes, 4 par
  semaine, 3 par mois. Une donnée effacée peut rester dans une sauvegarde environ
  4 mois au plus ; la politique le dit ainsi.
- Restauration : elle ramène les comptes supprimés depuis. Procédure de
  ré-effacement : `docs/RGPD_RESTAURATION_REEFFACEMENT.md`.
- GitHub ne garde pas l'archive : il exécute la sauvegarde (le fichier chiffré
  part dans le coffre Supabase et dans la copie externe).
- Copie externe : secrets `OFFSITE_S3_*` (compatible S3, `AWS_DEFAULT_REGION=auto`
  évoque Cloudflare R2). **Le fournisseur réel n'est écrit nulle part dans le
  dépôt.** Le texte public dit « un hébergeur de stockage externe » : à remplacer
  par son nom dès qu'il est confirmé (politique et accord club, avec préavis de
  30 jours aux clubs pour l'accord).
- Factures et avoirs : 10 ans (obligation comptable), indiqué dans la politique.
- Pixel d'ouverture e-mail : l'envoi demande `contactPixelTrackingConsent: false`
  à Brevo ; le texte dit donc « aucune ouverture rattachée à toi, comptage global
  seulement ».
