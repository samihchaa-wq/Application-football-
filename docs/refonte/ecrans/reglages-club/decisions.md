# Réglages du club : ce qu'on garde (décisions prises un par un)

Décision confirmée le 26 décembre 2026. Le nouveau dessin supprime 57 choix d’administration sur 70. Il en reste 13. Il n'y a pas de menu avancé pour retrouver les choix retirés. Les fonctions correspondantes restent disponibles selon les règles fixes ci-dessous. Les préférences personnelles et les autorisations restent distinctes.

La page de l'ancien dessin reste disponible tant que le club ne bascule pas. Un réglage enlevé ne compte plus dès que le club passe au nouveau dessin : sa valeur enregistrée est ignorée et la règle fixe s'applique (décision du 27 décembre 2026). Elle n'est pas effacée : le club la retrouve s'il revient à l'ancien dessin. Les matchs déjà créés gardent leur heure d'ouverture ; leurs cotes sont recalculées. Vérifié par `reglages_retires_nouveau_design.test.sql`. Le test `reglages_club_test.dart` fournit le catalogue complet et vérifie les contrôles réellement proposés.

## Effectif et convocations
1. Convoqués par défaut : gardé
2. Ouverture avant le match (jours) : gardé
3. Heure d'ouverture : enlevé (toujours midi)
4. Liste d'attente, qui passe en premier : gardé
5. Priorité des +1 : gardé
6. Notification disponibilités ouvertes : enlevé (toujours envoyée)
7. Notification convocation et liste d'attente : enlevé (toujours envoyée)
8. Notification promotion en convoqué : enlevé (toujours envoyée)
9. Notification passage en attente : enlevé (toujours envoyée)
10. Notification composition publiée : enlevé (toujours envoyée)

## Matchs
11. Match en direct (oui ou non) : gardé
12. Météo du match : enlevé (toujours affichée)
13. Durée d'un match : gardé
14. Délai de correction du résultat : enlevé (24 heures)
15. Logo du club dans les affiches : enlevé (toujours affiché)
16 à 19. Notifications match annulé ou déplacé, annulation, date, horaire : enlevés (toujours envoyées)

## Composition et vidéo
20. Aide à la simulation : enlevé (bouton toujours là)
21. Animation vidéo : gardé
22. Vidéo, lancement automatique : enlevé (toujours automatique à la première visite)
23. Vidéo, rejouer depuis la notification : enlevé (toujours)

## Direct
24. Qui pilote le direct : gardé
25. Saisir les buteurs : enlevé (toujours possible)
26. Saisir les passeurs : enlevé (toujours possible)
27. Buts contre leur camp adverses : enlevé (toujours possible)
28 à 31. Remplacements, dispositif, ajouter, retirer du banc : enlevés (toujours là)
32 à 35. Corriger, recommencer, reprendre la main, pause : enlevés (toujours là)
36 à 39. Temps de jeu, compteurs de passages, prochaines sorties, couleurs des salves : enlevés (toujours affichés)
40. Prénoms sans portraits : enlevé (les photos des joueurs restent)
41. Journal du coach déplié : enlevé (replié, il s’ouvre d’un doigt)
42 et 44. Notifications coup d'envoi et fin du match : enlevés (toujours envoyées à qui a activé la cloche du match)
43, 45, 46. Notifications buts en direct, marqués, encaissés : enlevés (toujours envoyées à qui a activé la cloche du match)

## Pronostics
47. Pronostics (oui ou non) : gardé
48. Fermeture des pronostics : enlevé (toujours 15 minutes avant, comme l'ouverture du live)
49, 50, 59. Rappel de pronostic (heure, match tôt, notification) : enlevés (16h, ou 60 minutes avant la fermeture si le match est plus tôt ; toujours envoyé, chacun peut le couper pour soi)
51 à 54. Barème des points : enlevés (score exact ×2, bon écart ×1,5, un des deux scores ×1,5, bon vainqueur ×1)
55 à 58. Calcul des cotes : enlevés (toujours calculées automatiquement, valeurs d'aujourd'hui)

## Récompenses
60. Statistiques (oui ou non) : enlevé (toujours là)
61 à 63. Homme du match, badges, bilan de fin de saison (oui ou non) : gardés
64. Durée du vote : gardé (24 heures au départ)
65. Voter pour soi : enlevé (toujours interdit)
66 à 69. Notifications vote ouvert, résultat, gagnant, badge : enlevés (toujours envoyées si la récompense est activée, chacun peut couper pour soi)

## Inscriptions
70. Notification nouvelle inscription : enlevé (toujours envoyée aux admins)

## Bilan
13 réglages gardés sur 70 : 1, 2, 4, 5, 11, 13, 21, 24, 47, 61, 62, 63, 64.

## Conséquences sur le prono
- Plus de « club sans cotes » : les cotes sont toujours calculées. Le match entre nous n'a pas de prono.
- Plus de « pas encore ouvert » : l'onglet Prono n'apparaît qu'à l'ouverture (réglage 2, à midi). Aujourd'hui, l'admin voit l'onglet avant l'heure : à cacher aussi pour l'admin.
- Le cadre du résultat choisi s'allume : vert (victoire), orange (nul), rouge (défaite).
