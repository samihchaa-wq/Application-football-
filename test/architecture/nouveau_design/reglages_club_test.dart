// Les photos d'aujourd'hui : Réglages du club. La liste des règles vient du catalogue de l'appli.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/admin/presentation/club_settings_page.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';

import 'photo_outils.dart';

const _regles = <ClubRule>[
  ClubRule(
      key: 'features_open_days',
      label: 'Ouverture avant le match',
      description:
          'Combien de jours avant le coup d’envoi s’ouvrent les disponibilités, la composition et les pronostics.',
      unit: 'jours',
      group: 'Avant le match',
      defaultValue: 6,
      min: 1,
      max: 21,
      value: 6),
  ClubRule(
      key: 'features_open_hour',
      label: 'Heure d’ouverture',
      description: 'Heure (en France) à laquelle ils s’ouvrent ce jour-là.',
      unit: 'h',
      group: 'Avant le match',
      defaultValue: 12,
      min: 0,
      max: 23,
      value: 12),
  ClubRule(
      key: 'notify_availability_open',
      label: 'Notification : disponibilités ouvertes',
      description:
          'Prévenir les joueurs quand ils peuvent dire s’ils sont disponibles pour un match.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_availability_reminders',
      label: 'Notification : relances des disponibilités',
      description: 'Relancer à J-3 et à J-1 ceux qui n’ont pas encore répondu.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'prediction_close_minutes',
      label: 'Fermeture des pronostics',
      description:
          'Combien de minutes avant le coup d’envoi les pronostics se ferment (et le mode live s’ouvre).',
      unit: 'min',
      group: 'Pronostics',
      defaultValue: 15,
      min: 0,
      max: 240,
      value: 15),
  ClubRule(
      key: 'notify_prediction_reminder',
      label: 'Notification : rappel de pronostic',
      description:
          'Rappeler le jour du match à ceux qui n’ont pas encore pronostiqué.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'prediction_reminder_hour',
      label: 'Heure du rappel de pronostic',
      description:
          'Heure (en France) du rappel envoyé le jour du match à ceux qui n’ont pas pronostiqué.',
      unit: 'h',
      group: 'Pronostics',
      defaultValue: 16,
      min: 0,
      max: 23,
      value: 16),
  ClubRule(
      key: 'prediction_reminder_lead_minutes',
      label: 'Rappel avant un match tôt',
      description:
          'Si le match commence avant l’heure du rappel, le rappel part ce nombre de minutes avant la fermeture des pronostics.',
      unit: 'min',
      group: 'Pronostics',
      defaultValue: 60,
      min: 15,
      max: 600,
      value: 60),
  ClubRule(
      key: 'motm_window_hours',
      label: 'Durée du vote de l’Homme du match',
      description:
          'Combien d’heures après la validation du résultat le vote reste ouvert.',
      unit: 'h',
      group: 'Après le match',
      defaultValue: 24,
      min: 6,
      max: 168,
      value: 24),
  ClubRule(
      key: 'motm_self_vote',
      label: 'Homme du match : voter pour soi',
      description:
          'Autoriser un joueur à voter pour lui-même. Interdit par défaut.',
      unit: 'bool',
      group: 'Homme du match',
      defaultValue: 0,
      min: 0,
      max: 1,
      value: 0),
  ClubRule(
      key: 'notify_motm_open',
      label: 'Notification : vote de l’Homme du match',
      description: 'Prévenir les votants quand le vote s’ouvre.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_motm_result',
      label: 'Notification : résultat de l’Homme du match',
      description: 'Annoncer le résultat du vote à l’équipe et au gagnant.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'correction_window_hours',
      label: 'Délai de correction du résultat',
      description:
          'Combien d’heures après sa validation le résultat peut encore être corrigé.',
      unit: 'h',
      group: 'Après le match',
      defaultValue: 24,
      min: 1,
      max: 168,
      value: 24),
  ClubRule(
      key: 'show_crest_in_fixtures',
      label: 'Logo du club dans les affiches',
      description:
          'Afficher le logo du club à côté de son nom dans les affiches des matchs (calendrier, accueil). Désactivé : seul le nom apparaît.',
      unit: 'bool',
      group: 'Matchs',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'waitlist_mode',
      label: 'Liste d’attente : qui passe en premier',
      description:
          'Quand il y a plus de présents que de places : classement historique de l’équipe, ordre d’arrivée ou choix de l’administrateur. La priorité des +1 est un réglage indépendant.',
      unit: 'mode',
      group: 'Liste d’attente',
      defaultValue: 0,
      min: 0,
      max: 2,
      value: 0),
  ClubRule(
      key: 'notify_convocation',
      label: 'Notification : convocation et liste d’attente',
      description:
          'Prévenir un joueur quand il passe de la liste d’attente aux convoqués, ou l’inverse.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'waitlist_priority_enabled',
      label: 'Priorité des +1',
      description:
          'Si activé, les +1 gagnés cette saison donnent priorité dans les convocations automatiques. Désactivé : sélection selon le mode choisi. Les +1 continuent toujours à être attribués au coup d’envoi.',
      unit: 'bool',
      group: 'Liste d’attente',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_composition',
      label: 'Notification : composition publiée',
      description: 'Prévenir les convoqués quand la composition est publiée.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'prediction_points_exact',
      label: 'Barème : score exact',
      description:
          'La cote du bon résultat est multipliée par ce nombre quand le score exact est trouvé. S’applique aussi aux matchs déjà joués.',
      unit: '×',
      group: 'Barème des pronostics',
      defaultValue: 20,
      min: 0,
      max: 50,
      value: 20),
  ClubRule(
      key: 'prediction_points_goal_difference',
      label: 'Barème : bon écart de buts',
      description:
          'Bon vainqueur (ou match nul) avec le bon écart de buts, sans le score exact. S’applique aussi aux matchs déjà joués.',
      unit: '×',
      group: 'Barème des pronostics',
      defaultValue: 15,
      min: 0,
      max: 50,
      value: 15),
  ClubRule(
      key: 'prediction_points_one_score',
      label: 'Barème : un des deux scores',
      description:
          'Bon vainqueur et le bon nombre de buts d’une des deux équipes. S’applique aussi aux matchs déjà joués.',
      unit: '×',
      group: 'Barème des pronostics',
      defaultValue: 15,
      min: 0,
      max: 50,
      value: 15),
  ClubRule(
      key: 'prediction_points_winner',
      label: 'Barème : bon vainqueur seulement',
      description:
          'Bon vainqueur, sans autre précision juste. S’applique aussi aux matchs déjà joués.',
      unit: '×',
      group: 'Barème des pronostics',
      defaultValue: 10,
      min: 0,
      max: 50,
      value: 10),
  ClubRule(
      key: 'odds_mode',
      label: 'Cotes des pronostics',
      description:
          'Calculées automatiquement d’après les résultats du club, ou sans cotes : un pronostic rapporte alors seulement le multiplicateur du barème (score exact = 200 points par défaut, affichés sur une base 100). S’applique aux prochains matchs.',
      unit: 'mode',
      group: 'Cotes',
      defaultValue: 0,
      min: 0,
      max: 1,
      value: 0),
  ClubRule(
      key: 'odds_draw_factor',
      label: 'Cotes : poids du match nul',
      description:
          'Plus ce nombre est grand, plus la cote du match nul est haute (il rapporte plus de points). S’applique aux prochains matchs.',
      unit: '×',
      group: 'Cotes',
      defaultValue: 15,
      min: 10,
      max: 30,
      value: 15),
  ClubRule(
      key: 'odds_form_memory_days',
      label: 'Cotes : mémoire de la forme',
      description:
          'Au bout de combien de jours un résultat compte deux fois moins dans la forme du moment de l’équipe. S’applique aux prochains matchs.',
      unit: 'jours',
      group: 'Cotes',
      defaultValue: 180,
      min: 30,
      max: 720,
      value: 180),
  ClubRule(
      key: 'odds_h2h_memory_days',
      label: 'Cotes : mémoire des confrontations',
      description:
          'Au bout de combien de jours un match contre le même adversaire compte deux fois moins. S’applique aux prochains matchs.',
      unit: 'jours',
      group: 'Cotes',
      defaultValue: 900,
      min: 90,
      max: 3600,
      value: 900),
  ClubRule(
      key: 'match_duration_minutes',
      label: 'Durée d’un match',
      description:
          'Temps de jeu prévu (90 min pour deux mi-temps de 45 min). Proposé pour chaque nouveau match et à l’ouverture du direct, modifiable à chaque match.',
      unit: 'min',
      group: 'Matchs',
      defaultValue: 90,
      min: 20,
      max: 120,
      value: 90),
  ClubRule(
      key: 'live_pilot_mode',
      label: 'Live : qui le pilote',
      description:
          'Le coach de la saison et les administrateurs (par défaut), ou le coach seulement.',
      unit: 'mode',
      group: 'Mode live',
      defaultValue: 1,
      min: 0,
      max: 3,
      value: 1),
  ClubRule(
      key: 'notify_live_kickoff',
      label: 'Notification : coup d’envoi et fin du match',
      description:
          'Pendant le direct, prévenir au coup d’envoi et au coup de sifflet final.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_live_goals',
      label: 'Notification : buts en direct',
      description:
          'Pendant le direct, prévenir à chaque but marqué ou encaissé.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_match_changes',
      label: 'Notification : match annulé ou déplacé',
      description:
          'Prévenir les membres quand un match est annulé ou change de date ou d’heure.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_badges',
      label: 'Notification : badge débloqué',
      description: 'Prévenir un joueur quand il gagne un badge.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'wrapped_music',
      label: 'Bilan de saison : musique',
      description:
          'Jouer la musique pendant le bilan de fin de saison. Chaque joueur peut toujours couper le son.',
      unit: 'bool',
      group: 'Bilan de saison',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'wrapped_stats_mask',
      label: 'Bilan de saison : statistiques affichées',
      description:
          'Choisir les statistiques du bilan : matchs, résultats, pourcentage de victoires, buts, Homme du match, matchs sans encaisser, postes et polyvalence, réactivité et badges. Une catégorie minimum.',
      unit: 'mask',
      group: 'Bilan de saison',
      defaultValue: 511,
      min: 1,
      max: 511,
      value: 511),
  ClubRule(
      key: 'year_wrapped_open_now',
      label: 'Récap de l’année : ouvrir dès maintenant',
      description:
          'Rend le récap de l’année en cours visible tout de suite, même s’il reste des matchs à jouer. Il se met à jour après chaque compte rendu de match. Désactivé : il s’ouvre après le dernier match de l’année.',
      unit: 'bool',
      group: 'Bilan de saison',
      defaultValue: 0,
      min: 0,
      max: 1,
      value: 0),
  ClubRule(
      key: 'year_ceremony_enabled',
      label: 'Cérémonie Ballon d’or',
      description:
          'Active la cérémonie : chaque joueur vote pour les nominés des catégories que tu crées. Désactivé par défaut.',
      unit: 'bool',
      group: 'Bilan de saison',
      defaultValue: 0,
      min: 0,
      max: 1,
      value: 0),
  ClubRule(
      key: 'year_ceremony_days',
      label: 'Cérémonie : durée du vote',
      description:
          'Combien de jours le vote reste ouvert. L’administrateur peut aussi clôturer plus tôt.',
      unit: 'jours',
      group: 'Bilan de saison',
      defaultValue: 7,
      min: 1,
      max: 30,
      value: 7),
  ClubRule(
      key: 'year_ceremony_end_hour',
      label: 'Cérémonie : heure de fin du vote',
      description:
          'Heure (en France) à laquelle le vote se termine et les résultats sont dévoilés.',
      unit: 'h',
      group: 'Bilan de saison',
      defaultValue: 20,
      min: 0,
      max: 23,
      value: 20),
  ClubRule(
      key: 'notify_admin_signups',
      label: 'Notification : nouvelle inscription',
      description:
          'Prévenir les administrateurs quand un nouveau compte attend leur validation.',
      unit: 'bool',
      group: 'Notifications',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_substitutions',
      label: 'Direct : remplacements',
      description:
          'Autoriser les remplacements et les salves pendant le direct. Les événements déjà enregistrés restent conservés.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_formation_changes',
      label: 'Direct : changer de dispositif',
      description:
          'Autoriser le changement de dispositif et le repositionnement des joueurs pendant le direct.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_add_players',
      label: 'Direct : ajouter des joueurs',
      description:
          'Autoriser les ajouts tardifs à la feuille du direct. Ils entrent sur le banc.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_remove_players',
      label: 'Direct : retirer du banc',
      description:
          'Autoriser le retrait d’un joueur du banc pendant le direct.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_scorers',
      label: 'Direct : saisir les buteurs',
      description:
          'Autoriser l’attribution des buts aux joueurs. Désactiver ne supprime aucune attribution existante ; le score reste saisissable.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_assists',
      label: 'Direct : saisir les passeurs',
      description:
          'Proposer et enregistrer les passes décisives. Nécessite la saisie des buteurs ; les anciennes passes sont conservées.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_own_goals',
      label: 'Direct : CSC adverses',
      description:
          'Autoriser l’attribution d’un but à un contre-son-camp adverse. Le score reste saisissable sans attribution.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_event_deletion',
      label: 'Direct : corriger par suppression',
      description:
          'Autoriser la suppression d’un événement et la diminution du score. Les ajouts restent possibles.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_restart',
      label: 'Direct : recommencer le match',
      description:
          'Autoriser la commande de remise à zéro du direct, toujours soumise à confirmation et impossible après export.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_takeover',
      label: 'Direct : reprendre la main',
      description:
          'Autoriser un coach habilité à reprendre la main à un autre téléphone. Le pilote unique et les contrôles de rôle restent obligatoires.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_pause',
      label: 'Direct : mettre le chrono en pause',
      description:
          'Autoriser les pauses manuelles du chrono. La reprise et les commandes de mi-temps et de fin restent disponibles.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_show_playing_time',
      label: 'Direct : temps de jeu affichés',
      description:
          'Afficher les minutes de jeu près du prénom sur le terrain du coach. Le calcul et l’historique sont toujours conservés.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_show_bench_counts',
      label: 'Direct : compteurs de passages',
      description:
          'Afficher les repères de passages sur le banc et sur le terrain du coach. Aucun compteur enregistré n’est effacé.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_next_out',
      label: 'Direct : suggérer les prochaines sorties',
      description:
          'Colorer les prénoms des joueurs proposés à la prochaine rotation. Le coach garde le choix des remplacements.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'live_names_only',
      label: 'Direct : prénoms sans portraits',
      description:
          'Sur le tableau du coach, afficher les prénoms à la place des portraits sur le terrain et le banc.',
      unit: 'bool',
      group: 'live',
      defaultValue: 0,
      min: 0,
      max: 1,
      value: 0),
  ClubRule(
      key: 'live_journal_expanded',
      label: 'Direct : journal du coach déplié',
      description:
          'Ouvrir par défaut le journal complet du coach. Il peut toujours le replier pendant le match.',
      unit: 'bool',
      group: 'live',
      defaultValue: 0,
      min: 0,
      max: 1,
      value: 0),
  ClubRule(
      key: 'live_substitution_colors',
      label: 'Direct : couleurs des salves',
      description:
          'Colorer les salves du journal et les compteurs de passages. Les repères restent lisibles sans couleurs.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'composition_simulation',
      label: 'Composition : aide à la simulation',
      description:
          'Proposer à l’administrateur une composition simulée. La sélection et l’enregistrement manuels restent disponibles.',
      unit: 'bool',
      group: 'composition',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'composition_video',
      label: 'Composition : animation vidéo',
      description:
          'Proposer l’animation de présentation aux joueurs et aux administrateurs. La composition fixe reste visible.',
      unit: 'bool',
      group: 'composition',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'composition_video_autoplay',
      label: 'Vidéo : lancement automatique',
      description:
          'Lancer la vidéo à la première visite après publication. Si coupé, la vidéo reste consultable avec son bouton.',
      unit: 'bool',
      group: 'composition',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'composition_video_notification_replay',
      label: 'Vidéo : rejouer depuis la notification',
      description:
          'Relancer une vidéo déjà vue si la composition est ouverte depuis sa notification. Dépend du lancement automatique.',
      unit: 'bool',
      group: 'composition',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_availability_j3',
      label: 'Relance disponibilité à J-3',
      description:
          'Envoyer la relance à trois jours du match. Dépend aussi de l’interrupteur général des relances de disponibilité.',
      unit: 'bool',
      group: 'squad',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_availability_j1',
      label: 'Relance disponibilité à J-1',
      description:
          'Envoyer la relance la veille du match. Dépend aussi de l’interrupteur général des relances de disponibilité.',
      unit: 'bool',
      group: 'squad',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_live_full_time',
      label: 'Notification : fin du direct',
      description:
          'Annoncer la fin du match. Dépend aussi de l’interrupteur coup d’envoi et fin du match.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_live_goal_us',
      label: 'Notification : buts marqués',
      description:
          'Notifier les buts du club. Dépend aussi de l’interrupteur des buts en direct.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_live_goal_them',
      label: 'Notification : buts encaissés',
      description:
          'Notifier les buts adverses. Dépend aussi de l’interrupteur des buts en direct.',
      unit: 'bool',
      group: 'live',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_match_cancelled',
      label: 'Notification : annulation',
      description:
          'Notifier les annulations de matchs. Dépend aussi de l’interrupteur match annulé ou déplacé.',
      unit: 'bool',
      group: 'matches',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_match_rescheduled_date',
      label: 'Notification : changement de date',
      description:
          'Notifier les changements de date des matchs. Dépend aussi de l’interrupteur match annulé ou déplacé.',
      unit: 'bool',
      group: 'matches',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_match_rescheduled_time',
      label: 'Notification : changement d’horaire',
      description:
          'Notifier les changements d’heure des matchs. Dépend aussi de l’interrupteur match annulé ou déplacé.',
      unit: 'bool',
      group: 'matches',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_convocation_promoted',
      label: 'Notification : promotion en convoqué',
      description:
          'Notifier le passage de la liste d’attente aux convoqués. Dépend aussi de l’interrupteur convocation et liste d’attente.',
      unit: 'bool',
      group: 'squad',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_convocation_demoted',
      label: 'Notification : passage en attente',
      description:
          'Notifier le passage des convoqués à la liste d’attente. Dépend aussi de l’interrupteur convocation et liste d’attente.',
      unit: 'bool',
      group: 'squad',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
  ClubRule(
      key: 'notify_motm_winner',
      label: 'Homme du match : notification au gagnant',
      description:
          'Envoyer le message personnel au gagnant. L’annonce générale dépend du réglage résultat de l’Homme du match.',
      unit: 'bool',
      group: 'rewards',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1),
];

class _Club implements ClubRepository {
  _Club(this.fin, {this.coupe = false});
  final DateTime fin;

  /// Le club qui a tout éteint.
  final bool coupe;
  late List<ClubRule> regles = [
    for (final r in _regles)
      coupe &&
              const {'waitlist_priority_enabled', 'composition_video'}
                  .contains(r.key)
          ? _avec(r, 0)
          : r,
  ];
  @override
  Future<Club> fetchMyClub() async => Club(
      id: 'c',
      name: 'Étoile Sportive de Valbrume-Tilleuls',
      shortName: 'ES Valbrume',
      inviteCode: 'ABCDEFGH',
      inviteCodeExpiresAt: fin);
  @override
  Future<ClubModules> fetchModules() async =>
      coupe ? const ClubModules.allDisabled() : const ClubModules.allEnabled();
  @override
  Future<List<ClubRule>> fetchRules() async => regles;
  @override
  Future<List<ClubRule>> setRule(String key, int? value) async =>
      regles = [for (final r in regles) r.key == key ? _avec(r, value!) : r];
  @override
  Future<String?> fetchHomeAddress() async =>
      'Stade des Tilleuls, 4 rue du Lavoir';
  @override
  Future<int> fetchUsualSquadSize() async => 14;
  @override
  Future<ClubContact> fetchContact() async =>
      const ClubContact(contactName: 'Franck Morel', email: 'club@exemple.fr');
  @override
  String? logoUrl(Club club) => null;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

ClubRule _avec(ClubRule r, int valeur) => ClubRule(
      key: r.key,
      label: r.label,
      description: r.description,
      unit: r.unit,
      group: r.group,
      defaultValue: r.defaultValue,
      min: r.min,
      max: r.max,
      value: valeur,
    );

class _Membres implements RosterRepository {
  @override
  Future<List<LinkableProfile>> fetchLinkableProfiles() async => [
        for (final n in const [
          'Baptiste Lorrain',
          'Corentin Faure',
          'Karim Benali',
          'Margaux Petit',
          'Rayan Amar',
        ])
          LinkableProfile(
            id: n,
            firstName: '',
            lastName: '',
            surnom: n,
            username: n,
          ),
      ];
  @override
  Future<Set<String>> fetchLivePilotMembers() async => {'Karim Benali'};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  photographie('reglages', (t) async {
    Future<void> prend(String nom, String? ouvert, double h,
        {bool expire = false, bool coupe = false}) async {
      telephone(t, h);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(appli(
          ClubSettingsPage(key: ValueKey(nom), openSection: ouvert),
          onglet: 0,
          reglages: <Override>[
            rosterRepositoryProvider.overrideWithValue(_Membres()),
            clubRepositoryProvider.overrideWithValue(_Club(
              expire ? DateTime(2026, 11, 2, 12) : DateTime(2027, 1, 23, 12),
              coupe: coupe,
            )),
          ]));
      await attends(t);
      await photo(t, nom);
    }

    await prend('reglages', null, nouveau ? 1900 : 852);
    if (nouveau) {
      // Même si le serveur renvoie tout le catalogue, seuls les sept
      // paramètres, les cinq modules et la taille de l'effectif restent.
      const gardes = {
        'features_open_days',
        'waitlist_mode',
        'waitlist_priority_enabled',
        'match_duration_minutes',
        'composition_video',
        'live_pilot_mode',
        'motm_window_hours',
      };
      for (final regle in _regles) {
        expect(
          find.byKey(ValueKey('club-rule-${regle.key}')),
          gardes.contains(regle.key) ? findsOneWidget : findsNothing,
          reason: regle.key,
        );
      }
      expect(find.byKey(const Key('club-usual-squad-size')), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) {
            final key = w.key;
            return key is ValueKey<String> &&
                key.value.startsWith('club-module-');
          },
        ),
        findsNWidgets(5),
      );
    }
    if (!nouveau) {
      await prend('reglages-convocations', 'squad', 1500);
      await prend('reglages-matchs', 'matches', 1500);
      await prend('reglages-live', 'live', 2600);
      await prend('reglages-pronostics', 'predictions', 2200);
      await prend('reglages-recompenses', 'rewards', 1900);
    }
    await prend('reglages-coordonnees', 'contact', 1300);
    await prend('reglages-invitation', 'members', 1900);
    await prend('invitation-perimee', 'members', 1100, expire: true);
  });

  photographie('réglages, une partie après l’autre', (t) async {
    if (!nouveau) return;
    Future<void> prend({bool coupe = false}) async {
      telephone(t);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(appli(
        const ClubSettingsPage(),
        onglet: 0,
        reglages: <Override>[
          rosterRepositoryProvider.overrideWithValue(_Membres()),
          clubRepositoryProvider.overrideWithValue(
            _Club(DateTime(2027, 1, 23, 12), coupe: coupe),
          ),
        ],
      ));
      await attends(t);
    }

    Future<void> va(String titre) async {
      await t.scrollUntilVisible(
        find.text(titre),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(t.element(find.text(titre)));
      await t.pump();
    }

    Future<void> touche(Finder f) async {
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await attends(t);
    }

    await prend();
    await va('Convocations');
    await photo(t, 'reglages-convocations');
    await touche(find.text('Liste d’attente'));
    await photo(t, 'reglages-attente');
    feuilleBoutons(t, 361);
    await touche(find.text('Fermer'));

    await prend();
    await va('Matchs');
    await photo(t, 'reglages-matchs');
    await touche(find.text('Qui pilote le live'));
    await photo(t, 'reglages-pilote');
    feuilleBoutons(t, 348);
    await touche(find.text('Coach et personnes choisies'));
    await photo(t, 'reglages-personnes');
    feuilleBoutons(t, 431);
    await touche(find.text('Annuler'));
    expect(find.text('Personnes choisies'), findsOneWidget);
    expect(find.text('Karim Benali'), findsOneWidget);

    await prend();
    await va('Jeux et récompenses');
    await photo(t, 'reglages-jeux');

    // Un club qui coupe tout : ce qui dépendait d'un réglage disparaît.
    await prend(coupe: true);
    await va('Matchs');
    await photo(t, 'reglages-minimum');
    for (final parti in [
      'Qui pilote le live',
      'Durée du vote',
      'Catalogue des badges',
    ]) {
      expect(find.text(parti, skipOffstage: false), findsNothing);
    }
    await prend();
    await touche(find.text('Adresse du terrain'));
    await photo(t, 'reglages-terrain');
    feuilleBoutons(t, 262);
  });
}
