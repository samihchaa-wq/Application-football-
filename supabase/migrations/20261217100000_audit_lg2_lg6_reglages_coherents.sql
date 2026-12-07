-- Audit de logique du 06/12/2026 : LG2 et LG6.
--
-- LG2 : « Liste d'attente : jour limite » et « heure limite » n'avaient
-- aucun effet visible : le +1 est donné au coup d'envoi à tous les présents
-- restés en attente. Les deux réglages sortent du catalogue ; la date de
-- référence interne reste J-1 à 12 h (valeurs par défaut, comportement
-- inchangé pour les clubs qui n'y avaient pas touché). Le mécanisme
-- « report / annulation / tout le monde rentre » (waitlist_passages_exempt)
-- est bien lu par le serveur : il est conservé.
--
-- LG3 (texte) : la durée du vote de l'Homme du match se compte depuis la
--   validation du résultat (la logique est dans la migration du thème
--   « Live, vote, saison »).
-- LG4 (défaut) : « Live : qui le pilote » vaut « coach et administrateurs »
--   par défaut, pour qu'un club sans coach puisse piloter.
--
-- LG6 : le barème des pronostics doit se tenir. Score exact >= bon écart de
-- buts >= un des deux scores >= bon vainqueur.
begin;

create or replace function private.club_rule_catalogue()
 RETURNS TABLE(key text, label text, description text, unit text, group_label text, default_value integer, min_value integer, max_value integer, sort_order integer)
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select * from (values
    ('features_open_days', 'Ouverture avant le match',
     'Combien de jours avant le coup d’envoi s’ouvrent les disponibilités, la composition et les pronostics.',
     'jours', 'Avant le match', 6, 1, 21, 10),
    ('features_open_hour', 'Heure d’ouverture',
     'Heure (en France) à laquelle ils s’ouvrent ce jour-là.',
     'h', 'Avant le match', 12, 0, 23, 20),
    ('prediction_close_minutes', 'Fermeture des pronostics',
     'Combien de minutes avant le coup d’envoi les pronostics se ferment (et le mode live s’ouvre).',
     'min', 'Pronostics', 15, 0, 240, 30),
    ('prediction_reminder_hour', 'Heure du rappel de pronostic',
     'Heure (en France) du rappel envoyé le jour du match à ceux qui n’ont pas pronostiqué.',
     'h', 'Pronostics', 16, 0, 23, 40),
    ('prediction_reminder_lead_minutes', 'Rappel avant un match tôt',
     'Si le match commence avant l’heure du rappel, le rappel part ce nombre de minutes avant la fermeture des pronostics.',
     'min', 'Pronostics', 60, 15, 600, 45),
    ('motm_window_hours', 'Durée du vote de l’Homme du match',
     'Combien d’heures après la validation du résultat le vote reste ouvert.',
     'h', 'Après le match', 24, 6, 168, 50),
    ('correction_window_hours', 'Délai de correction du résultat',
     'Combien d’heures après sa validation le résultat peut encore être corrigé.',
     'h', 'Après le match', 24, 1, 168, 60),
    ('show_crest_in_fixtures', 'Logo du club dans les affiches',
     'Afficher le logo du club à côté de son nom dans les affiches des matchs (calendrier, accueil). Désactivé : seul le nom apparaît.',
     'bool', 'Matchs', 1, 0, 1, 61),
    ('waitlist_mode', 'Liste d’attente : qui passe en premier',
     'Quand il y a plus de présents que de places : classement historique de l’équipe, ordre d’arrivée ou choix de l’administrateur. La priorité des +1 est un réglage indépendant.',
     'mode', 'Liste d’attente', 0, 0, 2, 65),
    ('waitlist_priority_enabled', 'Priorité des +1',
     'Si activé, les +1 gagnés cette saison donnent priorité dans les convocations automatiques. Désactivé : sélection selon le mode choisi. Les +1 continuent toujours à être attribués au coup d’envoi.',
     'bool', 'Liste d’attente', 1, 0, 1, 66),
    ('prediction_points_exact', 'Barème : score exact',
     'La cote du bon résultat est multipliée par ce nombre quand le score exact est trouvé. S’applique aussi aux matchs déjà joués.',
     '×', 'Barème des pronostics', 20, 0, 50, 90),
    ('prediction_points_goal_difference', 'Barème : bon écart de buts',
     'Bon vainqueur (ou match nul) avec le bon écart de buts, sans le score exact. S’applique aussi aux matchs déjà joués.',
     '×', 'Barème des pronostics', 15, 0, 50, 91),
    ('prediction_points_one_score', 'Barème : un des deux scores',
     'Bon vainqueur et le bon nombre de buts d’une des deux équipes. S’applique aussi aux matchs déjà joués.',
     '×', 'Barème des pronostics', 15, 0, 50, 92),
    ('prediction_points_winner', 'Barème : bon vainqueur seulement',
     'Bon vainqueur, sans autre précision juste. S’applique aussi aux matchs déjà joués.',
     '×', 'Barème des pronostics', 10, 0, 50, 93),
    ('notify_prediction_reminder', 'Notification : rappel de pronostic',
     'Rappeler le jour du match à ceux qui n’ont pas encore pronostiqué.',
     'bool', 'Notifications', 1, 0, 1, 39),
    ('notify_availability_open', 'Notification : disponibilités ouvertes',
     'Prévenir les joueurs quand ils peuvent dire s’ils sont disponibles pour un match.',
     'bool', 'Notifications', 1, 0, 1, 21),
    ('notify_availability_reminders', 'Notification : relances des disponibilités',
     'Relancer à J-3 et à J-1 ceux qui n’ont pas encore répondu.',
     'bool', 'Notifications', 1, 0, 1, 22),
    ('motm_self_vote', 'Homme du match : voter pour soi',
     'Autoriser un joueur à voter pour lui-même. Interdit par défaut.',
     'bool', 'Homme du match', 0, 0, 1, 51),
    ('notify_motm_open', 'Notification : vote de l’Homme du match',
     'Prévenir les votants quand le vote s’ouvre.',
     'bool', 'Notifications', 1, 0, 1, 52),
    ('notify_motm_result', 'Notification : résultat de l’Homme du match',
     'Annoncer le résultat du vote à l’équipe et au gagnant.',
     'bool', 'Notifications', 1, 0, 1, 53),
    ('notify_convocation', 'Notification : convocation et liste d’attente',
     'Prévenir un joueur quand il passe de la liste d’attente aux convoqués, ou l’inverse.',
     'bool', 'Notifications', 1, 0, 1, 66),
    ('notify_composition', 'Notification : composition publiée',
     'Prévenir les convoqués quand la composition est publiée.',
     'bool', 'Notifications', 1, 0, 1, 67),
    ('odds_mode', 'Cotes des pronostics',
     'Calculées automatiquement d’après les résultats du club, ou sans cotes : un pronostic rapporte alors seulement le multiplicateur du barème (score exact = 2 points par défaut). S’applique aux prochains matchs.',
     'mode', 'Cotes', 0, 0, 1, 94),
    ('odds_draw_factor', 'Cotes : poids du match nul',
     'Plus ce nombre est grand, plus la cote du match nul est haute (il rapporte plus de points). S’applique aux prochains matchs.',
     '×', 'Cotes', 15, 10, 30, 95),
    ('odds_form_memory_days', 'Cotes : mémoire de la forme',
     'Au bout de combien de jours un résultat compte deux fois moins dans la forme du moment de l’équipe. S’applique aux prochains matchs.',
     'jours', 'Cotes', 180, 30, 720, 96),
    ('odds_h2h_memory_days', 'Cotes : mémoire des confrontations',
     'Au bout de combien de jours un match contre le même adversaire compte deux fois moins. S’applique aux prochains matchs.',
     'jours', 'Cotes', 900, 90, 3600, 97),
    ('match_duration_minutes', 'Durée d’un match',
     'Temps de jeu prévu (90 min pour deux mi-temps de 45 min). Proposé pour chaque nouveau match et à l’ouverture du direct, modifiable à chaque match.',
     'min', 'Matchs', 90, 20, 120, 120),
    ('live_pilot_mode', 'Live : qui le pilote',
     'Le coach de la saison et les administrateurs (par défaut), ou le coach seulement.',
     'mode', 'Mode live', 1, 0, 1, 121),
    ('notify_live_kickoff', 'Notification : coup d’envoi et fin du match',
     'Pendant le direct, prévenir au coup d’envoi et au coup de sifflet final.',
     'bool', 'Notifications', 1, 0, 1, 122),
    ('notify_live_goals', 'Notification : buts en direct',
     'Pendant le direct, prévenir à chaque but marqué ou encaissé.',
     'bool', 'Notifications', 1, 0, 1, 123),
    ('notify_match_changes', 'Notification : match annulé ou déplacé',
     'Prévenir les membres quand un match est annulé ou change de date ou d’heure.',
     'bool', 'Notifications', 1, 0, 1, 124),
    ('notify_badges', 'Notification : badge débloqué',
     'Prévenir un joueur quand il gagne un badge.',
     'bool', 'Notifications', 1, 0, 1, 131),
    ('wrapped_stats_mask', 'Bilan de saison : statistiques affichées',
     'Choisir les statistiques du bilan : matchs, résultats, pourcentage de victoires, buts, Homme du match, matchs sans encaisser, postes et polyvalence, réactivité et badges. Une catégorie minimum.',
     'mask', 'Bilan de saison', 511, 1, 511, 132),
    ('wrapped_music', 'Bilan de saison : musique',
     'Jouer la musique pendant le bilan de fin de saison. Chaque joueur peut toujours couper le son.',
     'bool', 'Bilan de saison', 1, 0, 1, 132),
    ('notify_admin_signups', 'Notification : nouvelle inscription',
     'Prévenir les administrateurs quand un nouveau compte attend leur validation.',
     'bool', 'Notifications', 1, 0, 1, 140)
,
    ('live_substitutions', 'Direct : remplacements', 'Autoriser les remplacements et les salves pendant le direct. Les événements déjà enregistrés restent conservés.', 'bool', 'live', 1, 0, 1, 200),
    ('live_formation_changes', 'Direct : changer de dispositif', 'Autoriser le changement de dispositif et le repositionnement des joueurs pendant le direct.', 'bool', 'live', 1, 0, 1, 201),
    ('live_add_players', 'Direct : ajouter des joueurs', 'Autoriser les ajouts tardifs à la feuille du direct. Ils entrent sur le banc.', 'bool', 'live', 1, 0, 1, 202),
    ('live_remove_players', 'Direct : retirer du banc', 'Autoriser le retrait d’un joueur du banc pendant le direct.', 'bool', 'live', 1, 0, 1, 203),
    ('live_scorers', 'Direct : saisir les buteurs', 'Autoriser l’attribution des buts aux joueurs. Désactiver ne supprime aucune attribution existante ; le score reste saisissable.', 'bool', 'live', 1, 0, 1, 204),
    ('live_assists', 'Direct : saisir les passeurs', 'Proposer et enregistrer les passes décisives. Nécessite la saisie des buteurs ; les anciennes passes sont conservées.', 'bool', 'live', 1, 0, 1, 205),
    ('live_own_goals', 'Direct : CSC adverses', 'Autoriser l’attribution d’un but à un contre-son-camp adverse. Le score reste saisissable sans attribution.', 'bool', 'live', 1, 0, 1, 206),
    ('live_event_deletion', 'Direct : corriger par suppression', 'Autoriser la suppression d’un événement et la diminution du score. Les ajouts restent possibles.', 'bool', 'live', 1, 0, 1, 207),
    ('live_restart', 'Direct : recommencer le match', 'Autoriser la commande de remise à zéro du direct, toujours soumise à confirmation et impossible après export.', 'bool', 'live', 1, 0, 1, 208),
    ('live_takeover', 'Direct : reprendre la main', 'Autoriser un coach habilité à reprendre la main à un autre téléphone. Le pilote unique et les contrôles de rôle restent obligatoires.', 'bool', 'live', 1, 0, 1, 209),
    ('live_pause', 'Direct : mettre le chrono en pause', 'Autoriser les pauses manuelles du chrono. La reprise et les commandes de mi-temps et de fin restent disponibles.', 'bool', 'live', 1, 0, 1, 210),
    ('live_show_playing_time', 'Direct : temps de jeu affichés', 'Afficher les minutes de jeu près du prénom sur le terrain du coach. Le calcul et l’historique sont toujours conservés.', 'bool', 'live', 1, 0, 1, 211),
    ('live_show_bench_counts', 'Direct : compteurs de passages', 'Afficher les repères de passages sur le banc et sur le terrain du coach. Aucun compteur enregistré n’est effacé.', 'bool', 'live', 1, 0, 1, 212),
    ('live_next_out', 'Direct : suggérer les prochaines sorties', 'Colorer les prénoms des joueurs proposés à la prochaine rotation. Le coach garde le choix des remplacements.', 'bool', 'live', 1, 0, 1, 213),
    ('live_names_only', 'Direct : prénoms sans portraits', 'Sur le tableau du coach, afficher les prénoms à la place des portraits sur le terrain et le banc.', 'bool', 'live', 0, 0, 1, 214),
    ('live_journal_expanded', 'Direct : journal du coach déplié', 'Ouvrir par défaut le journal complet du coach. Il peut toujours le replier pendant le match.', 'bool', 'live', 0, 0, 1, 215),
    ('live_substitution_colors', 'Direct : couleurs des salves', 'Colorer les salves du journal et les compteurs de passages. Les repères restent lisibles sans couleurs.', 'bool', 'live', 1, 0, 1, 216),
    ('composition_simulation', 'Composition : aide à la simulation', 'Proposer à l’administrateur une composition simulée. La sélection et l’enregistrement manuels restent disponibles.', 'bool', 'composition', 1, 0, 1, 217),
    ('composition_video', 'Composition : animation vidéo', 'Proposer l’animation de présentation aux joueurs et aux administrateurs. La composition fixe reste visible.', 'bool', 'composition', 1, 0, 1, 218),
    ('composition_video_autoplay', 'Vidéo : lancement automatique', 'Lancer la vidéo à la première visite après publication. Si coupé, la vidéo reste consultable avec son bouton.', 'bool', 'composition', 1, 0, 1, 219),
    ('composition_video_notification_replay', 'Vidéo : rejouer depuis la notification', 'Relancer une vidéo déjà vue si la composition est ouverte depuis sa notification. Dépend du lancement automatique.', 'bool', 'composition', 1, 0, 1, 220),
    ('notify_availability_j3', 'Relance disponibilité à J-3', 'Envoyer la relance à trois jours du match. Dépend aussi de l’interrupteur général des relances de disponibilité.', 'bool', 'squad', 1, 0, 1, 221),
    ('notify_availability_j1', 'Relance disponibilité à J-1', 'Envoyer la relance la veille du match. Dépend aussi de l’interrupteur général des relances de disponibilité.', 'bool', 'squad', 1, 0, 1, 222),
    ('notify_live_full_time', 'Notification : fin du direct', 'Annoncer la fin du match. Dépend aussi de l’interrupteur coup d’envoi et fin du match.', 'bool', 'live', 1, 0, 1, 223),
    ('notify_live_goal_us', 'Notification : buts marqués', 'Notifier les buts du club. Dépend aussi de l’interrupteur des buts en direct.', 'bool', 'live', 1, 0, 1, 224),
    ('notify_live_goal_them', 'Notification : buts encaissés', 'Notifier les buts adverses. Dépend aussi de l’interrupteur des buts en direct.', 'bool', 'live', 1, 0, 1, 225),
    ('notify_match_cancelled', 'Notification : annulation', 'Notifier les annulations de matchs. Dépend aussi de l’interrupteur match annulé ou déplacé.', 'bool', 'matches', 1, 0, 1, 226),
    ('notify_match_rescheduled_date', 'Notification : changement de date', 'Notifier les changements de date des matchs. Dépend aussi de l’interrupteur match annulé ou déplacé.', 'bool', 'matches', 1, 0, 1, 227),
    ('notify_match_rescheduled_time', 'Notification : changement d’horaire', 'Notifier les changements d’heure des matchs. Dépend aussi de l’interrupteur match annulé ou déplacé.', 'bool', 'matches', 1, 0, 1, 228),
    ('notify_convocation_promoted', 'Notification : promotion en convoqué', 'Notifier le passage de la liste d’attente aux convoqués. Dépend aussi de l’interrupteur convocation et liste d’attente.', 'bool', 'squad', 1, 0, 1, 229),
    ('notify_convocation_demoted', 'Notification : passage en attente', 'Notifier le passage des convoqués à la liste d’attente. Dépend aussi de l’interrupteur convocation et liste d’attente.', 'bool', 'squad', 1, 0, 1, 230),
    ('notify_motm_winner', 'Homme du match : notification au gagnant', 'Envoyer le message personnel au gagnant. L’annonce générale dépend du réglage résultat de l’Homme du match.', 'bool', 'rewards', 1, 0, 1, 231)
  ) as catalogue(key, label, description, unit, group_label,
                 default_value, min_value, max_value, sort_order);
$function$;

delete from private.club_rules
where key in ('waitlist_cutoff_days', 'waitlist_cutoff_hour');

create or replace function private.waitlist_credit_cutoff(p_kickoff timestamp with time zone)
 returns timestamp with time zone
 language sql
 stable
 set search_path to ''
as $function$
  -- J-1 à 12 h (heure de Paris), valeur fixe depuis le retrait des réglages.
  select (
    ((p_kickoff at time zone 'Europe/Paris')::date - 1)
    + make_interval(hours => 12)
  ) at time zone 'Europe/Paris';
$function$;

create or replace function public.admin_set_club_rule(p_key text, p_value integer)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_rule record;
  v_chain constant text[] := array[
    'prediction_points_exact', 'prediction_points_goal_difference',
    'prediction_points_one_score', 'prediction_points_winner'];
  v_pos integer;
  v_new integer;
  v_other integer;
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;

  select * into v_rule from private.club_rule_catalogue() catalogue
  where catalogue.key = p_key;
  if not found then
    raise exception 'Règle inconnue.' using errcode = '22023';
  end if;

  if p_value is not null
     and (p_value < v_rule.min_value or p_value > v_rule.max_value) then
    raise exception 'Valeur hors limites (% à %).', v_rule.min_value, v_rule.max_value
      using errcode = '22023';
  end if;

  -- Barème : chaque niveau vaut au moins celui du dessous.
  v_pos := array_position(v_chain, p_key);
  if v_pos is not null then
    v_new := coalesce(p_value, v_rule.default_value);
    if v_pos > 1 then
      v_other := private.club_rule(v_chain[v_pos - 1]);
      if v_new > v_other then
        raise exception 'Le barème doit rester dans l’ordre : score exact, bon écart de buts, un des deux scores, bon vainqueur (du plus au moins de points). Cette valeur dépasse le niveau du dessus (%).', v_other
          using errcode = '22023';
      end if;
    end if;
    if v_pos < array_length(v_chain, 1) then
      v_other := private.club_rule(v_chain[v_pos + 1]);
      if v_new < v_other then
        raise exception 'Le barème doit rester dans l’ordre : score exact, bon écart de buts, un des deux scores, bon vainqueur (du plus au moins de points). Cette valeur est sous le niveau du dessous (%).', v_other
          using errcode = '22023';
      end if;
    end if;
  end if;

  if p_value is null then
    delete from private.club_rules
    where key = p_key and club_id = (select private.current_club_id());
  else
    insert into private.club_rules (key, value, updated_at, updated_by)
    values (p_key, p_value, now(), (select private.uid()))
    on conflict (club_id, key) do update
    set value = excluded.value,
        updated_at = excluded.updated_at,
        updated_by = excluded.updated_by;
  end if;

  return public.get_club_rules();
end;
$function$;

commit;
