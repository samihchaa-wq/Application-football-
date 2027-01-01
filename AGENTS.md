> **Dépôt commercial : `samihchaa-wq/Application-football-`.** Copie historique
> d'AS Grinta, mais infrastructure **distincte**, jamais reliée au dépôt, à la
> base ni au site de l'application originale.
>
> **Projet Supabase commercial unique : `jvxkhgdopslctpcjrhzw`**, accessible
> uniquement en lecture sans accord explicite pour des écritures, migrations,
> comptes, secrets ou déclenchements distants. Ne jamais toucher à AS Grinta ni
> Carte soirée. Ne jamais créer de coûts ni déployer sans accord.
>
> Certains workflows commerciaux sont actifs dans `.github/workflows/`.
> La présence d'un workflow vert n'est pas une preuve de test réellement exécuté.
> Lire `docs/HANDOFF.md` sur `main`, puis `docs/regles-techniques.md` avant de
> toucher au code. Les documents peuvent être périmés : vérifier les faits sur GitHub et Supabase commercial en lecture seule.
>
> Le contrat technique et métier ci-dessous provient de l'application
> historique : il sert de référence fonctionnelle **à vérifier**, pas de
> preuve d'un déploiement commercial ni d'autorisation d'accéder à l'original.

# Règles de Samih (propriétaire) — à lire en premier, valables pour TOUS les agents

Ces règles viennent des décisions de Samih. Elles passent avant toute
supposition. Elles ont été écrites le 16/12/2026 depuis la mémoire du projet ;
chaque règle est datée. **Au moindre doute sur une règle (ou si le code la
contredit), ne pas deviner : poser la question à Samih** (groupée, courte, en
français, sans jargon, avec une réponse proposée), puis noter la réponse ici.

## Façon de travailler avec Samih
- Il n'est pas développeur. Français, très concis (style « caveman » : voir
  `CLAUDE.md` et `.claude/skills/caveman/SKILL.md`), réponse d'abord, problème
  et effet pour l'utilisateur avant la solution, pas de jargon.
