# La Brésilienne · Transmission technique et visuelle

[Retour à la refonte](../README.md) · [Maquette autonome à ouvrir localement](../../valides/1-accueil.html) · [Catalogue et logique](../../sources/1-accueil/terrain.js)

## Ce que Samih veut conserver

Les mêmes petits personnages, leur silhouette et leur tenue. Travailler le mouvement, les appuis et le contact avec la balle. Ne pas redessiner les joueurs ni inventer de nouveaux gestes. Aucun achat ni accessoire ajouté. La priorité est de rendre les mouvements naturels, y compris à vitesse réelle. Le niveau de qualité souhaité est une ambition, pas une validation déjà obtenue.

À plusieurs, une possession dure de 1 au niveau du joueur en touches. En une touche, choisir directement un renvoi compatible. Dès deux touches, réception puis renvoi, avec zéro à trois gestes sur place entre les deux. Un blocage puis sa libération comptent ensemble. Le niveau 5 permet une passe directe. Le mode solo possède sa propre logique. Laisser le générateur choisir les enchaînements compatibles.

## Catalogue cumulatif vérifié dans PALIERS

Chaque ligne indique les nouveautés. Le niveau affiché vaut l’indice interne + 1. La [fonction get_match_avatars](../../../../supabase/migrations/20261225110000_avatars_des_joueurs.sql) utilise les jours distincts d’ouverture de l’application. Le [dépôt Flutter](../../../../lib/features/avatar/data/avatar_repository.dart) borne le niveau de 0 à 4.

| Niveau | Jours minimum | Touches maximum | Réception | Sur place | Renvoi |
|---|---:|---:|---|---|---|
| 1 | 0 | 1 | Cuisse (`cuisse`), Cou-de-pied (`pied`), Intérieur du pied (`interieur`) | Jongle du pied droit (`droit`), Jongle du pied gauche (`gauche`), Cuisse (`cuisse`) | Cou-de-pied (`pied`), Cuisse (`cuisse`), Tête (`tete`) |
| 2 | 10 | 2 | Poitrine (`poitrine`), Tête (`tete`), Extérieur du pied (`exterieur`) | Blocage du pied (`pose`) | Extérieur du pied (`exterieur`), Pichenette (`pichenette`), Volée (`volee`), Tête sautée (`teteSautee`), Passe sans regarder (`aveugle`) |
| 3 | 20 | 3 | Épaule (`epaule`), Pied croisé (`croise`), Contrôle en suspension (`suspension`) | Tour du monde (`tour`), Blocage intérieur (`poseInterne`), Entre les genoux (`genoux`), Blocage de nuque (`nuque`), Épaule (`epaule`) | Talonnade (`talon`), Aile de pigeon (`pigeon`), Épaule (`epaule`) |
| 4 | 50 | 4 | Épaule opposée (`opposee`), Contrôle de nuque (`amortiNuque`) | Tour du monde inversé (`inverse`), Crossover (`crossover`), Hop the world (`hop`), Blocage extérieur (`poseExterne`), Équilibre sur le front (`front`), Clipper (`clipper`) | Coup du foulard (`foulard`), Volée en pivot (`pivot`), Talonnade sautée (`talonSaute`) |
| 5 | 100 | 5 | — | Double tour du monde (`doubleTour`), Roulette sur la nuque (`roulette`) | Coup du scorpion (`scorpion`), Ciseau latéral (`ciseau`), Bicyclette (`bicyclette`) |

11 réceptions, 17 gestes sur place et 17 renvois donnent 45 entrées et 38 identifiants distincts. Les catégories partagent certains gestes. Au niveau 1, seul le renvoi direct est possible en groupe. Après un tour, le pied reprend la balle. Éviter les blocages successifs. Le renvoi direct exclut les gestes arrière, la bicyclette, le ciseau et le foulard.

## Évolution du moteur

