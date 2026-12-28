# La foule — résultats du 28 décembre 2026

Copie locale seulement, faux clubs, quatre processeurs. **Une copie locale montre ce qui casse et ce qui ralentit, jamais le nombre exact de personnes que tient le vrai serveur.** Temps : au milieu / pour les 5 % les plus lents.

## Un gros club : tout le monde répond Présent au même instant

| Membres | Avant | Après |
|---|---|---|
| 20 | 0,5 / 0,7 s | 0,3 / 0,5 s |
| 60 | 1,4 / 2,5 s | 1,2 / 1,5 s |
| 100 | 3,2 / 6,3 s | 0,9 / 1,8 s |
| 200 | 10 s, **112 réponses refusées sur 200** | 3,7 / 8,0 s, aucune refusée |

L'« avant » passait par la porte d'entrée locale (Kong), l'« après » parle directement à la base : une petite part de l'écart vient de là. Limite de 16, priorités et liste d'attente justes à chaque vague ; aucune réponse perdue parmi celles acceptées.

## Le soir de match : ouverture au même instant, puis direct (quota de la formule Pro)

| Spectateurs | Ouverture avant → après | Relecture après un but, 5 % les plus lents | Au bon score à la fin |
|---|---|---|---|
| 60 | 2,1 → 1,4 s | 0,1 s après (non relevé avant) | 60 → 60 |
| 100 | 3,8 → 2,6 s | 1,5 → 0,2 s | 99 → 100 |
| 200 | 10,1 (2 erreurs) → 5,5 s (0 erreur) | 4,4 → 0,5 s | 93 → 200 |

But envoyé trois fois : compté une fois. Un seul téléphone pilote, la reprise par un deuxième marche. Un vote par personne. Au quota local d'origine (100 annonces par seconde, comme la formule gratuite), les annonces sont coupées dès 100 spectateurs : les téléphones se rattrapent à la relecture de 30 secondes.

## Beaucoup de clubs de 16, le même soir (après correction)

| Clubs | Personnes | Réponses | Compte rendu | Votes, tous au même instant | Erreurs, doublons, mélanges |
|---|---|---|---|---|---|
| 10 (avant) | 160 | non relevé | non relevé | 0,3 / 0,5 s | 0 |
| 50 | 800 | 0,01 / 0,02 s | 0,2 / 0,3 s | 1,4 / 2,3 s | 0 |
| 200 | 3 200 | 0,02 / 0,1 s | 1,1 / 7,0 s | 6,3 / 10,4 s | 0 |

Scores, statistiques et badges justes partout. Chaque annonce part une seule fois, même avec 10 % de pannes d'envoi simulées. Les matchs d'essai duraient dix secondes : quelques annonces retardées par une panne simulée tombaient après la fin et n'avaient plus de destinataire.

## La longue vie : cinq saisons, plus de 200 matchs joués, 1 100 matchs importés

Calendrier et Stats restent rapides (moins de 0,05 s côté base). Deux vraies pannes, corrigées : la fiche d'un joueur échouait vers 175 matchs joués ; au-delà de 1 000 matchs importés, les plus anciens disparaissaient sans rien dire.

## Le mauvais réseau

Dans la vraie appli : réponse sans réseau (« rien n'a été envoyé »), accusé de réception perdu, appuis répétés en 4G lente. Rien de perdu, rien en double. Rien à corriger.

## L'accueil

Le calcul tient dans une image fluide jusqu'à 30 joueurs avec un processeur six fois plus lent (15 ms au pire, pour 16 disponibles). Le dessin, lui, demandait 890 000 facettes par image à 30 joueurs. Quand l'appareil peine, il en demande maintenant trois fois moins ; le dessin normal ne change pas. Sans puce graphique : 8,6 → 12,3 images par seconde à 30 joueurs, 12,9 → 18,2 à 16. **Cette machine n'a pas de puce graphique : la fluidité réelle se juge sur un téléphone.**

## Pas essayé

Un vrai téléphone, le vrai serveur, l'envoi réel des notifications (un faux facteur les recevait), le pronostic et le vote pendant une coupure. L'ancien design : seulement Accueil, Calendrier et Stats ouverts, sans erreur.
