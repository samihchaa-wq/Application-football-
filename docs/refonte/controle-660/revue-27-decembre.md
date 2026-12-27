# Revue du 27 décembre 2026 · Petit Filet #660

> Revue du matin. **La suite, avec ce qui a été corrigé : [bilan du 27 décembre](bilan-27-decembre.md).**

**Fusion déconseillée.** Les quatre lots et la Brésilienne V4 sont intégrés dans la branche de la [PR #660](https://github.com/samihchaa-wq/Application-football-/pull/660). Aucun des sept constats ci-dessous n’a été corrigé dans cette revue. Ne pas fusionner sans validation explicite de Samih. La fusion publie et déclenche les migrations.

Version applicative contrôlée `489cdbe2f09a469fb5de4fbbf1e3eaa003b10162`, base `4ae202843d225e6e8ae13a37a3a6127e929aa342`. Relever les versions au moment de la reprise. Le présent ajout ne modifie que la documentation.

## Commencer par les règles héritées

Suivre les [décisions sur les 70 réglages](../ecrans/reglages-club/decisions.md). Garder les 13 choix retenus et ne pas réintroduire les 57 autres dans un menu avancé. Les valeurs existantes sont encore [chargées par le client](../../../lib/features/club/presentation/club_rules_sync.dart#L38-L41). Les tests du catalogue valident la liste des contrôles visibles. Ils ne prouvent pas que les règles fixes s’appliquent après bascule.

| Parcours | Constat et preuve | Résultat à vérifier avec la refonte activée |
|---|---|---|
| Fermeture des pronostics | Le [test serveur](../../../supabase/tests/database/club_rules.test.sql#L46-L63) accepte encore une heure d’avance. | Pour 18 h, accepter avant 17 h 45 et refuser dès 17 h 45. Vérifier l’interface et la requête serveur avec une ancienne valeur de 60 minutes. |
| Points et classement | Le [test du barème](../../../supabase/tests/database/prediction_scoring_club_rules.test.sql#L92-L144) accepte ×3 pour un résultat exact et ×1 pour le bon écart. | Vérifier ×2, ×1,5, ×1,5 et ×1 selon le cas. Comparer les classements avant et après. Ne pas recalculer l’historique sans décision explicite. |
| Météo | La [fiche](../../../lib/features/matches/presentation/widgets/match_info_tab.dart#L247-L257) dépend encore du module. Le [serveur](../../../supabase/tests/database/club_modules_off_background.test.sql#L187) peut couper la demande. | Tester un ancien club avec météo désactivée, une date et une adresse valides. Vérifier la demande simulée puis la carte. |
| Statistiques | Le [menu](../../../lib/app/shell/app_shell.dart#L316-L322) peut perdre son onglet selon le module hérité. | Vérifier l’onglet et les fiches accessibles depuis une composition terminée, sans élargir les droits. |
| Live | Les [commandes du coach](../../../lib/features/match_live/presentation/match_live_running_page.dart#L470-L507) dépendent encore des anciens réglages. | Avec Live actif et coach autorisé, tester pause, reprise, dispositif, remplacements, buteurs, banc et portraits après désactivation historique. Le joueur reste spectateur. |
| Vidéo de composition | Le [lecteur](../../../lib/features/sports_management/presentation/widgets/player_composition_video.dart#L93-L109) consulte encore les préférences du club. | Avec vidéo activée, lecture automatique à la première visite, puis relecture depuis la notification. Vérifier aussi le module coupé. |
| Séries de l’équipe | Les [records](../../../lib/features/statistics/presentation/team_statistics_nuit.dart#L386-L412) ne remplacent pas les [deux séries actuelles](../../../lib/features/home/presentation/home_zone.dart#L73). | Reproduire deux victoires en cours et un record de cinq. Retrouver les compteurs de victoires et d’invincibilité actuelles. Emplacement à arbitrer. |

Ces constats reposent sur le code et sur les tests isolés, sans mesure du nombre de clubs concernés. Rejouer avec données fictives, club neuf et club existant, design désactivé puis activé puis désactivé. Comparer un deuxième club inchangé. Contrôler les droits et les préférences individuelles, l’enregistrement et la relecture. Préserver les données historiques. Aucune intervention sur la production.

## Ce qui a été vérifié

- Les huit contrôles GitHub ont réussi sur `489cdbe`. Les journaux [Flutter](https://github.com/samihchaa-wq/Application-football-/actions/runs/51995289542) indiquent 2 549 tests réussis, dont 118 exécutions du dossier nouveau_design. Les journaux [Supabase](https://github.com/samihchaa-wq/Application-football-/actions/runs/51995289539) indiquent 3 820 tests dans 287 fichiers. Certains valident précisément la configurabilité historique.
- Les essais vérifient les données transmises au dépôt fictif pour les convoqués et la saison. Le code conserve le maillot choisi et l’heure hors grille parmi les minutes par pas de cinq. Refaire le parcours du match complet jusqu’aux statistiques et pronos sur club de démonstration.
- Brésilienne V4 incluse. Dans `docs/refonte/sources/1-accueil/essais`, relancer `node bresilienne.cjs` et `node mouvement.cjs`. Dernier résultat local de la revue, 25 000 séquences, 640 passes, 20 390 poses et 700 positions de ballon. Conserver les personnages et les 45 gestes. Le niveau fixe un maximum. La personnalisation du profil préexistante n’a pas été validée par Samih.
- Le [test du banc long](../../../test/architecture/nouveau_design/live_test.dart#L394-L412) s’arrête avant le changement quand le banc est sous le terrain. Refaire le remplacement à 320 points et texte à 160 %, vérifier les noms longs en 4-5-1, le clavier et le défilement au doigt.

## Fidélité et limites

[Registre](situations.md) de 339 situations sur 26 rubriques. 212 rapprochements dont 191 avec l’ancien affichage. 127 restent sans vue directe, dont cinq avec un rapprochement partiel signalé dans le registre. Aucun taux de conformité ne peut en être déduit. Les captures existantes précèdent les dernières retouches de la Brésilienne. Aucun nouveau rendu Flutter sur téléphone dans cette revue.

Le rapport privé `Petit-Filet-Controle-660.html` (747 images) et `Petit-Filet-Bresilienne-V4.mp4` restent dans la bibliothèque de Samih. Le présent dossier contient les constats et les scénarios nécessaires à la reprise. Poursuivre aussi les [priorités de la revue précédente](README.md), notamment les quatre badges, les notifications, l’adresse dans la transition, les parcours tactiles et les variantes sans preuve.
