# Lot C : où ça en est

Tout a été comparé aux maquettes en photos à 393 px, puis à 320 px avec un texte à 160 %. **Rien n'a été vu sur un vrai téléphone.** Aucune migration, rien d'écrit dans la base.

## Écran par écran

- **Effectif et membres** : fait (liste, demandes, fiche d'un membre, feuilles). Pas fait : renommer un joueur existant avec un prénom déjà pris n'est pas refusé, car deux vrais homonymes seraient bloqués. L'annuaire `/players` n'a pas de maquette : il prend seulement les couleurs.
- **Liste d'attente et invités** : fait. À voir : aucun bouton de l'appli ne mène à la page Invités, comme avant.
- **Fiche d'un match** (fenêtre, Info, météo, réponse, Effectif) : fait.
- **Composition** (coach, joueur, match entre nous) : fait. À vérifier sur un vrai téléphone : le glisser d'un joueur au doigt.
- **Vidéo de la composition** : faite, avec le grand stade redessiné en direct par le téléphone ; s'il ne peut pas, le terrain seul est montré. À vérifier sur un vrai téléphone : la fluidité, surtout sur un modèle ancien.
- **Match terminé** : fait (score, vote, terrain et banc, légende, faits du match, votes, pronos, « Modifier les statistiques »), et aussi match annulé, introuvable, hors ligne. À vérifier sur un vrai téléphone : la couronne posée sur une vraie photo.
- **Options d'un match** (le crayon) : fait, une feuille qui monte du bas, avec le mot à taper pour supprimer un match joué.

## Décidé par la personne (25 décembre 2026)

- Match terminé : le banc reste à gauche du terrain, comme dans la maquette 4. Dans la Composition (5), les remplaçants restent dessous.

## Pour les autres lots

- **Lot A**. Le bloc de l’accueil se replie sur la fenêtre du même match lors du passage de route. Le canevas reste dans l’accueil. Les boutons font au minimum 48 points dans la fiche et 50 ailleurs. Les titres des blocs pliables de la fiche passent à 15 points. L’animation de Flutter ne déplace pas chaque mot de l’adresse séparément comme le prototype HTML. Vérifier l’effet sur téléphone, y compris au retour.
- **Lot B** : `players/presentation/dessins_nuit.dart` (ballon, chaussure, couronne) est la copie exacte de celle de votre branche ; garder une seule version à la fusion.
- **Lot D** : les onglets Live et Prono arrivent sans marge de côté dans la fiche. `match_faits_du_match_card.dart` n'est pas modifié : dans le nouveau design, la fiche dessine les buts avec `FaitsNuit` (`match_termine_nuit.dart`), qui recalcule le score but par but. Un match des archives prend aussi le nouveau terrain (`CompletedCompositionCard`), pas vu en photo.
