# Nouveaux avatars : conception et plan de mise en ligne

Le personnage de la [page d'essai](https://claude.ai/artifact/FuhYvVDhnE5bCFkBEWKeb6) remplace l'avatar actuel partout dans l'appli : écran « Mon avatar », accueil, profil. Décidé avec Samih le 31 décembre 2026 (« Quel est ton plan ? Commence à créer le PR »).

## But

Un avatar plus beau et bien plus personnalisable, avec des gestes de football réalistes, **sans perdre une seule fonction**.

Réussi si : un joueur se retrouve dans son avatar, l'accueil s'ouvre aussi vite qu'aujourd'hui, et rien de ce qu'il avait déjà choisi n'est perdu.

## Ce qui ne change pas

- L'avatar ne sert qu'à l'accueil, au profil et dans « Mon avatar ». Il ne remplace jamais la photo.
- Accueil : même pelouse, même date, mêmes places. Entrées et sorties, liste d'attente en chasuble, coach, gardien dans sa tenue, cercle vert sous soi, prénom au toucher, tonte, tracteur, confettis.
- Joueur sans choix : un avatar de base, le même pour tous. Tenue : les maillots du match.
- Niveaux : 10, 20, 50 et 100 jours sur l'appli. Un niveau ne redescend jamais.
- Pas de nom de vrai joueur dans les données d'essai. Aucune règle propre à un club.
- Appareil sans 3D : l'appli reste utilisable, avec une image fixe.

## Ce qui change

- **Le personnage** : corps, visage, cheveux, barbe, ballon.
- **Les choix** : ceux de la page d'essai (129), plus ceux d'aujourd'hui qui y manquaient : écart des yeux, taille, corpulence, épaules, bandeau, rousseur légère ou dense, grain à gauche ou à droite.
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
- Passes : le ballon part du vrai point de contact du passeur et arrive au vrai point de contact du receveur, en chute libre entre les deux.
- Choix enregistrés : une migration ajoutée, jamais une ancienne modifiée. Une colonne de plus dans `profile_avatars`, mêmes droits, même cloisonnement entre clubs. Les anciennes versions de l'appli continuent de lire et d'écrire les anciens choix sans abîmer les nouveaux.
- Avatars déjà faits : convertis à la lecture vers le choix le plus proche. Rien n'est réécrit tant que le joueur n'enregistre pas.

## Étapes

Une seule demande de fusion, en brouillon, remplie étape par étape et mise en ligne d'un coup : l'ancien et le nouveau personnage ne se croisent jamais dans l'appli.

1. **Mon avatar** : personnage, choix, jonglage seul, enregistrement, conversion.
2. **Accueil** : les mêmes joueurs, le jeu de passes, la version légère.
3. **Profil** : le visage.
4. **Grand tri** : l'ancien personnage, ses gestes, leurs sources et leurs essais quittent le dépôt (« Il faudra aussi jeter ce qui ne sert plus », 31 décembre). Seulement ce que le nouveau remplace ; la liste est donnée à Samih.
5. **Contrôles** : poids, vitesse, vieux téléphones, appareils sans 3D, tests, règles écrites mises à jour.
6. **Avant / après montré à Samih**, puis son « oui », puis la mise en ligne.

## À surveiller

- **Poids** : l'accueil actuel charge environ 260 Ko de 3D. Le nouveau en chargera plus. À mesurer et à annoncer avant la fusion, avec le temps d'ouverture avant / après.
- **Vrais téléphones** : seul essai à ce jour, celui de Samih, 60 images par seconde en vue Jongle. L'accueil à vingt joueurs reste à essayer.
- **Publication** : la fusion applique la migration en production toute seule. Ne fusionner qu'après son « oui », contrôles verts, sans autre publication en cours.
