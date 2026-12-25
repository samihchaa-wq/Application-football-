# Lot B : où ça en est

## Calendrier

Fait : la liste par mois, les cartes (joué, à venir, en direct, entre nous, événement, annulé), Présent / Absent, l'indisponibilité, le club neuf et la panne, comparées aux maquettes en photos à 390 px, puis à 320 px avec un texte à 160 %.

Pas fait : la page `/admin/matches` (`matches_page.dart`) garde l'ancien dessin, aucun bouton de l'appli n'y mène.

À vérifier sur un vrai téléphone : l'ouverture sur le bon match, le défilement d'un club qui a des années de matchs.

Ce qui dépend des autres lots :

- **Lot D**, `pronos_hub_page.dart` : ouvrir `CalendrierNuit(focusMatchId: …)` quand la catégorie est « matchs ». D'ici là, un bouton « Nouvel événement » reste au-dessus de la liste, au lieu du « + » en haut.
- **Lot C**, `admin_match_options_button.dart` : le crayon ouvre encore l'ancien menu, la maquette veut une feuille en bas.
- **Lot A**, `NuitPage` : à 320 px et 160 %, le titre « Calendrier » se coupe au milieu du mot.
- **Lot A**, `NuitOnglets` : dans Stats, les onglets de période font 50 px de haut, la maquette dit 46. `NuitSeule` : le texte n'est pas réparti sur deux lignes égales.

## Statistiques

Fait : Joueurs (tri, rangs, badge à droite du nom, ta ligne en blanc, chiffres et titres qui glissent ensemble) et Équipe, avec la saison vide et la panne, comparés aux maquettes en photos à 390 px, puis à 320 px avec un texte à 160 %.

Pas fait : l'onglet Prono garde l'ancien tableau, il appartient au lot D (`RankingsPanel`, maquette `pronos-vote`).

À vérifier sur un vrai téléphone : le glissement des colonnes, et les vraies photos à côté des noms (l'essai n'avait que la silhouette).

## Fiche joueur, classements, armoire à badges

Fait : la fiche (période, six chiffres et leurs rangs, bilan, évolution, derniers matchs, badges), les six classements, l'armoire, la feuille d'un badge et celle de ses paliers, avec les écrans vides, comparés aux maquettes en photos à 390 px, puis à 320 px avec un texte à 160 %.

Pas fait : les badges « jours sur l'appli » (Apprenti jongleur, Jongleur…). L'appli ne compte pas les jours où on l'ouvre : il faut d'abord les enregistrer dans la base.

À vérifier sur un vrai téléphone : les vraies photos et les vraies images des badges, et le retour d'un classement au même endroit de la fiche.

## Récap de l'année et cérémonie du Ballon d'or

Fait : les dix-huit écrans du récap et leurs cas particuliers (aucun match, aucun but, jamais titulaire, aucune réponse, duos à égalité, aucun badge, aperçu, attente, panne), la fiche partagée, le vote et le dévoilement, comparés aux maquettes en photos à 390 px, puis à 320 px avec un texte à 160 %.

Ce qui change avec le nouveau design : l'image partagée est la nouvelle fiche ; changer un vote depuis la liste ramène à la liste au lieu de refaire les catégories suivantes, comme dans la maquette.

Pas fait : rien.

À vérifier sur un vrai téléphone : le partage de l'image, la musique, les vraies photos et les vraies images des trophées.
