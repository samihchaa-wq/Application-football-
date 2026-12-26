# Lot D : où ça en est

- Équipes et stades : fait. À vérifier sur un vrai téléphone : le clavier par-dessus la feuille de saisie.
- Créer ou modifier un match, un match entre nous, un événement : fait. Choix validés le 26 décembre :
  - l'heure se choisit de cinq en cinq minutes, comme la maquette ; une heure déjà enregistrée entre deux est gardée ;
  - en modification, le nombre de convoqués d’un match et la saison d’un événement restent accessibles dans leur formulaire respectif ;
  - changer « Domicile » en « Extérieur » ne change pas le maillot tout seul (l'appli ne le fait pas aujourd'hui).
  À vérifier sur un vrai téléphone : les roues de l'heure sous le doigt.
- Ajouter un match passé, importer l'historique : fait. Les dispositifs sont ceux de l'appli (« 4-3-3 offensif »…), plus nombreux que sur la maquette. L'import part dès qu'on touche « Importer 42 matchs », sans deuxième question, comme la maquette.
- Fiche d'un match archivé : le cadre, les messages et « Supprimer le match » sont faits. La fenêtre du match et la liste des joueurs viennent du lot C : elles changeront quand les branches seront réunies.
  À vérifier sur un vrai téléphone : le choix du fichier à importer (essayé ici avec un faux fichier).
- Ton prono et le classement des pronos : fait. L'onglet « Prono » du match et l'onglet « Prono » des Stats montrent ces morceaux ; leur cadre vient des lots C et B. Deux précisions : « Tu peux le changer jusqu'à 9h45, dimanche 10 janvier. » donne la date entière quand le match est à plus d'une semaine ; les dernières rencontres restent cinq au plus, trois par rangée.
- La ligne d'un match dans le calendrier (`match_history_card.dart`) : pas touchée, son dessin vient du calendrier (lot B).
- Vote de l'Homme du match : fait. Le lien « Voter pour l'Homme du match » de la fenêtre du match vient du lot C. À vérifier sur un vrai téléphone : le retour à la liste, au même endroit, après « Annuler ».
- Live : fait. Avant le match (placer, personne ne pilote, aucun coach désigné, vu par un joueur), pendant (le coach pilote, changements à valider, mi-temps, un autre pilote, vu par un joueur), prénoms sans portraits, prénoms longs, pas de réseau, terminé. Les mêmes fonctions qu'avant, les mêmes réglages du club.
  Précision : avec le texte le plus grand (160 %) sur un très petit téléphone, le banc passe sous le terrain et deux étiquettes peuvent se toucher.
  À vérifier sur un vrai téléphone : glisser un joueur du doigt, et le terrain qui reste à l'écran quand le banc défile.
- Compte rendu : fait, dans l'onglet Live et dans sa propre page. « Retirer » est visible et marche aussi pour un joueur convoqué. « Compléter » mène au but sans buteur.
  À la première validation réussie, le score rejoint l’en-tête du match. Cette animation est désactivée en mouvement réduit. Elle ne s’exécute pas lors d’une correction. Contrôler le trajet avec la navigation réelle sur téléphone.
  À vérifier sur un vrai téléphone : déplacer un but par sa poignée, le clavier des minutes.