- Dire clairement ce qui est vérifié, ce qui ne l'est pas, et ce qui reste à
  faire (par lui ou par l'agent).
- **Aperçu visuel avant toute fusion** (11/12) : captures avant/après de chaque
  changement visible, un commit par changement visuel. Il vote ensuite
  (garder l'original / correctif / autre).
- **Référence produit** : l'ancienne appli AS Grinta a été supprimée le
  28/12/2026. En cas de doute sur un comportement : `docs/regles-metier.md`,
  l'historique Git, puis Samih.
- Une seule vérité par fait : ne pas dupliquer ces règles ailleurs ; corriger
  ce fichier si une règle change.

## Fusions, CI et mise en ligne
- Budget GitHub Actions à 0 (06/12) : limiter la CI, ne rien relancer pour rien.
- **Jamais de fusion automatique** (16/12) : même tests verts, fusionner une PR
  seulement après le « oui » de Samih. Tests verts, migrations dans l'ordre.
  Une fois qu'il a dit oui, la publication automatique applique les migrations
  en prod sans nouvelle demande. Chaque fusion sur `main` met en ligne (workflow
  `auto_release_commercial`) : **ne jamais fusionner pendant qu'une publication
  tourne** (elle s'annule), attendre sa fin.
- Un seul compte Claude ne voit pas l'autre : relire l'état réel du dépôt et de
  la prod avant tout travail, ne pas se fier à un résumé.

## Règles commerciales et de club
- **Aucune règle propre à un club.** Toute règle est commune à tous les clubs ;
  AS Grinta n'a pas de traitement à part dans le code.
- Prix unique : 79 € par club et par an. Pas de parrainage (retiré le 13/12).
- Un seul club de démo en production : « Démo 11 » (`clubs.is_demo`, 22/12).
  Les anciens ont été supprimés ; les bancs de test locaux gardent
  `club_demo.sql`.
- Connexion par **e-mail OU identifiant (pseudo)** (PR 521). Les nouveaux
  comptes se créent par e-mail ; AS Grinta garde ses pseudos.
- AS Grinta est passé à Petit Filet le 19/12/2026. La copie automatique de
  l'ancienne appli est arrêtée et retirée du code (28/12).

## Matchs, pronostics
- **Un seul match par jour et par club** (TA8) : voulu, ne pas lever. Un match
  annulé n'occupe plus la date.
- Points de prono en **×100** = barème AS Grinta, voulu. Ne pas signaler comme
  régression.
- Cotes de prono : plafond d'environ 11, gardé tel quel (12/12). Ne pas
  réaligner sur l'ancien plafond (~25).
- Le coach est visible dans la liste d'attente des deux côtés mais n'est pas
  un joueur de rotation.
- Tout admin peut piloter le Live (voulu).

## Saisons et bilans
- Saison de football : 1er juillet → 30 juin. Elle se termine toute seule après
  sa date de fin (validé 14/12) ; l'admin peut la finir avant.
- Saison archivée = **lecture seule** (licences, dépenses incluses) ; les
  matchs jamais validés sont clôturés (annulés) à l'archivage.
- Bilan de saison visible **30 jours** après l'ouverture de la saison suivante.
- Dépenses de licence propres à chaque saison (27/11).
- Badges « Analyste » (plus de scores exacts, min 2) et « Cerveau » (meilleur
  taux de bons résultats, min 5 pronos) doivent rester atteignables.

## Récap de l'année
- Récap = **année civile** (1er janvier → 31 décembre), pas la saison. Il compte
  tous les matchs (appli + archive historique) sauf les « Match entre nous ».
- Égalités : tous les ex æquo sont gardés, noms joints par « et », phrase
  accordée au pluriel.
- Ouvert tout seul du 20 décembre à 12 h au 31 décembre à 23 h 59, à partir de
  2027 ; « Ouvrir dès maintenant » l'ouvre en dehors de ces dates (01/01).
- Votes de l'année révélés, passes et pronos cachés avant 2027.
- Photo du joueur si elle existe, initiales sinon, partout.
- Onze type : au moins un tiers des matchs de l'année, gardien d'office,
  meilleurs taux de victoire, dispositif choisi parmi les classiques.
- Si un match change après le calcul, le récap se recalcule **automatiquement**
  (16/12). Vérifier que c'est bien le cas dans le code avant de le supposer.

## Cérémonie « Ballon d'or » (codée, en prod depuis le 12/12 ; à garder, 16/12)
- Vote de fin d'année où chaque joueur élit le meilleur de chaque catégorie.
- Désactivée par défaut, aucune catégorie par défaut : l'admin les crée.
- Vote secret, 1 vote par catégorie, pas de vote pour soi, nominés sans stats.
- Un badge par catégorie, remis quand le gagnant a vu sa révélation.
- Réglages en un seul bloc, comme le récap : l'interrupteur, « Catégories et
  nominés », « Vote ». Les nominés se préparent cérémonie coupée (01/01).

## Interface
- Tablette et ordinateur : **une vraie mise en page, choisie selon la place
  disponible, jamais selon le type d'appareil**. Les mesures sont dans
  `NuitPlace` (`lib/core/nuit/nuit_place.dart`), nulle part ailleurs.
  - Fenêtre d'au moins 700 × 500 : menu à gauche, fenêtres au milieu.
  - Au moins 840 pour la page : deux colonnes là où ça sert (match : la fiche à
    gauche, le terrain ou les listes à droite). Contenu limité à 1120.
  - En dessous, téléphone couché compris : la mise en page du téléphone.
  - Mêmes couleurs, textes, tailles et fonctions partout. Rétrécir la fenêtre
    ne perd rien. Tout marche à la souris et au clavier (Tab, Entrée, Échap).
  - Toute modification laisse les photos du téléphone identiques.
- Ne pas retirer de fonction sans accord ; l'ancienne interface d'admin
  d'AS Grinta est la référence.
- **Nouveau design** (27/12) : chaque écran exactement comme sa maquette
  (`docs/refonte`), avec toutes les fonctions, sauf les réglages que Samih a
  retirés. En ligne pour tous les clubs depuis le 28/12 ; l'ancien design
  est retiré du code. Retour en arrière : annuler la fusion et republier.
- **Série du moment** de l'équipe (victoires d'affilée, matchs sans défaite) :
  gardée dans Stats › Équipe, en haut de la bulle « Séries » (27/12).
- Accueil : pas de cercle vert autour de son propre joueur (01/01) ; il reste en
  haut du cercle.
- **Jonglage de l'avatar** (31/12, remplace les règles des 24 et 29/12) : chaque
  passage se découpe en réception, geste, renvoi, et le nombre de jongles les
  compte tous. **Le ballon ne tombe jamais**, à aucun niveau.
  - Niveau 1, au départ : un jongle du pied.
  - Niveau 2, dès 10 jours : jusqu'à 2 jongles.
  - Niveau 3, dès 20 jours : jusqu'à 3, avec cuisse et tête.
  - Niveau 4, dès 50 jours : jusqu'à 4, avec talonnade, tour du monde, aile de
    pigeon, ballon qui rebondit sur le pied posé.
  - Niveau 5, dès 100 jours : jusqu'à 5, avec double tour, tours des deux pieds,
    ballon sur le front. Un tour, même double, compte pour un jongle.
  - Seulement des gestes qui se font vraiment dans une brésilienne (pas de
    ciseau). Le niveau ne se voit ni à un bandeau ni aux chaussures (27/12).
- **Mon avatar** : dans l'onglet Corps, il jongle seul sur la pelouse, à son
  niveau ; les autres onglets gardent le gros plan.
- **Fiche joueur** (01/01) : le visage de l'avatar entre le nom et le badge ;
  sans choix, celui de base. Ce visage est toujours **de face**, ici comme dans
  le Profil, jamais de trois quarts. Dans la brésilienne de l'accueil, un toucher
  affiche le prénom, deux de suite ouvrent la fiche.
- **Un seul personnage** (31/12) : `docs/refonte/sources/avatars` fait celui de
  « Mon avatar », de l'accueil et du Profil. Pleine qualité en grand, version
  légère à vingt. Règles et limites : `docs/refonte/nouveaux-avatars.md`.
- **Badges « jours sur l'appli »** : les quatre se font avec le nouveau
  design, pas plus tard. Celui qui en gagne un reçoit la notification
  « nouveau badge », comme pour les autres (27/12). Le compteur n'est pas
  rétroactif : il part de zéro le jour de la fusion de la refonte, pour tout le
  monde, badges et gestes compris (28/12).
- **Maillot d'un nouveau match** : pas de maillot « à domicile ». Le maillot 1
  du club est choisi d'avance, où que l'on joue ; le coach peut en prendre un
  autre (27/12). Un maillot que le club n'a pas nommé s'appelle « Maillot 1 »,
  plus « Domicile » (27/12, au soir).
- **Réglages enlevés** : dès qu'un club passe au nouveau design, ses anciennes
  valeurs ne comptent plus, la règle fixe s'applique (27/12, au soir).
- **Nom court du club** : plus demandé dans le nouveau design, qui ne
  l'affiche nulle part (27/12, au soir).
- **Badges, armoire et fiche joueur** : cinq par ligne au téléphone, le nom
  seul dessous (ni « Matchs, carrière » ni équivalent). Derniers matchs de la
  fiche joueur : le score en couleur, sans « Gagné / Nul / Perdu » (30/12).
- **Ballon et crampon à côté d'un joueur** : le trait imaginaire qui les sépare
  passe au milieu du joueur, pas en haut de sa photo ; seul, un dessin est au
  milieu. Contour sombre et fin autour du dessin et de son nombre (01/01).
- **Dernières rencontres** (page du match et pronos) : les cinq sur une seule
  ligne, la date en JJ/MM/AA, le score en couleur, sans « Victoire / Nul /
  Défaite » (01/01).
- **Info du match** : rendez-vous, maillot et météo sur une seule ligne, titres
  et contenus centrés. De la météo, seulement l'icône du temps et la
  température (01/01).
- **En-tête d'un match** : date, type de match et heure sur une seule ligne,
  séparés par un trait très fin, tous de la même taille ; « Champ. » au lieu de
  « Championnat » (01/01).
- **Prono** : ni « Prono enregistré » (le bandeau dit déjà « Enregistré »), ni
  « Tu peux le changer jusqu'à… ». Tout tient sans défiler (01/01).
- **Pas de nouveauté pour l'instant** : réponse aux événements, coupe, cartons
  et entraînements proposés le 27/12 au soir, non retenus. Ne pas les faire
  sans une nouvelle demande.

## Données et sécurité
- Aucune écriture sur la base, les secrets ou les comptes d'AS Grinta
  d'origine ni sur Carte soirée.
- Un compte sans connexion pendant 2 ans est effacé ; un club suspendu pour
  impayé est effacé après 3 ans (avec avertissement).
- Date de naissance supprimée : aucun usage.

---

# Application football — instructions obligatoires pour les agents

## Source de vérité (version commerciale)

Pour toute conclusion sur la version commerciale :

1. vérifier le code de la branche cible et son chemin d'exécution effectif ;
2. examiner les schémas et objets de la **base commerciale** en lecture seule ;
3. obtenir des preuves dans les tests CI et, si autorisé, dans un environnement de test isolé ;
4. distinguer explicitement « implémenté », « testé en CI », « testé en conditions réelles » et « déployé ».

Une validation de l'application originale **ne vaut pas validation commerciale**.

Ne jamais conclure qu’une fonctionnalité existe simplement parce que son code est présent dans le dépôt.

Les migrations dans `supabase/migrations/` sont un historique immuable. Une migration appliquée ne doit jamais être modifiée, renommée ou supprimée, même si son comportement a depuis été remplacé.

**L’historique des fichiers GitHub et le registre de migrations Supabase ne sont pas historiquement 1:1.** Ne jamais tenter de les réaligner pendant un simple nettoyage en supprimant, renommant, rejouant ou marquant arbitrairement d’anciennes migrations. Avant tout déploiement SQL, inspecter l’état distant et traiter tout écart comme un sujet dédié.

La documentation explique le contrat attendu mais ne remplace jamais une vérification de production. Les documents courants de référence sont listés dans `README.md`.

## Contrat fonctionnel historique à préserver après vérification

- Rôles actifs : `pronostiqueur` et `admin`. L’ancien rôle `moderateur` n’existe plus.
- Le module `sports_management` est en production.
- Le module **Live** est actuel et utilisé : sessions, chronomètre, événements, remplacements et validation du récapitulatif font partie du produit.
- Un match entre dans « Prochain match » à **J-6 à 12 h**, heure Europe/Paris.
- Les disponibilités ouvrent à **J-6 à 12 h** par défaut ; un admin peut les ouvrir plus tôt ou plus tard.
- Effectif, Composition et Prono s'ouvrent à **J-6 à 12 h**, ou dès l'ouverture des disponibilités si elle est plus tôt.
- Les pronostics ferment à **T-15**.
- Le Live ouvre à **T-15**.
- Effectif et Composition sont gelés à **T-15**.
- Un match Live doit être validé avant son passage normal en match passé.
- Le vote Homme du match ouvre après la validation du compte rendu et ferme **24 heures plus tard** (durée réglable par le club).
- Un joueur ajouté tardivement au Live est ajouté directement sur le banc.
- Le réglage utilisateur HDM couvre l’ouverture du vote **et** son résultat.
- Le portefeuille / multiplicateur **×2 a été retiré du produit actuel**. Des migrations ou signatures de compatibilité peuvent encore en garder la trace.

Les valeurs opérationnelles comme les feature flags, le coupe-circuit des notifications, les crons ou les déploiements Edge peuvent changer : toujours les lire en production avant d’en conclure l’état.

## Classification de nettoyage

- **A — actuel et utilisé** : ne pas toucher ;
- **B — historique nécessaire** : conserver ;
- **C — code mort confirmé** : suppression possible ;
- **D — ancienne implémentation remplacée** : suppression possible après preuve d’absence de dépendance ;
- **E — doublon** : conserver l’implémentation actuelle ;
- **F — documentation/commentaire obsolète** : corriger ou supprimer ;
- **G — incertain** : ne rien supprimer.

**En cas de doute, ne pas supprimer.** Un nom `legacy`, `old`, `v2`, `v3`, une date ancienne ou un compteur d’utilisation nul ne constitue pas une preuve. Tenir compte des anciens clients, deep-links et contrats de compatibilité avant de retirer une RPC, une route ou une Edge Function.

## Règles techniques

- Supabase reste l’unique source de vérité pour les données métier.
- Ne jamais utiliser la clé `service_role` dans Flutter.
- Respecter Riverpod, `go_router` et l’architecture feature-first.
- Ranger chaque test dans le dossier de `test/` qui reflète celui du code vérifié dans `lib/` (par exemple `test/features/matches/domain/` pour `lib/features/matches/domain/`). Les règles qui balaient tout le code vont dans `test/architecture/`, les contrats sur `web/` dans `test/web/`. Jamais de test à la racine de `test/` : `test/architecture/test_layout_test.dart` le vérifie.
- Toute évolution de schéma passe par une **nouvelle migration additive ou corrective** ; ne jamais réécrire une migration appliquée.
- Avant chaque suppression, tracer références et dépendances.
- Faire des lots petits et cohérents.
- Après un lot Flutter : formatage, analyse, tests et build Web.
- Après un lot Supabase : installation du schéma isolé, tous les pgTAP/RLS et lint SQL.
- Ne jamais fusionner une PR dont les contrôles requis sont rouges.

## Verrou de migrations

Ce dépôt n’a pas de fichier `supabase/production_migrations.lock` : l’écart avec la base distante est contrôlé par `tool/check_commercial_migration_state.py`, lancé avant et après les migrations par la publication automatique. Ne pas créer ce fichier pour masquer une dérive.
