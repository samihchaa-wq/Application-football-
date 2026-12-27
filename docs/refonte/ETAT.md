# Refonte visuelle : où on en est

Les 33 écrans, qui les dessine et ce qui est validé. Chacun ne modifie que ses lignes.

## Relais : à lire en premier (24 décembre 2026)

Le premier Claude n'a plus de jetons. **Celui qui lit ceci reprend tout**, `socle/`, `outils/`, `valides/` et `sources/` compris. Pas une ligne de l'appli ne change avant un accord, puis un plan. Une étape à la fois, puis son oui.

**Les sources de l'accueil et des écrans 2 à 5 sont dans `sources/`.** `python3 docs/refonte/sources/construire.py <dossier> <page.html>` refait chaque page de `valides/` à l'identique (vérifié).

**1. Validés le 24 décembre 2026 : les niveaux de jonglage** (`ecrans/jonglage`, sources dans `src/`), revus après une première validation. Sa règle, mot pour mot. **Seul**, il jongle en continu :

> Niveau 1 : jongle que du pied, mais le fait tomber des fois ; niveau 2 : le fait jamais tomber mais jongle que des pieds ; Niveau 3 : ne le fait jamais tomber et jongle de la tete et de la cuisse aussi ; Niveau 4 : ne la fait jamais tomber et jongle aussi avec le talon et l'épaule ; Niveau 5 : ne la fait jamais tomber et jongle aussi en controle de la nuque et tour du monde

**À plusieurs** :

> au départ : renvoie le ballon en une touche ; 25 j : peut faire deux touches ; 50 j : peut faire 3 touches et le renvoyer de la tête, cuisse ; 75 j : peut faire 4 touches et renvoyer tête, cuisse, talon, épaule ; 100 j : peut faire 5 touches, faire un tour du monde, poser sur la nuque, talon, ce que tu veux

