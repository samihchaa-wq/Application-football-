# Nouveaux avatars : conception et plan de mise en ligne

Le personnage de la [page d'essai](https://claude.ai/artifact/FuhYvVDhnE5bCFkBEWKeb6) remplace l'avatar actuel partout dans l'appli : écran « Mon avatar », accueil, profil. Décidé avec Samih le 31 décembre 2026 (« Quel est ton plan ? Commence à créer le PR »).

## But

Un avatar plus beau et bien plus personnalisable, avec des gestes de football réalistes, **sans perdre une seule fonction**.

Réussi si : un joueur se retrouve dans son avatar, l'accueil s'ouvre aussi vite qu'aujourd'hui, et rien de ce qu'il avait déjà choisi n'est perdu.

## Ce qui ne change pas

- L'avatar ne sert qu'à l'accueil, au profil et dans « Mon avatar ». Il ne remplace jamais la photo.
- Accueil : même pelouse, même date, autant de places. Entrées et sorties, liste d'attente en chasuble, coach, gardien dans sa tenue, cercle vert sous soi, prénom au toucher, tonte, tracteur, confettis.
- Joueur sans choix : un avatar de base, le même pour tous. Tenue : les maillots du match.
- Niveaux : 10, 20, 50 et 100 jours sur l'appli. Un niveau ne redescend jamais.
- Pas de nom de vrai joueur dans les données d'essai. Aucune règle propre à un club.
- Appareil sans 3D : sur l'accueil, des joueurs dessinés à plat, qui jouent quand même ; dans « Mon avatar », les choix marchent, sans l'aperçu.

## Ce qui change

- **Le personnage** : corps, visage, cheveux, barbe, ballon.
- **Les choix** : ceux de la page d'essai (129), plus ceux d'aujourd'hui qui y manquaient : écart des yeux, taille, corpulence, épaules, bandeau, rousseur légère ou dense, grain à gauche ou à droite.
- **Ta place**, sur l'accueil : tout en haut du cercle, gardée dès le départ. À « Présent », tu y vas droit et personne d'autre ne bouge. Avant, toute l'équipe tournait. Cercle plein : il tourne encore, une fois.
- **Les gestes**, par niveau. Chaque passage : réception, geste, renvoi.

| Niveau | Jongles au plus | Gestes en plus |
|---|---|---|
| 1 | 1 | pied |
| 2 | 2 | intérieur |
| 3 | 3 | cuisse, tête |
| 4 | 4 | poitrine, épaule, extérieur, talonnade, aile de pigeon, tour du monde, ballon qui rebondit sur le pied posé |
| 5 | 5 | double tour, tours des deux pieds, tour sauté, tour sur soi-même, ballon bloqué sur le front ou la nuque |

Le ballon **ne tombe plus**, même au niveau 1 (31 décembre : « c'est pénible pour rien »). Cette règle remplace celle du 24 décembre et la phrase du 29 décembre sur le joueur qui sort du cadre.

## Comment

Trois façons ont été comparées pour montrer jusqu'à vingt joueurs sur l'accueil :

1. **Fabriquer chaque joueur en entier sur le téléphone.** Fidèle, mais il faut faire pousser tous les cheveux de tout le monde : trop long.
2. **Ranger sur le serveur une version légère de chaque joueur.** Rapide, mais n'importe qui pourrait y déposer une image, et cela coûte du stockage.
3. **Une bibliothèque de pièces légères, déjà prêtes.** Retenue. Chaque coupe existe en version légère dans l'appli. Le téléphone ne télécharge que les coupes présentes ce jour-là et ne peint que le visage, une petite image par joueur, gardée ensuite.

Partout ailleurs (« Mon avatar »), un seul joueur, donc la pleine qualité.

- Moteur et pièces : sources dans `docs/refonte/sources/avatars`, construites vers `web/avatars`. Une seule copie de three, partagée avec la pelouse. Chaque pièce est chargée le jour où on en a besoin, puis gardée par le téléphone.
- Pelouse : `web/pelouse/terrain.js` continue de décider qui est là et où. Seuls changent le dessin des joueurs et le jeu de ballon.
- Contour noir : parti avec l'ancien personnage. Celui du tracteur et du chariot à craie aussi, pour que tout aille ensemble.
- Passes : le ballon part du vrai point de contact du passeur et arrive au vrai point de contact du receveur, en chute libre entre les deux.
- Choix enregistrés : une migration ajoutée, jamais une ancienne modifiée. Une colonne de plus dans `profile_avatars`, mêmes droits, même cloisonnement entre clubs. Les anciennes versions de l'appli continuent de lire et d'écrire les anciens choix sans abîmer les nouveaux.
- Avatars déjà faits : convertis à la lecture vers le choix le plus proche. Rien n'est réécrit tant que le joueur n'enregistre pas.

## Ce qui a été mesuré (31 décembre)

| | Avant | Après |
|---|---|---|
| Joueurs et pelouse à télécharger, une seule fois | 253 Ko | 823 Ko |
| Pelouse visible à la première ouverture, bonne 4G | 5,5 s | 5,0 s |
| Premiers joueurs, bonne 4G | 5,5 s | 5,5 s |
| Pelouse visible, mauvaise 4G | 23,9 s | 22,6 s |
| Premiers joueurs, mauvaise 4G | 23,9 s | 24,6 s |
| Triangles à dessiner à chaque image, vingt joueurs | 624 000 | 153 000 |
| Calcul et dessin d'une image, processeur ralenti quatre fois | 15,5 ms | 16,3 ms |
| Blocages de plus de 200 ms à l'arrivée, même processeur | 20 | 7 |

Le reste de l'appli pèse 3 870 Ko à la première ouverture, comme avant. Aux ouvertures suivantes, rien n'est retéléchargé. Les pièces arrivent après la pelouse et la date : elles ne retardent pas l'affichage.

Ces mesures viennent d'un ordinateur sans carte graphique : les écarts comptent, pas les durées. Vrai téléphone : 60 images par seconde chez Samih en vue Jongle ; l'accueil est à essayer sur la [page animée](https://claude.ai/artifact/6suvgwToYVsqXc3fvWADWK).

## Où on en est

Une seule demande de fusion (#682), mise en ligne d'un coup : l'ancien et le nouveau personnage ne se croisent jamais dans l'appli.

1. **Mon avatar** : fait. Personnage, choix, jonglage seul, enregistrement, conversion.
2. **Accueil** : fait. Les mêmes joueurs, le jeu de passes, la version légère.
3. **Profil** : fait. Le visage.
4. **Grand tri** : fait, seulement pour ce que le nouveau remplace. Partis : l'ancien dessin des joueurs et leurs gestes, l'ancien jongleur, leurs essais, les sources de l'ancienne maquette de l'accueil, la maquette des anciens niveaux, la note de l'ancienne Brésilienne.
5. **Avant / après** : montré le 31 décembre, « oui » de Samih le 1er janvier, en ligne le même jour à 2 h 42.

## La mise en ligne, répétée sur une copie (1er janvier 2027)

Sur une copie locale complète (base, serveur, appli construite) avec un faux club et dix-huit avatars déjà faits :

- l'appli d'aujourd'hui, puis la migration, puis encore l'appli d'aujourd'hui : elle marche, et aucun ancien choix n'est réécrit ;
- la nouvelle appli : chacun retrouve son avatar, converti. Coupe changée, enregistrée, revue sur le Profil, sur l'accueil et depuis le compte d'un autre membre ;
- un avatar enregistré depuis l'ancienne appli se lit dans la nouvelle. Un téléphone resté sur l'ancienne continue de montrer les anciens choix ;
- un choix hors liste, incomplet ou envoyé sans compte est refusé.

Défaut trouvé là, et corrigé : le serveur rend la liste des présents un instant avant ta réponse. Ton joueur entrait donc en bas, puis toute l'équipe tournait.

## À surveiller

- **Publication** : la fusion applique la migration en production toute seule. Ne fusionner qu'après son « oui », contrôles verts, sans autre publication en cours.
- **Plus tard** : une migration à part retirera les anciennes colonnes et les trois anciennes fonctions des avatars, quand plus aucun téléphone n'aura la version d'avant.
- **Petits défauts connus**, invisibles à la taille de l'accueil : cheveux clairs avec dégradé haut, une petite zone grise près de l'oreille ; bras très écartés, la manche tire sur le maillot.
