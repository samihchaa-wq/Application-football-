# Bilan de la refonte, 27 décembre 2026 · Petit Filet #660

**Tout le nouveau design est écrit et comparé aux maquettes, sauf la page vitrine, prévue à la fin.** Rien n'est en ligne. Le nouveau design reste éteint pour tous les clubs, même après une fusion, tant qu'on ne l'allume pas club par club.

La fusion attend le « oui » de Samih. Elle publie l'appli et applique trois changements dans la base : l'interrupteur par club, les avatars, les badges « jours sur l'appli ».

## Ce qui a été vérifié

- **339 situations de maquette sur 339** comparées à l'appli en mesures (textes, tailles, couleurs, icônes, places) : [registre](situations.md). Outils : `docs/refonte/outils/releve.js` et `ecarts.py`, mode d'emploi dans [LISEZ-MOI](../LISEZ-MOI.md), étape 10.
- **112 points du lot 1** relus un par un : [bilan](../audit/lot-1-bilan.md).
- **Accueil et ses 22 moments**, dans un vrai navigateur, terrain 3D compris.
- **Brésilienne V9** : les cinq essais du jonglage et celui du passage vers le match. Elle contient les V5 à V8 ; ne pas les réappliquer.

## Ce qui a été corrigé depuis la revue du matin

- Le terrain 3D n'est plus refait à chaque retour d'un match.
- Les cheveux et les visages, sur un appareil sans 3D.
- Le bandeau et la chaussure turquoise, enlevés. La règle de jonglage du 24 décembre, remise.
- Les deux passages animés, comme les maquettes : de l'accueil vers le match, et le score qui s'envole après la validation.
- Les quatre badges « jours sur l'appli ». Ils n'apparaissent que dans un club où le nouveau design est allumé.
- La série du moment, dans Stats › Équipe.
- Le petit message du bas, qui ne cache plus aucun bouton.
- L'heure du club partout, au lieu de l'horloge du téléphone.
- Toutes les fenêtres qui gardaient l'ancien look.

## Gardé exprès, différent d'une maquette

- Joueur sans photo : silhouette grise. Minutes jouées toujours visibles sur le terrain du Live.
- Fiche d'un paiement, côté gestionnaire : « Payé jusqu'au… », utile et déjà dans l'appli.
- Formations plus nombreuses que sur la maquette. Rendez-vous 30 minutes avant, par défaut.
- Création d'un match : le maillot 1 du club est choisi d'avance, chez nous comme à l'extérieur (réponse de Samih).

## Avant d'allumer un vrai club

1. Club de démonstration d'abord, avec un match complet : créer, répondre, composer, Live, score, vote, stats.
2. Relire en lecture seule les 57 réglages supprimés : le 27 décembre, aucun club n'avait une valeur différente du départ. Les points 1 à 6 de la [revue du matin](revue-27-decembre.md) décrivent ce qui se passerait sinon.
3. Textes légaux : dire que l'appli compte les jours où on l'ouvre. Ce changement redemande l'accord de chaque membre et demande une petite migration. L'export « mes données » ne contient pas non plus ces jours.

## Pas vérifié

- **Aucun vrai téléphone.** À regarder : jonglage à vitesse normale, 22 joueurs, glisser un joueur du doigt, clavier, banc du Live sous le terrain, partage vidéo, appareil modeste.
- Aucun parcours sur la vraie base : les essais utilisent des données inventées.
