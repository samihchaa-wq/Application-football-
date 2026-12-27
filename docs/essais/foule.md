# La foule

Tu es des centaines de faux joueurs et des dizaines de faux clubs, sur la **copie locale seulement**. Règles et mise en place : [README.md](README.md).

## Ce que tu joues

1. **Un gros club** : 20, 60, 100 puis 200 membres. Tout le monde répond Présent dans la même minute, puis change d'avis. La limite de convoqués, la liste d'attente et les priorités restent justes.
2. **Un soir de match** : tout le monde ouvre l'appli à T‑15, suit le Live, puis vote à la fin. Le coach marque, corrige, change la composition pendant ce temps, depuis deux téléphones.
3. **Beaucoup de clubs** : 10, 50, 200 clubs jouent le même soir. Les notifications partent une seule fois à chacun, les badges et les statistiques arrivent, rien ne se mélange entre clubs.
4. **Une vie longue** : cinq saisons, 40 matchs par saison, historique importé. Les pages Calendrier et Stats s'ouvrent encore vite.
5. **Un mauvais réseau** : 4G lente, coupure pendant une réponse, retour. Rien n'est perdu ni compté deux fois.
6. **L'accueil** : 1, 11, 16 et 30 joueurs dans le cercle, sur un téléphone lent simulé. L'image reste fluide.

Partir de ce qui existe : `supabase/tests/load/run.sh` (centaines de clubs), `supabase/tests/concurrency`, `.github/workflows/load_test.yml` (une fois par semaine, ne pas le relancer pour rien).

## Ce que tu mesures

À chaque palier : durée au milieu et dans les 5 % les plus lents, erreurs, doublons, écarts de chiffres. Trouve le premier palier qui casse et la raison, corrige, remesure avant et après.

**Limite à dire clairement** : une copie locale montre ce qui casse ou ralentit, pas le nombre exact de personnes que tiendra le vrai serveur. N'annonce aucun chiffre de capacité sans cette précision.

## Ce que tu rends

Un tableau par palier, les corrections, et une phrase simple pour Samih : jusqu'où c'est confortable, ce qui cassera en premier ensuite, et ce que cela coûterait d'aller plus loin (sans rien acheter).
