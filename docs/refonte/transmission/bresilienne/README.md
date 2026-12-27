# La Brésilienne · Transmission technique et visuelle

[Retour à la refonte](../README.md) · [Maquette autonome à ouvrir localement](../../valides/1-accueil.html) · [Catalogue et logique](../../sources/1-accueil/terrain.js)

## Ce que Samih veut conserver

**La V9 est la version retenue.** Samih, le 27 décembre 2026 au soir : « elle est très bien comme ça ». Ne pas la retravailler sans une nouvelle demande de sa part.

Les mêmes petits personnages, leur silhouette et leur tenue. Travailler le mouvement, les appuis et le contact avec la balle. Ne pas redessiner les joueurs ni inventer de nouveaux gestes. Aucun achat ni accessoire ajouté. La priorité est de rendre les mouvements naturels, y compris à vitesse réelle. Le niveau de qualité souhaité est une ambition, pas une validation déjà obtenue.

À plusieurs, une possession dure de 1 au niveau du joueur en touches. En une touche, choisir directement un renvoi compatible. Dès deux touches, réception puis renvoi, avec zéro à trois gestes sur place entre les deux. Un blocage puis sa libération comptent ensemble. Le niveau 5 permet une passe directe. Le mode solo possède sa propre logique. Laisser le générateur choisir les enchaînements compatibles.

## V9 · Jeu libre, appuis et trajectoires