- [V1 · état de référence](https://github.com/samihchaa-wq/Application-football-/tree/66a4e0575f0768327f32b8cb3e3b7ce107f923e2/docs/refonte/sources/1-accueil) — premier rendu 3D de cette série. Retours de Samih sur les chevilles qui se retournent, la rigidité des corps et les ballons qui semblent collés à la tête.
- [V2 · appuis et passes](https://github.com/samihchaa-wq/Application-football-/commit/787f39ea80ab43f613bd94a37852b9ea3ec8f638) — chaussure orientée par le tibia, transfert du poids, cible déterminée au départ, hauteur et durée modulées par la distance. Adapter l’ouverture du corps à une remise latérale ou en face.
- [V3 · suspension et inertie](https://github.com/samihchaa-wq/Application-football-/commit/7d79c22ae87a0ed98dee610ca507d505c48e181c) — impulsion tardive, genoux souples, bras décalés, retour au sol plus tôt. Sur les poses isolées, environ 0,37 s sans appui pour la bicyclette contre 0,86 s auparavant. Le tour simple conserve son appui.
- [V4 · contacts](https://github.com/samihchaa-wq/Application-football-/commit/489cdbe2f09a469fb5de4fbbf1e3eaa003b10162) — orbite du pied élargie, choix du côté du lob, recul du buste et correction des intersections dans le repère du rendu. Pour la talonnade, le joueur envoie le ballon derrière lui, laisse retomber la balle vers son talon et renvoie sans demi-tour. Ne pas confondre une occultation à l’écran et une traversée réelle du corps.

## V5 · Voir son joueur de face

Dans le cercle, chaque appareil place le participant identifié par `toi` en haut, face au jeu. `faceLocale` décale toutes les places du même angle et conserve les voisins. Lors d’une promotion, le groupe rejoint progressivement ses nouvelles positions. Le statut d’attente `att` transmis par Flutter reste distinct de la posture au repos `attitude`. Les échanges sont simulés localement. Les deux téléphones ne synchronisent pas le ballon.

Le joueur peut ouvrir le buste de trois quarts. La direction de réception est calculée avant la trajectoire. Le regard anticipe le vol, les genoux fléchissent à la réception et le bassin, les clavicules, les coudes et les poignets accompagnent la frappe à des rythmes différents. Les tenues et le catalogue restent inchangés.

Pour la recette sur téléphone, ouvrir le même match avec deux participants disponibles. Vérifier le cercle vert et le visage en haut pour chacun, puis tester une arrivée tardive, une promotion et une passe au voisin. Sur petit écran, contrôler la marge au-dessus du ballon pendant les lobs et vérifier que les boutons restent accessibles.

## Modifier sans désynchroniser l’application

- [terrain.js](../../sources/1-accueil/terrain.js) pilote les niveaux, les choix, les contacts et les vols. La cible du ballon reste fixe en vol. Le joueur se place pour recevoir. Vérifier aussi les contrôles de nuque, les renvois de la tête et la sortie d’un joueur.
- [gestes.src.js](../../sources/1-accueil/gestes.src.js) pilote les poses, la cheville et les phases d’appui. [joueur.src.js](../../sources/1-accueil/joueur.src.js) calcule les articulations et dessine le modèle. [scene3d.src.js](../../sources/1-accueil/scene3d.src.js) assemble et projette. La fonction volumesBallon corrige le centre rendu à partir des segments articulés. Elle ne modifie pas la vitesse de jeu. Vérifier les éventuels à-coups à la sortie du contact.
- [construire.py](../../sources/construire.py) régénère scene3d.js dans les sources et assemble le HTML. Comparer le résultat à la maquette validée. Reporter aussi la version assemblée dans [web/pelouse](../../../../web/pelouse/). Les deux scene3d.js sont identiques lors de cette transmission. Dans terrain.js, conserver les différences de l’application qui évitent les identités fictives et les arrivées de démonstration. Ne pas écraser le fichier web en bloc.
- Vérifier le [pont Flutter](../../../../lib/features/home/presentation/pelouse/) et [l’accueil](../../../../lib/features/home/presentation/accueil_nuit.dart). Le secours 2D reste simplifié. Vérifier le mode actif avant d’évaluer la qualité d’une animation.

## Reproduire depuis la racine du dépôt

```sh
D=docs/refonte/sources/1-accueil
node "$D/essais/bresilienne.cjs"
node "$D/essais/mouvement.cjs"
node "$D/essais/face.cjs"
cmp "$D/scene3d.js" web/pelouse/scene3d.js
# En cas de modification des sources, reconstruire et examiner les écarts
python3 docs/refonte/sources/construire.py "$D" /tmp/accueil-petit-filet.html
git diff -- "$D/scene3d.js"
diff -u docs/refonte/valides/1-accueil.html /tmp/accueil-petit-filet.html
```

Dernier contrôle local réussi, 25 000 séquences, 640 passes, 20 390 poses bilatérales à 120 Hz et 700 positions de ballon sur les tours. Les tests ne couvrent pas chaque transition. Utiliser [l’atelier](../../sources/1-accueil/essais/atelier.js) pour examiner les poses. Comparer à cadrage constant en duel et en cercle, à vitesse réelle et au ralenti calé sur le contact. Vérifier les deux jambes, les passes courtes et lointaines, l’absence de retournement, de flottement et de traversée, puis la reprise du geste suivant. Essayer à 30, 60 et 120 images/s et sur téléphone. Préférer un MP4 à 60 images/s pour montrer le rendu à Samih. Les vidéos V1 à V5 restent dans sa bibliothèque privée.
