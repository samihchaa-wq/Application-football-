# Refonte visuelle : où on en est

Les 33 écrans, qui les dessine et ce qui est validé. Chacun ne modifie que ses lignes.

États : **à faire**, **en cours**, **montré** (attend l'accord), **validé**.

| N° | Écran | Qui | État |
|---|---|---|---|
| | Accueil de l'appli | premier Claude | validé (`valides/1-accueil.html`) |
| 1 | Page vitrine (pub) | premier Claude | à faire, tout à la fin : la personne veut finir le reste avant |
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

## Photos des joueurs (décidé par la personne qui pilote le projet le 24 décembre 2026)

- Un joueur se montre par sa photo partout où l'appli en montre une aujourd'hui. Les initiales ne servent qu'à un joueur sans photo. **Ni rond ni fond derrière une photo, nulle part** : la tête découpée et le maillot. Seule une image fournie avec un fond le garde, dans un rond. Cela remplace la règle 11 du LISEZ-MOI sur ce point.
- Dans les maquettes : visages dessinés, avec `ecrans/pronos-vote/a-visages.js` (`PHOTO(nom, initiales)`). Jamais de vraie photo dans le dépôt, il est public.
- Fait par le second Claude : vote, fiche joueur, classements, indisponibilités, Paramètres, et des copies de la fiche match, du live et du compte rendu validés (`ecrans/photos-joueurs/faire.py`, `valides/` n'est pas modifié).
- La Composition (5) montre les photos elle aussi.
- Avatar (`ecrans/profil`) : c'est le personnage 3D de l'accueil validé, avec sa peau, sa coupe, sa couleur de cheveux et sa barbe au choix. Dans Profil, chacun choisit ce que les autres voient : photo avec son fond, photo joueur (fond enlevé, maillot du club) ou avatar. L'avatar choisi remplace la photo **partout**. Avec une photo, il sert seulement à jongler sur l'accueil. Qui n'a rien personnalisé en reçoit un au hasard.
- Reste à dessiner : l'avatar à la place des photos dans les autres maquettes, et le jongleur de chacun sur l'accueil (premier Claude). Paramètres écrit encore « Utilisateur », Profil écrit « Joueur » : à accorder.

## Composition (5) : ce que la personne a décidé (24 décembre 2026)

- **Un terrain qui respire.** Une première version, avec le banc à gauche, a été refusée : « tellement tassée avec des infos partout », puis « tu peux encore rétrécir les joueurs pour respirer encore ». Validé : terrain en pleine largeur, photos de 44 px, un prénom de 15 px dessous et rien d'autre sur la pelouse, remplaçants sous le terrain. Les petits chiffres (matchs commencés sur le banc) ne se voient que sur les remplaçants.
- Toucher une place fait monter les remplaçants sous le pouce ; la place libre suivante s'allume toute seule.
- **Vidéo : le grand stade de nuit reste** (point 56 de l'audit abandonné), avec supporters, tifo, drapeaux, fumigènes et confettis, redessiné en direct. Il prend **les couleurs du maillot choisi pour ce match**, même le deuxième ou le troisième ; l'écusson du tifo est celui du club. Il s'allège tout seul sur un téléphone lent.
- Entre nous : le nom de l'équipe suit la couleur de son maillot (« Les Rouges ») tant que le coach n'en écrit pas un autre.

## Avant la page vitrine : ce qui reste à voir avec la personne

- Niveaux de jonglage à débloquer : son idée, en discussion. Rien n'est décidé, ne rien dessiner avant.
- Le jongleur de chacun sur l'accueil (son avatar), et l'avatar à la place de la photo dans les autres maquettes, pour qui l'a choisi.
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
