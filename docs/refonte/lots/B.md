# Lot B : où ça en est

## Calendrier

Fait : la liste par mois, les cartes (joué, à venir, en direct, entre nous, événement, annulé), Présent / Absent, l'indisponibilité, le club neuf et la panne, comparées aux maquettes en photos à 390 px, puis à 320 px avec un texte à 160 %.

Pas fait : la page `/admin/matches` (`matches_page.dart`) garde l'ancien dessin, aucun bouton de l'appli n'y mène.

À vérifier sur un vrai téléphone : l'ouverture sur le bon match, le défilement d'un club qui a des années de matchs.

Ce qui dépend des autres lots :

- **Lot D**, `pronos_hub_page.dart` : ouvrir `CalendrierNuit(focusMatchId: …)` quand la catégorie est « matchs ». D'ici là, un bouton « Nouvel événement » reste au-dessus de la liste, au lieu du « + » en haut.
- **Lot C**, `admin_match_options_button.dart` : le crayon ouvre encore l'ancien menu, la maquette veut une feuille en bas.
- **Lot A**, `NuitPage` : à 320 px et 160 %, le titre « Calendrier » se coupe au milieu du mot.
