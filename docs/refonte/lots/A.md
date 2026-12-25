# Lot A : où ça en est

Fait : socle, interrupteur par club, Paramètres, Notifications (cloche), Indisponibilité, page introuvable, club suspendu, incident, connexion perdue, réponse Présent / Absent, envoyer une notification, réglages des notifications, licences et dépenses, abonnement, saison et Ballon d’or, réglages du club, identité et maillots, badges (admin), profil, connexion, inscription en quatre étapes, mot de passe, e-mail, choix du club, conditions, textes légaux, attente de validation, accueil avec la pelouse en 3D, « Mon avatar », espace gestionnaire.

Comparé à la maquette, écran par écran : écarts corrigés (aide au-dessus des champs, textes secondaires en gris, hauteurs de lignes, feuille « Installer l'appli », saison et abonnement visibles dans Paramètres). Chaque écran a son essai, sur deux tailles de téléphone : `test/architecture/nouveau_design/`.

Écarts gardés exprès : « Version du … acceptée pour le club » (un autre admin a pu accepter), « 1 avoir » au lieu de « 1 remboursement » (le mot se coupait en grand texte), description d'un badge sur plusieurs lignes.

À vérifier : la migration `nouveau_design_par_club` a marché sur une base d'essai réduite (interrupteur, signal, refus d'écriture à un joueur), elle n'est appliquée nulle part. **Elle doit passer avant la mise en ligne de l'appli** : l'appli lit cette colonne au démarrage. Rien n'a été vu sur un vrai téléphone.

Avatars : `supabase/migrations/20261225110000_avatars_des_joueurs.sql`, essai SQL vert (15 sur 15) sur une base locale, appliquée nulle part. Sans elle, l'accueil montre l'avatar de base et la ligne « Mon avatar » n'apparaît pas.

Connexion et gestionnaire suivent l'interrupteur du dernier club ouvert sur l'appareil. À décider le jour de la mise en ligne.
