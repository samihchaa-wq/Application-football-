# Bilan de la refonte, 27 décembre 2026 · Petit Filet #660

**Tout le nouveau design est écrit et comparé aux maquettes, sauf la page vitrine, prévue à la fin.** Rien n'est en ligne. Le nouveau design reste éteint pour tous les clubs, même après une fusion, tant qu'on ne l'allume pas club par club.

La fusion attend le « oui » de Samih. Elle publie l'appli et applique sept changements dans la base : l'interrupteur par club, les avatars, les badges « jours sur l'appli », les réglages enlevés ignorés, les jours d'ouverture dans « Télécharger mes données », « Maillot 1 », le compteur de jours qui part de zéro.

## Ce qui a été vérifié

- **339 situations de maquette sur 339** comparées à l'appli en mesures (textes, tailles, couleurs, icônes, places) : [registre](situations.md). Outils : `docs/refonte/outils/releve.js` et `ecarts.py`, mode d'emploi dans [LISEZ-MOI](../LISEZ-MOI.md), étape 10.
- **112 points du lot 1** relus un par un : [bilan](../audit/lot-1-bilan.md).
- **Accueil et ses 22 moments**, dans un vrai navigateur, terrain 3D compris.
- **Brésilienne V9** : les cinq essais du jonglage et celui du passage vers le match. Elle contient les V5 à V8 ; ne pas les réappliquer.
- **Toutes les pages ouvertes** dans un vrai navigateur, comme joueur puis comme coach, sur un club d'essai local : aucune erreur.
- **Ancien design comparé à la version en ligne**, page par page : deux différences seulement, le texte de confidentialité et « Maillot 1 ».
- **Tous les essais, relancés sur la version livrée** : 2 905 pour l'appli, 3 921 pour la base (base neuve, avec les sept changements), 288 pour les fonctions serveur.

## Ce qui a été corrigé depuis la revue du matin

- Le terrain 3D n'est plus refait à chaque retour d'un match.
- Les cheveux et les visages, sur un appareil sans 3D.
- Le bandeau et la chaussure turquoise, enlevés. La règle de jonglage du 24 décembre, remise.
- Les deux passages animés, comme les maquettes : de l'accueil vers le match, et le score qui s'envole après la validation.
- Les quatre badges « jours sur l'appli ». Ils n'apparaissent que dans un club où le nouveau design est allumé. Le compteur part de zéro le jour de la fusion, pour tout le monde (décidé le 28 décembre).
- La série du moment, dans Stats › Équipe.
- Le petit message du bas, qui ne cache plus aucun bouton.
- L'heure du club partout, au lieu de l'horloge du téléphone.
- Toutes les fenêtres qui gardaient l'ancien look.

## Ajouté le soir, choisi par Samih

- **Ouverture plus rapide** (téléphone moyen simulé). Première visite en 4 Mbit/s : 10,55 s → 9,32 s. Réouverture d'un membre : 3,25 s → 2,28 s, et 28 Ko à recevoir au lieu de 337. L'appli rouvre sans réseau, et passe à la version suivante sans rien garder de l'ancienne.
- **Réglages enlevés** : quand un club bascule, une ancienne valeur ne joue plus, la règle fixe s'applique. Rien n'est effacé.
- **Textes légaux** : la politique de confidentialité annonce les jours d'ouverture et l'avatar. Version 2026-12-27.
- **« Maillot 1 »** remplace « Domicile » quand le club n'a rien choisi.
- **Nom court** : la case disparaît du nouveau design, qui ne l'affiche nulle part.

## Gardé exprès, différent d'une maquette

- Joueur sans photo : silhouette grise. Minutes jouées toujours visibles sur le terrain du Live.
- Fiche d'un paiement, côté gestionnaire : « Payé jusqu'au… », utile et déjà dans l'appli.
- Formations plus nombreuses que sur la maquette. Rendez-vous 30 minutes avant, par défaut.
- Création d'un match : le maillot 1 du club est choisi d'avance, chez nous comme à l'extérieur (réponse de Samih).

## Avant d'allumer un vrai club

1. Club de démonstration d'abord, avec un match complet : créer, répondre, composer, Live, score, vote, stats.
2. Prévenir les membres par e-mail que la politique de confidentialité a changé : les textes le promettent, l'appli ne l'envoie pas seule. À faire dès la fusion : le nouveau texte se voit aussi dans l'ancien design, et chaque membre l'accepte à sa prochaine ouverture.

## Pas vérifié

- **Aucun vrai téléphone.** À regarder : jonglage à vitesse normale, 22 joueurs, glisser un joueur du doigt, clavier, banc du Live sous le terrain, partage vidéo, appareil modeste.
- Aucun parcours sur la vraie base : les essais utilisent des données inventées.