- **Paliers décidés ensuite : 10, 20, 50 et 100 jours**, à la place de 25, 50, 75 et 100 (les deux règles ci-dessus gardent leurs gestes, dans l'ordre).
- Les jours sont ceux où le joueur a ouvert l'appli, un par jour au plus ; le niveau ne redescend jamais. But : récompenser ceux qui sont fidèles.
- Demandé : « une maquette où je peux choisir le niveau d'un joueur et s'il est seul ou à plusieurs (2, ça suffit) ». Rien de plus.
- Fait : tous les gestes, les cinq niveaux, seul et à deux, la page avec ses boutons, la ligne qui dit la touche en cours, la vue « De près ».
- Demandé ensuite : « fluide, naturel, cohérent », quand ils reçoivent, touchent, contrôlent et passent. Fait : ils pivotent avec de l'élan et jamais plus qu'il ne faut, s'ouvrent vers celui à qui ils renvoient, la tête et les bras ne sautent plus d'une position à l'autre, le ballon vole droit, le tour du monde a son poids, le brassard ne clignote plus. **À reprendre dans l'accueil et Profil** (`j.ver`, `oriente`, `relache`).
- Vérifié : la règle (`compte.js 90`), les à-coups (`fluide.js`), les contacts image par image (`contact.js`, `film.js`), 100 changements de niveau pendant le jeu, « Réduire les animations », 3D refusée, téléphone quatre fois plus lent, 393 et 360 de large, ordinateur. Pas vérifié : moteur de Safari et vrai iPhone.
- Demandé ensuite, **validé** : « un petit cercle vert autour de celui de chacun des utilisateurs ». Compris ainsi : chacun voit le cercle autour de son avatar à lui, et de lui seul (`toi` dans `creer`). Cercle plein, du vert de « Présent », bordé de sombre ; les places libres restent en pointillé blanc. Avant sa réponse, ou absent, pas de cercle puisque son avatar n'est pas là. `foule.js` le montre à 16 et 30 joueurs. À mettre aussi dans l'accueil.
- Corrigé : après avoir ramassé le ballon, il revient à sa place en 2 secondes (`place.js`) ; avant, il restait décalé, même quand un second joueur arrivait.
- Le panneau du bas est à 99,6 % d'opacité exprès : tout à fait opaque, le haut du terrain n'était plus dessiné.
- Adresses utiles : `#seul-50`, `#deux-100-10`, `#seul-100-pres`.
- Rythme réel : un joueur régulier (6 jours par mois) atteint 10 jours en moins de 2 mois, 20 en 3 mois et demi environ, 50 en 8 mois, 100 en 17 mois.
- Ne pas mettre de vrai nom de joueur dans l'appli. Les ratés dans le cercle ont été refusés.

**2. En cours.** Une étape à la fois :

- **Badge « 10, 20, 50, 100 jours » : validé le 24 décembre 2026**, dans l'armoire (`ecrans/joueur-badges`). C'est le moule de l'appli photographié tel quel (`photos/badge_jours_test.dart.txt`), image 🤹 (pas 📅 : elle affiche une date en anglais), couleurs des badges de carrière. Noms : Apprenti jongleur, Jongleur, Technicien, Magicien du ballon.
- **Accueil avec les avatars : validé le 24 décembre 2026.** Il est dans `sources/1-accueil` et `valides/1-accueil.html` (`node sources/1-accueil/essais/essai.js <dossier>` pour tout revérifier). Chaque joueur est un avatar et joue selon ses jours ; le tien entre avec son cercle vert quand tu réponds Présent, attend au bord s'il n'y a plus de place, et c'est lui qui part si tu réponds Absent. Toucher un avatar montre son prénom, toucher la pelouse ailleurs ouvre toujours le match.
- **Le gardien porte le maillot de gardien** (demandé). L'appli sait déjà qui est gardien : la case « Gardien » du joueur ; dans une composition, c'est le poste occupé qui compte. Sur l'accueil et dans Profil : la case.
- **Profil : validé le 24 décembre 2026** (`ecrans/profil`). Ses règles :
  - L'avatar ne sert qu'à l'accueil. Il ne remplace jamais la photo, ni dans la composition ni ailleurs. Donc plus rien à changer pour lui dans les autres maquettes.
  - Deux façons de mettre sa photo : une image avec fond, ou une image sans fond (le maillot du club se met par-dessus).
  - Sans photo : la silhouette d'un joueur, partout, à la place des initiales. Mise dans toutes les maquettes (`SILHOUETTE`, dans `a-visages.js`).
  - Avatar pas personnalisé : celui de base, le même pour tous (plus de tirage au hasard).
  - Plus de jongleur dans Profil : seulement le visage, en image fixe.
- Photo aujourd'hui dans l'appli : « Type joueur » (fond transparent obligatoire, maillot ajouté) ou « Autre » (photo libre), puis la galerie, puis le cadrage. Une seule photo est gardée. La maquette garde ce fonctionnement, avec des mots plus clairs.
- La personne veut passer à la mise en ligne « à un moment ». Lui proposer le plan (étape 5) après Profil.
- **Jours d'ouverture : l'appli les compte déjà**, un par personne et par jour, de minuit à minuit heure de Paris (`private.profile_daily_visits`, `log_app_visit`), mais seulement depuis le 25 novembre 2026. Rien à ajouter pour les noter ; il faudra seulement permettre à l'appli de lire le total de chacun. **Décidé le 28 décembre** : ces jours-là ne comptent pas, le compteur part de zéro le jour de la fusion de la refonte, pour tout le monde.
- Refusé : fêter le passage d'un niveau.

**L'appli entière en une maquette** (`ecrans/appli`, demandée par la personne) : `python3 ecrans/appli/faire.py <dossier>` réunit toutes les maquettes, chaque bouton ouvre le vrai écran suivant, avec le choix Joueur / Responsable. À relancer après chaque changement d'une maquette ; si une situation est ajoutée ou renommée, mettre à jour `ecrans.json`. La sortie n'est pas dans le dépôt.

**Derniers écrans dessinés, validés** : `ecrans/effectif` (effectif, demandes, fiche d'un membre, liste d'attente, invités, compte en attente) et `ecrans/matchs` (nouveau match, événement, modification, match passé, import, équipes et stades). Photos de l'appli d'aujourd'hui : `python3 ecrans/matchs/photos/faire.py`, pour les deux. À trancher : la page Invités existe dans l'appli mais aucun bouton n'y mène (les invités s'ajoutent depuis l'onglet Effectif du match). Signalements normaux de `controle.js` dans `matchs` : la roue de l'heure et la feuille d'un poste, qui défilent.

**3. Ensuite, à proposer un par un** : le terrain aéré de la composition pour le Live et le compte rendu (point 51) ; « Utilisateur » ou « Joueur », à accorder.

**4. La page vitrine (1), tout à la fin**, quand la personne le dira.

**5. Le code est écrit** (27 décembre 2026) : [bilan](controle-660/bilan-27-decembre.md). La politique de confidentialité dit que l'appli compte les jours d'ouverture (version du 27/12/2026).

**6. Différences voulues avec les maquettes** (décidées le 27 décembre au soir) : la case « Nom court » n'existe plus (identité du club, inscription, choix du club), aucun écran ne l'affichait ; un maillot que le club n'a pas nommé s'appelle « Maillot 1 », plus « Domicile ».

## Les écrans

États : **à faire**, **en cours**, **montré** (attend l'accord), **validé**.

| N° | Écran | Qui | État |
|---|---|---|---|
| | Accueil de l'appli | premier Claude | validé (`valides/1-accueil.html`) |
| 1 | Page vitrine (pub) | second Claude | à faire, tout à la fin : la personne veut finir le reste avant |
| 2 | Fiche match et ses onglets | premier Claude | validé (`valides/2-fiche-match.html`) |
| 3 | Live du match | premier Claude | validé (`valides/3-live.html`) |
| 4 | Compte rendu | premier Claude | validé (`valides/4-compte-rendu.html`) |
| 5 | Composition sur le terrain (avec la vidéo de la compo et le match entre nous) | premier Claude | validé (`valides/5-composition.html`) |
| 6 | Récap de l'année et Ballon d'or | second Claude (repris du premier) | validé (`ecrans/recap`) |
| 7 | Statistiques | second Claude (repris du premier) | validé (`ecrans/statistiques`) |
| 8 | Calendrier | second Claude (repris du premier) | validé (`ecrans/calendrier`) |
| 9 | Fiche joueur et classements | second Claude | validé (`ecrans/joueur-badges`) |
| 10 | Armoire à badges | second Claude | validé (`ecrans/joueur-badges`) |
| 11 | Pronostic | second Claude | validé (`ecrans/pronos-vote`) |
| 12 | Vote de l'Homme du match | second Claude | validé (`ecrans/pronos-vote`) |
| 13 | Classement des pronos | second Claude | validé (`ecrans/pronos-vote`) |
| 14 | Réglages du club | second Claude | validé (`ecrans/reglages-club`), 13 réglages gardés sur 70 (`decisions.md`) |
| 15 | Profil | second Claude | **validé** (`ecrans/profil`), avec l'avatar |
| 16 | Identité du club et maillots | second Claude | validé (`ecrans/identite-maillots`) |
| 17 | Badges (admin) | second Claude | validé (`ecrans/badges-admin`) |
| 18 | Licences et dépenses | second Claude | validé (`ecrans/licences`) |
| 19 | Abonnement et factures | second Claude | validé (`ecrans/abonnement`) |
| 20 | Saisons | second Claude | validé (`ecrans/saison`) |
| 21 | Envoyer une notification | second Claude | validé (`ecrans/notifier`) |
| 22 | Réglages des notifications | second Claude | validé (`ecrans/reglages-notifications`) |
| 23 | Espace gestionnaire | second Claude | validé (`ecrans/gestionnaire`) |
| 24 | Connexion | second Claude | validé (`ecrans/connexion`) |
| 25 | Inscription | second Claude | validé (`ecrans/connexion`) |
| 26 | Mot de passe oublié ou à changer | second Claude | validé (`ecrans/connexion`) |
| 27 | Choix du club | second Claude | validé (`ecrans/club-conditions`) |
| 28 | Nouvelles conditions | second Claude | validé (`ecrans/club-conditions`) |
| 29 | Menus Paramètres et Admin | second Claude | validé (`ecrans/parametres-notifications`) |
| 30 | Notifications (cloche) | second Claude | validé (`ecrans/parametres-notifications`) |
| 31 | Indisponibilités | second Claude | validé (`ecrans/indisponibilites-erreurs`) |
| 32 | Textes légaux | second Claude | validé (`ecrans/club-conditions`) |
| 33 | Pages d'erreur | second Claude | validé (`ecrans/indisponibilites-erreurs`) |
| 34 | Effectif, demandes, liste d'attente, invités, compte en attente | second Claude | validé (`ecrans/effectif`) |
| 35 | Créer et modifier, matchs passés, équipes et stades | second Claude | validé (`ecrans/matchs`) |

## Photos des joueurs (décidé par la personne qui pilote le projet le 24 décembre 2026)

- Un joueur se montre par sa photo partout où l'appli en montre une aujourd'hui. Un joueur sans photo a une silhouette grise (plus d'initiales). **Ni rond ni fond derrière une photo, nulle part** : la tête découpée et le maillot. Seule une image fournie avec un fond le garde, dans un rond. Cela remplace la règle 11 du LISEZ-MOI sur ce point.
- Dans les maquettes : visages dessinés, avec `ecrans/pronos-vote/a-visages.js` (`PHOTO(nom, initiales)`). Jamais de vraie photo dans le dépôt, il est public.
- Fait par le second Claude : vote, fiche joueur, classements, indisponibilités, Paramètres, et des copies de la fiche match, du live et du compte rendu validés (`ecrans/photos-joueurs/faire.py`, `valides/` n'est pas modifié).
- La Composition (5) montre les photos elle aussi.
- Avatar (`ecrans/profil`) : c'est le personnage 3D de l'accueil, avec sa peau, sa coupe, sa couleur de cheveux et sa barbe au choix. Il ne sert qu'à l'accueil et ne remplace jamais la photo. Pas personnalisé : celui de base.
- Paramètres écrit encore « Utilisateur », Profil écrit « Joueur » : à accorder.

## Composition (5) : ce que la personne a décidé (24 décembre 2026)

- **Un terrain qui respire.** Une première version, avec le banc à gauche, a été refusée : « tellement tassée avec des infos partout », puis « tu peux encore rétrécir les joueurs pour respirer encore ». Validé : terrain en pleine largeur, photos de 44 px, un prénom de 15 px dessous et rien d'autre sur la pelouse, remplaçants sous le terrain. Les petits chiffres (matchs commencés sur le banc) ne se voient que sur les remplaçants.
- Toucher une place fait monter les remplaçants sous le pouce ; la place libre suivante s'allume toute seule.
- **Vidéo : le grand stade de nuit reste** (point 56 de l'audit abandonné), avec supporters, tifo, drapeaux, fumigènes et confettis, redessiné en direct. Il prend **les couleurs du maillot choisi pour ce match**, même le deuxième ou le troisième ; l'écusson du tifo est celui du club. Il s'allège tout seul sur un téléphone lent.
- Entre nous : le nom de l'équipe suit la couleur de son maillot (« Les Rouges ») tant que le coach n'en écrit pas un autre.

## Avant la page vitrine : ce qui reste à voir avec la personne

- Niveaux de jonglage : règle donnée, maquette à finir (« Relais », en haut).
- Le jongleur de chacun sur l'accueil (son avatar) : fait et validé.
- Le terrain aéré de la composition pour le Live et le compte rendu, déjà validés avec des ronds plus grands. Les joueurs de côté y sont aussi à écarter de la ligne de touche (point 51).

## Écrans 6 à 33 : tous validés (second Claude, 24 décembre 2026)

- Ces écrans sont réunis avec les autres sur la branche `claude/epic-ptolemy-bxwum6`. Il ne reste que la page vitrine (1), après les points ci-dessus.
- Chaque dossier de `ecrans/` : `index.html` s'ouvre tel quel, `ecran.js` et `ecran.css` sont la source, `photos/` refait les photos de l'appli d'aujourd'hui, `avant/` les garde.
- Vérifié le 24 décembre 2026 : les 20 pages se reconstruisent à l'identique et passent `controle.js` en 393 × 852. Signalements normaux : `recap` (chiffres géants voulus), `statistiques` (colonnes qui défilent sur le côté), `calendrier` (mois collé en haut), `pronos-vote`, `profil` et `identite-maillots` (listes qui défilent).
- Ses retours, à garder partout : photo du joueur sans rond ni fond ; badges à droite du nom dans Statistiques ; une seule ligne par joueur, quitte à défiler sur le côté ; ne jamais redessiner les badges ; on ne vote pas pour soi ; mot de passe de 12 caractères ; le cadre de la cote prend sa couleur quand on pronostique la victoire de son équipe.
- Taille en plus, seulement dans `recap` : le chiffre géant de chaque écran (140 à 220 px), et 44 px pour un nom.
- Réglages enlevés ou gardés, un par un : `ecrans/reglages-club/decisions.md` (13 gardés sur 70). Avant de toucher à l'appli : regarder quels clubs ont changé un réglage enlevé.
- Prono : plus de cas « sans cotes » ni « pas encore ouvert ». L'onglet Prono est à cacher aussi à l'admin avant l'ouverture.
- Rien n'a été essayé sur un vrai iPhone.

## Morceaux communs

- Validés avec les quatre écrans : boutons, choix, bulles, listes, messages, questions, feuilles, menu du bas.
- Remontés dans `socle/` le 24 décembre 2026, et montrés dans `ecrans/composants` : chargement en cours (`attend`, `occupe`), étape écrite (`etape-n`), règles du mot de passe (`regles`), choix unique (`coche` rond), message du bas avec un bouton (`toast barre`), photo du joueur (`av ph`, avec `a-visages.js`). Les écrans déjà validés gardent leur copie. Les 19 pages ont été reconstruites : aucune image n'a changé.
- Validés avec Connexion : champ de texte, message d'erreur sous le champ, lien souligné, traits d'étapes.

Aucun de ces écrans n'est encore dans l'appli : ce sont des maquettes. Le passage dans l'appli viendra ensuite, avec un plan et un accord à part.