Partir du dernier commit de `claude/eager-meitner-aiuk3o`. La V9 prolonge la [V8](https://github.com/samihchaa-wq/Application-football-/commit/7d3d4da876de6fdb8f4b0a54649a159023470e4b). Les commandes du comparateur restent dans la démo privée. Aucun changement de compte, de maillot, d'achat ou de réglage.

- La durée et le sommet du lob tiennent compte de la distance, des hauteurs, de l'orientation et du geste. Le freinage horizontal est normalisé pour conserver les deux contacts. L'axe de rotation vient du passeur. Un ballon croisé contourne le côté de la jambe d'appui.
- Les voisins se proposent en deux pas décalés. La passe privilégie les joueurs ouverts. Quand le cercle est serré, on tient compte des partenaires sur le trajet et de la place nécessaire pour recevoir. Les points de contact sont déterminés avant le départ du ballon.
- Le genou porteur absorbe la descente. Au ciseau, la cheville revient devant la hanche avant de se replier. Les bras dégagent le passage du coup du foulard et du clipper. Regard, paupières, poignets et éclairage du tissu sont plus détaillés dans le cercle.
- En jeu libre, les poids sont dans `LONGUEURS` et `USAGE` de `terrain.js`. Les historiques sont locaux à la scène et au joueur. Une figure avancée par possession au maximum, puis une possession plus simple. Au moins quatre possessions ordinaires ou sans nouvelle acrobatie entre les grands gestes aériens. Le catalogue garde les 11 réceptions, 17 gestes sur place et 17 renvois.
- Pour rejouer la mesure, le test `essais/bresilienne.cjs` enchaîne 20 000 possessions à six joueurs de niveau 5. Il mesure 5 287 passes directes, 776 séquences à cinq touches, 1 422 séquences avec blocage et 708 avec ciseau, bicyclette ou scorpion. Ce sont les résultats du tirage déterministe de ce test. Les fréquences en session varient.
- Sur téléphone, tester d'abord le jeu libre à vitesse normale. Pour comparer le même mouvement, choisir les figures imposées et alterner entre V8 et V9. Contrôler aussi les lobs entre voisins et le placement de l'avatar local à 22. Dernières vérifications à faire dans la WebView Flutter sur un appareil réel avant fusion.

## V8 · Appuis, contacts et lecture du jeu

La V8 inclut la V7, sur la branche `claude/eager-meitner-aiuk3o`. La démo privée contient un comparateur et une caméra de gros plan. Ces commandes restent hors de l’accueil.

- Le temps d’attente dépend du lob. Les deux pas de réception gardent leur cadence. Le joueur se charge sur l’appui opposé, cherche le partenaire du regard puis revient au ballon. La pointe reste au sol quand le talon se lève.
- Le contrôle poitrine se joue plus bas. Sur les jongles du pied, le bassin recule et la hanche s’ouvre pour dégager le tibia. Le ciseau se prépare du côté qui évite de masquer le ballon derrière la tête. La talonnade reste derrière le joueur.
- L’extérieur, le coup du foulard et le pivot impriment un effet latéral dépendant du pied. La déviation est nulle aux deux extrémités. Aucun changement de cible pendant le vol.
- Le dégradé de lumière et l’ombre de contact du ballon sont réservés au cercle. Le dessin, les tenues, les 45 choix de gestes et les règles de niveaux restent inchangés.

Pour le dernier contrôle sur téléphone, regarder la volée après poitrine et cuisse, puis le ciseau de trois quarts. Vérifier la lisibilité des passes entre voisins et à travers le cercle et les performances sur un appareil modeste. La vérification locale ne remplace pas ce passage dans l’application Flutter.

## V7 · Rythme des échanges

Suite du [commit V6](https://github.com/samihchaa-wq/Application-football-/commit/1f7e22ca211932eb277d621155e421c0b9217b88) sur la même branche. Le temps de vol entre partenaires dépend de leur écart avant le pas de réception. La balle suit sa parabole sous la même gravité. Une pichenette monte davantage et un extérieur reste un peu plus tendu. Le dégagement au-dessus de la tête et la préparation du receveur priment sur la durée visée. Les hauteurs des contacts, les niveaux et les temps de vol des jongles sur place restent inchangés.

Le pied arme moins loin et accompagne la balle vers le haut. Pour comparer à vitesse réelle, rejouer en duel le ciseau vers la poitrine, puis la remise de volée vers le pied. Dans le cercle, comparer une passe au voisin et une passe au joueur opposé. Sur téléphone, vérifier la hauteur des trajectoires en haut de l’écran.

## Reprise sur la branche de Claude · V6

Base de travail [11cebe1](https://github.com/samihchaa-wq/Application-football-/commit/11cebe1c044861b9439d5b79e3d0b4d99b479926). Cette version contient déjà les changements de mouvement et de vue locale de la V5. Éviter de réappliquer le commit 08280b2 de la PR 660 ou de remplacer en bloc les scripts par ceux de cette PR. Préserver en particulier les paliers, le dessin de secours, les tenues sans accessoire de niveau et la transition entre l’accueil et la fiche du match.

- Chaque appareil place son joueur disponible en haut du cercle en conservant ses voisins. Il reste libre de s’ouvrir de trois quarts. La simulation de la balle est locale. La posture au repos utilise `attitude` pour laisser `att` à la liste d’attente.
- Les empreintes restent en coordonnées du terrain. Le receveur avance, plante un appui puis ajuste sa position après le contrôle. Le point d’arrivée du ballon est fixé au départ. Le renvoi déclenche une reprise d’équilibre et un retour en deux pas.
- La frappe, l’amorti et les retombées ont des mouvements distincts. Les bras, le bassin et le regard travaillent en décalé. Les partenaires peuvent faire signe et réagir après une acrobatie. Les ombres des membres et de la balle partagent une seule passe de dessin en 3D.
- Sur téléphone, vérifier la réaction après une passe courte, le dégagement de la nuque, les tours, les retombées et le cadrage d’une balle haute. Ouvrir le même match sur deux comptes, vérifier le joueur local, une promotion et le passage vers la fiche du match. Observer la cadence avec un effectif complet.

## Catalogue et progression

La [règle validée](../../ETAT.md) et les tableaux `PALIERS` et `NIVEAUX` de [terrain.js](../../sources/1-accueil/terrain.js) font référence pour le solo et le groupe. Les paliers de la branche de Claude sont conservés. [Le test de progression](../../sources/1-accueil/essais/bresilienne.cjs) vérifie séparément le solo et le groupe. Le dépôt Flutter utilise les indices 0 à 4.

11 réceptions, 17 gestes sur place et 17 renvois donnent 45 entrées et 38 identifiants distincts. Les catégories partagent certains gestes. Au niveau 1, seul le renvoi direct est possible en groupe. Après un tour, le pied reprend la balle. Éviter les blocages successifs. Le renvoi direct exclut les gestes arrière, la bicyclette, le ciseau et le foulard.

## Évolution du moteur

- [V1 · état de référence](https://github.com/samihchaa-wq/Application-football-/tree/66a4e0575f0768327f32b8cb3e3b7ce107f923e2/docs/refonte/sources/1-accueil) — premier rendu 3D de cette série. Retours de Samih sur les chevilles qui se retournent, la rigidité des corps et les ballons qui semblent collés à la tête.
- [V2 · appuis et passes](https://github.com/samihchaa-wq/Application-football-/commit/787f39ea80ab43f613bd94a37852b9ea3ec8f638) — chaussure orientée par le tibia, transfert du poids, cible déterminée au départ, hauteur et durée modulées par la distance. Adapter l’ouverture du corps à une remise latérale ou en face.
- [V3 · suspension et inertie](https://github.com/samihchaa-wq/Application-football-/commit/7d79c22ae87a0ed98dee610ca507d505c48e181c) — impulsion tardive, genoux souples, bras décalés, retour au sol plus tôt. Sur les poses isolées, environ 0,37 s sans appui pour la bicyclette contre 0,86 s auparavant. Le tour simple conserve son appui.
- [V4 · contacts](https://github.com/samihchaa-wq/Application-football-/commit/489cdbe2f09a469fb5de4fbbf1e3eaa003b10162) — orbite du pied élargie, choix du côté du lob, recul du buste et correction des intersections dans le repère du rendu. Pour la talonnade, le joueur envoie le ballon derrière lui, laisse retomber la balle vers son talon et renvoie sans demi-tour. Ne pas confondre une occultation à l’écran et une traversée réelle du corps.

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
node "$D/essais/appuis.cjs"
node "$D/essais/sans3d.cjs"
node test/web/passage.cjs
cmp "$D/scene3d.js" web/pelouse/scene3d.js
# En cas de modification des sources, reconstruire et examiner les écarts
python3 docs/refonte/sources/construire.py "$D" /tmp/accueil-petit-filet.html
git diff -- "$D/scene3d.js"
diff -u docs/refonte/valides/1-accueil.html /tmp/accueil-petit-filet.html
```

Dernier contrôle local réussi, 25 000 séquences, 637 passes, 20 390 poses bilatérales à 120 Hz et 700 positions de ballon sur les tours. Les tests ne couvrent pas chaque transition. Utiliser [l’atelier](../../sources/1-accueil/essais/atelier.js) pour examiner les poses. Comparer à cadrage constant en duel et en cercle, à vitesse réelle et au ralenti calé sur le contact. Vérifier les deux jambes, les passes courtes et lointaines, l’absence de retournement, de flottement et de traversée, puis la reprise du geste suivant. Essayer à 30, 60 et 120 images/s et sur téléphone. Préférer un MP4 à 60 images/s pour montrer le rendu à Samih. Les vidéos restent dans la bibliothèque privée de Samih.
