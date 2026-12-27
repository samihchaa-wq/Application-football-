# Petit Filet · Dernier contrôle de la refonte #660

**27 décembre 2026 · [Lire la dernière revue de la PR #660](revue-27-decembre.md) avant toute fusion.** Sept points ouverts, dont les anciens réglages encore actifs. La revue ci-dessous est antérieure.

**État du 26 décembre 2026. Brouillon, sans publication.** Les quatre lots sont intégrés dans [#660](https://github.com/samihchaa-wq/Application-football-/pull/660), branche `codex/integration-refonte-a-b-c-d`. La #659 y est déjà incluse. Ne pas fusionner séparément les maquettes ou les PR temporaires. La version applicative examinée est `efa452e9b5bd76e2bb9f29526e3e8a26cb76830e`, comparée à `main` sur `4ae202843d225e6e8ae13a37a3a6127e929aa342`. Relever les deux versions actuelles avant de conclure.

**Objectif de Samih** — Reproduire les maquettes validées écran par écran et conserver les actions et les données de Petit Filet. Les choix explicitement supprimés de l'administration sont volontaires. Les contrôles automatisés ne garantissent pas la fidélité visuelle. Ne pas annoncer 100 % ni considérer la PR prête tant qu'il existe des points sans preuve.

## Reprendre directement

1. Lire [les règles du dépôt](../../../AGENTS.md), [le relais](../../HANDOFF.md) et les lots [A](../lots/A.md), [B](../lots/B.md), [C](../lots/C.md) et [D](../lots/D.md). Consulter la [correspondance entre écrans, code et essais](../LISEZ-MOI.md). Les validations de conception portent sur les maquettes. La transposition Flutter doit être contrôlée séparément.
2. Ouvrir le [registre des situations](situations.md). Dans chaque rubrique, commencer par **À produire**, puis revoir les cadrages partiels et les différences signalées. Le fichier privé `Petit-Filet-revue.html` du 26 décembre contient les 339 références, les 355 états Flutter dont 119 repris lors du dernier contrôle et les images 3D avant/après. Le registre est utilisable sans ce fichier.
3. Rejouer le même scénario avec le même rôle et les mêmes données fictives dans la maquette, la refonte et l’ancienne interface. Contrôler les différences avec `main` également, car les deux modes peuvent partager un composant modifié. Examiner à taille réelle les alignements, polices, couleurs, icônes, photos, marges, zones tactiles, retours, défilements et transitions. Ignorer uniquement le sélecteur de démonstration de la maquette.
4. Pour chaque anomalie, noter scénario, taille, rôle, résultat attendu, résultat obtenu, preuve avant/après et test de non-régression. Distinguer une différence de données d’un écart d’affichage ou d’une action perdue. Corriger puis refaire le parcours jusqu'à la valeur relue après enregistrement. Demander un QCM court à Samih si une décision produit est nécessaire.

## Priorités encore ouvertes

- **Accueil.** La dernière notification et la carte personnalisable ont disparu de cet écran. La cloche ouvre l’historique, le trophée l’armoire, la fiche joueur ses derniers résultats. Vérifier l'accès et les droits en situation. Les records de Stats → Équipe ne restituent pas les deux compteurs de la série en cours (victoires et invincibilité) de `teamStreaks` dans `home_zone.dart`. Tester une série en cours différente du record et faire arbitrer son emplacement. La transition terrain → match est présente, mais l’adresse ne voyage pas mot par mot.
- **Badges.** Les quatre badges « jours sur l’appli » restent à arbitrer car ils pourraient apparaître dans les clubs restés sur l'ancien design. Ne pas les activer implicitement. Vérifier les icônes, le catalogue, les paliers et la conservation des badges acquis.
- **Téléphone.** Tester 393 × 852, 390 points puis 320 points à 160 % de texte et une hauteur de 667. Vérifier l’écart de buts à 200 %, les noms longs, le clavier et le banc du Live sous le terrain (chevauchement possible). Tester les glissements, le partage vidéo, la réduction des animations, le retour arrière et la reconnexion sur téléphone.
- **Données.** Contrôler dans un environnement d'essai les droits joueur, coach et admin, un profil sans avatar puis avec avatar, les valeurs héritées du club et le retour dans un club au design désactivé. Aucune écriture ni migration en production pour cette revue.

## Décisions à conserver et vérifications métier

- [Réglages du club](../ecrans/reglages-club/decisions.md) — **57 choix supprimés, 13 conservés**, aucun menu avancé de récupération. Le catalogue complet est testé dans `test/architecture/nouveau_design/reglages_club_test.dart`. Les préférences individuelles sont distinctes. Les anciennes valeurs restent en base. Vérifier chaque règle fixe côté interface et serveur, notamment météo, cotes, statistiques, remplacements et notifications. Supprimer un choix ne doit pas supprimer le service correspondant.
- **Création et modification** — pas de cinq minutes, conservation d’une heure déjà saisie hors grille, maillot inchangé en passant de domicile à extérieur ou inversement. Modifier les convoqués du match et la saison de l’événement dans le formulaire. Enregistrer et rouvrir.
- **Match complet** — créer, répondre depuis la cloche et le calendrier, remplir les places puis promouvoir un joueur en attente, composer et publier, attribuer le gardien, gérer les deux équipes, piloter le Live, changer un joueur, saisir puis corriger le score, voter et contrôler statistiques et pronostics. Vérifier le sens du score à l’extérieur. L’animation du score ne joue qu’à la première validation réussie.
- **Autres parcours** — inscription et code expiré, récupération du compte, changement de club, invitations, absences, notifications, licences, dépenses, bilan et fin de saison. Pour factures, avoirs, remboursements et rôles du gestionnaire, utiliser des données d'essai sans transaction ni envoi réel.
- **Brésilienne** — conserver le modèle du personnage. 11 réceptions, 17 gestes sur place, 17 renvois. Le niveau est un maximum, y compris une touche au niveau 5. Talonnade derrière le joueur sans demi-tour. Regarder les contacts, l’appui, la chute et le relevé au ralenti. Tester WebGL 2 **et** le secours 2D. Le second est plus simple et ne valide pas les personnages 3D. Sur appareil sans 3D, vérifier le mode effectif avant de juger les gestes.

## Preuves et reproduction

Sur `efa452e`, les 8 contrôles sont verts. [Flutter](https://github.com/samihchaa-wq/Application-football-/actions/runs/51955690872) a validé 2 549 tests, 78,22 % de lignes couvertes et 1 531 716 octets compressés sur 1 700 000 autorisés. [Base isolée](https://github.com/samihchaa-wq/Application-football-/actions/runs/51955690863) a validé 3 820 tests dans 287 fichiers. [Reprise des captures](https://github.com/samihchaa-wq/Application-football-/actions/runs/51955118158) et [contrôle 3D Chromium](https://github.com/samihchaa-wq/Application-football-/actions/runs/51955870745) sur données fictives. Les pièces jointes GitHub peuvent expirer.

Depuis la racine, avec les dépendances disponibles, dans une copie de travail propre, exécuter les vérifications utiles et réutiliser les résultats existants si le code est inchangé.

```bash
node docs/refonte/sources/1-accueil/essais/bresilienne.cjs
node docs/refonte/sources/1-accueil/essais/mouvement.cjs
flutter test test/core/nuit/fiche_mouvement_test.dart test/architecture/nouveau_design/reglages_club_test.dart test/architecture/nouveau_design/profil_test.dart
```

Les deux essais Node couvrent 25 000 séquences, 537 passes simulées et 20 390 poses bilatérales échantillonnées à 120 Hz. Ils testent une sélection de contacts. Pour les captures, lire [la préparation](../avant/preparer.sh), utiliser une copie temporaire neuve et reprendre les scénarios manquants dans les tests photo. Un nouvel état n’est pas créé par le simple fait de relancer les mêmes tests.

```bash
set -eu
dossier=$(mktemp -d)
COPIE="$dossier/appli" bash docs/refonte/avant/preparer.sh
for mode in 0 1; do
  mkdir -p "$dossier/flutter-$mode"
  (cd "$dossier/appli" && NOUVEAU=$mode LARGEUR=390 SORTIE="$dossier/flutter-$mode" flutter test --no-pub test/photos)
done
```

## Décision de fusion

- [ ] Justifier chaque écart restant avec capture et décision. Aucun parcours perdu ou cas bloquant non résolu. Montrer les changements visibles à Samih.
- [ ] Vérifier la tête de #660 et `main`, la fusion possible, les tests réellement exécutés sur le dernier commit et l’absence de publication concurrente.
- [ ] Vérifier en lecture seule l’ordre des migrations de l’interrupteur par club puis des avatars et le plan de retour. Garder la refonte désactivée par défaut. Prévoir le premier essai sur le club de démonstration.
- [ ] Obtenir le « oui » explicite de Samih pour la fusion de cette version. La fusion dans `main` déclenche la publication et les migrations. Après autorisation, suivre ces contrôles jusqu’au bout et vérifier la version en ligne.

## Couverture de la comparaison

| Rubrique | Maquettes | Rapprochées | Avec ancien écran | À produire |
|---|---:|---:|---:|---:|
| [Accueil](situations.md#1-revue) | 22 | 1 | 1 | 21 |
| [Fiche du match](situations.md#2-revue) | 14 | 9 | 9 | 5 |
| [Live](situations.md#3-revue) | 13 | 12 | 11 | 1 |
| [Compte rendu](situations.md#4-revue) | 14 | 9 | 6 | 5 |
| [Composition](situations.md#5-revue) | 14 | 12 | 11 | 2 |
| [Abonnement](situations.md#abonnement-revue) | 14 | 3 | 3 | 11 |
| [Création et attribution des badges](situations.md#badges-admin-revue) | 6 | 5 | 5 | 1 |
| [Calendrier](situations.md#calendrier-revue) | 11 | 6 | 6 | 5 |
| [Club et conditions](situations.md#club-conditions-revue) | 16 | 10 | 7 | 6 |
| [Connexion et inscription](situations.md#connexion-revue) | 23 | 21 | 17 | 2 |
| [Effectif et invitations](situations.md#effectif-revue) | 16 | 11 | 11 | 5 |
| [Espace gestionnaire](situations.md#gestionnaire-revue) | 15 | 9 | 9 | 6 |
| [Identité et maillots](situations.md#identite-maillots-revue) | 6 | 2 | 2 | 4 |
| [Indisponibilités et erreurs](situations.md#indisponibilites-erreurs-revue) | 14 | 13 | 13 | 1 |
| [Fiche joueur et armoire](situations.md#joueur-badges-revue) | 10 | 6 | 6 | 4 |
| [Licences et dépenses](situations.md#licences-revue) | 7 | 2 | 2 | 5 |
| [Création et modification des matchs](situations.md#matchs-revue) | 15 | 15 | 9 | 0 |
| [Envoi de notifications](situations.md#notifier-revue) | 4 | 2 | 2 | 2 |
| [Paramètres et notifications](situations.md#parametres-notifications-revue) | 9 | 8 | 8 | 1 |
| [Profil et avatar](situations.md#profil-revue) | 12 | 4 | 3 | 8 |
| [Pronostics et votes](situations.md#pronos-vote-revue) | 15 | 9 | 8 | 6 |
| [Bilan et Ballon d’or](situations.md#recap-revue) | 41 | 27 | 27 | 14 |
| [Réglages du club](situations.md#reglages-club-revue) | 8 | 4 | 3 | 4 |
| [Préférences de notification](situations.md#reglages-notifications-revue) | 7 | 4 | 4 | 3 |
| [Saison](situations.md#saison-revue) | 7 | 3 | 3 | 4 |
| [Statistiques](situations.md#statistiques-revue) | 6 | 5 | 5 | 1 |
| **Total** | **339** | **212** | **191** | **127** |
