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

## À décider avec la personne

- Match terminé : la maquette 4 garde le banc à gauche du terrain, il est fait ainsi. La Composition (5), validée après, l'a refusé et met les remplaçants dessous. `ETAT.md` laisse la question ouverte pour le compte rendu et le Live.

## Pour les autres lots

- **Lot A** : le passage de l'accueil à la fiche qui se déplie n'est pas fait, il dépend de l'accueil. Les boutons du socle font 50 px, 48 dans la maquette. Les titres des blocs à déplier sont un peu plus grands que dans la maquette 4.
- **Lot B** : `players/presentation/dessins_nuit.dart` (ballon, chaussure, couronne) est la copie exacte de celle de votre branche ; garder une seule version à la fusion.
- **Lot D** : les onglets Live et Prono arrivent sans marge de côté dans la fiche. `match_faits_du_match_card.dart` n'est pas modifié : dans le nouveau design, la fiche dessine les buts avec `FaitsNuit` (`match_termine_nuit.dart`), qui recalcule le score but par but. Un match des archives prend aussi le nouveau terrain (`CompletedCompositionCard`), pas vu en photo.
