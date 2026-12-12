-- Cérémonie de fin d'année (Ballon d'or) : un vote distinct du récap, activé par club (réglage « Cérémonie de fin d'année », désactivé par
-- défaut). Votes secrets, résultats dévoilés à la clôture.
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
     'Calculées automatiquement d’après les résultats du club, ou sans cotes : un pronostic rapporte alors seulement le multiplicateur du barème (score exact = 200 points par défaut, affichés sur une base 100). S’applique aux prochains matchs.',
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
    ('year_wrapped_open_now', 'Récap de l’année : ouvrir dès maintenant',
     'Rend le récap de l’année en cours visible tout de suite, même s’il reste des matchs à jouer. Il se met à jour après chaque compte rendu de match. Désactivé : il s’ouvre après le dernier match de l’année.',
     'bool', 'Bilan de saison', 0, 0, 1, 133),
    ('year_ceremony_enabled', 'Cérémonie Ballon d’or',
     'Active la cérémonie : chaque joueur vote pour les nominés des catégories que tu crées. Désactivé par défaut.',
     'bool', 'Bilan de saison', 0, 0, 1, 134),
    ('year_ceremony_days', 'Cérémonie : durée du vote',
     'Combien de jours le vote reste ouvert. L’administrateur peut aussi clôturer plus tôt.',
     'jours', 'Bilan de saison', 7, 1, 30, 135),
    ('year_ceremony_end_hour', 'Cérémonie : heure de fin du vote',
     'Heure (en France) à laquelle le vote se termine et les résultats sont dévoilés.',
     'h', 'Bilan de saison', 20, 0, 23, 136),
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

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------
create table public.year_ceremony (
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  year integer not null,
  opened_at timestamptz not null default now(),
  closed_at timestamptz,
  open_notified_at timestamptz,
  results_notified_at timestamptz,
  primary key (club_id, year)
);
create table public.year_ceremony_votes (
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  year integer not null,
  category text not null,
  voter_profile_id uuid not null references public.profiles(id) on delete cascade,
  candidate_profile_id uuid not null references public.profiles(id) on delete cascade,
  voted_at timestamptz not null default now(),
  primary key (club_id, year, category, voter_profile_id)
);
create index year_ceremony_votes_club_id_idx on public.year_ceremony_votes (club_id);
create index year_ceremony_votes_voter_idx on public.year_ceremony_votes (voter_profile_id);
create index year_ceremony_votes_candidate_idx on public.year_ceremony_votes (candidate_profile_id);
-- Joueurs que l'administrateur désigne pour la catégorie « +40 ans » (aucune
-- date de naissance n'est conservée dans l'application).
create table public.year_ceremony_over40 (
  club_id uuid not null default private.current_club_id()
    references public.clubs(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  primary key (club_id, profile_id)
);
create index year_ceremony_over40_club_id_idx on public.year_ceremony_over40 (club_id);
create index year_ceremony_over40_profile_idx on public.year_ceremony_over40 (profile_id);

-- Tables fermées : tout passe par les fonctions ci-dessous (les votes restent
-- secrets, même pour les administrateurs).
do $do$
declare
  t text;
begin
  foreach t in array array['year_ceremony', 'year_ceremony_votes', 'year_ceremony_over40'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
    execute format('grant all on public.%I to service_role', t);
    execute format('grant select, insert, update, delete on public.%I to club_scope', t);
    execute format($p$create policy club_isolation on public.%I
      as restrictive for all to public
      using (club_id = (select private.current_club_id()))
      with check (club_id = (select private.current_club_id()))$p$, t);
    execute format($p$create policy club_scope_access on public.%I
      for all to club_scope using (true) with check (true)$p$, t);
    execute format($p$create policy active_authenticated_profile_only on public.%I
      as restrictive for all to authenticated
      using ((select private.is_active_profile()))
      with check ((select private.is_active_profile()))$p$, t);
  end loop;
end
$do$;

-- ---------------------------------------------------------------------------
-- Règles de la cérémonie
-- ---------------------------------------------------------------------------
create or replace function private.year_ceremony_categories()
 returns table(sort_order integer, key text, label text, hint text)
 language sql
 immutable
 set search_path to ''
as $function$
  select * from (values
    (1, 'team_spirit', 'Esprit d’équipe', 'Celui qui fait vivre le groupe'),
    (2, 'revelation', 'Révélation', 'La belle surprise de l’année'),
    (3, 'over40', 'Meilleur joueur de +40 ans', 'Le patron des vétérans'),
    (4, 'yashin', 'Trophée Yashin', 'Le meilleur gardien'),
    (5, 'ballon_dor', 'Ballon d’or', 'Le meilleur joueur de l’année')
  ) as c(sort_order, key, label, hint);
$function$;

-- Année dont la cérémonie est ouverte : celle du récap ouvert, si le club a
-- activé la cérémonie.
create or replace function private.year_ceremony_year()
 returns integer
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  select (
    select open_year.year from private.year_wrapped_open_year() open_year
  )
  where coalesce(private.club_rule('year_ceremony_enabled'), 0) = 1;
$function$;

create or replace function private.year_ceremony_candidates(
  p_year integer, p_category text
)
 returns table(profile_id uuid, name text, photo text)
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  with base as (
    select w.profile_id, w.matches_played, w.top_position,
           max(w.matches_played) over () as max_played
    from public.year_wrapped w
    join public.profiles p on p.id = w.profile_id
    where w.year = p_year
      and p.status = 'active'
      and coalesce(p.is_test_account, false) = false
  )
  select b.profile_id,
         coalesce(nullif(btrim(p.surnom), ''), p.first_name, '')
           || case when coalesce(btrim(p.last_name), '') = '' then ''
                   else ' ' || upper(left(btrim(p.last_name), 1)) || '.' end as name,
         p.photo_url as photo
  from base b
  join public.profiles p on p.id = b.profile_id
  where case p_category
    when 'revelation' then true
    -- Au moins un tiers des matchs du joueur le plus présent.
    when 'team_spirit' then b.matches_played * 3 >= b.max_played
    when 'ballon_dor' then b.matches_played * 3 >= b.max_played
    when 'over40' then exists (
      select 1 from public.year_ceremony_over40 o
      where o.profile_id = b.profile_id
    )
    when 'yashin' then lower(coalesce(b.top_position, '')) like '%gardien%'
    else false
  end
  order by 2;
$function$;

-- Phase du vote : none (pas ouvert), voting, closed.
create or replace function private.year_ceremony_phase(p_year integer)
 returns table(phase text, opened_at timestamptz, closes_at timestamptz)
 language sql
 stable
 security definer
 set search_path to ''
as $function$
  with c as (
    select y.opened_at, y.closed_at,
      -- Fin du vote : N jours après l'ouverture, à l'heure choisie (France).
      ((((y.opened_at at time zone 'Europe/Paris')::date
        + coalesce(private.club_rule('year_ceremony_days'), 7))::timestamp
        + make_interval(hours => coalesce(private.club_rule('year_ceremony_end_hour'), 20)))
        at time zone 'Europe/Paris') as planned
    from public.year_ceremony y
    where y.year = p_year
  )
  select
    case
      when c.closed_at is not null then 'closed'
      when now() >= c.planned then 'closed'
      else 'voting'
    end,
    c.opened_at,
    coalesce(c.closed_at, c.planned)
  from c
  union all
  select 'none', null, null
  where not exists (select 1 from public.year_ceremony y where y.year = p_year);
$function$;

-- ---------------------------------------------------------------------------
-- Ce que lit l'application
-- ---------------------------------------------------------------------------
create or replace function public.get_year_ceremony_state()
 returns jsonb
 language plpgsql
 stable
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
  v_uid uuid := private.uid();
  v_phase record;
  v_electorate integer;
  v_voters integer;
  v_can_vote boolean;
  v_categories jsonb;
begin
  if not public.is_active_profile() then
    return jsonb_build_object('enabled', false);
  end if;
  v_year := private.year_ceremony_year();
  if v_year is null then
    return jsonb_build_object('enabled', false);
  end if;
  select * into v_phase from private.year_ceremony_phase(v_year);
  if v_phase.phase = 'none' then
    return jsonb_build_object('enabled', false);
  end if;

  select count(*)::integer into v_electorate
  from private.year_ceremony_candidates(v_year, 'revelation');
  select count(distinct vote.voter_profile_id)::integer into v_voters
  from public.year_ceremony_votes vote
  where vote.year = v_year;
  v_can_vote := exists (
    select 1 from public.year_wrapped w
    where w.year = v_year and w.profile_id = v_uid
  );

  select coalesce(jsonb_agg(category.item order by category.sort_order), '[]'::jsonb)
  into v_categories
  from (
    select c.sort_order,
      jsonb_build_object(
        'key', c.key,
        'label', c.label,
        'hint', c.hint,
        'my_vote', (
          select vote.candidate_profile_id
          from public.year_ceremony_votes vote
          where vote.year = v_year and vote.category = c.key
            and vote.voter_profile_id = v_uid
        ),
        'candidates', coalesce((
          select jsonb_agg(jsonb_build_object(
            'id', cand.profile_id, 'name', cand.name, 'photo', cand.photo
          ) order by cand.name)
          from private.year_ceremony_candidates(v_year, c.key) cand
          where cand.profile_id <> v_uid
        ), '[]'::jsonb)
      ) as item
    from private.year_ceremony_categories() c
  ) category
  where jsonb_array_length(category.item -> 'candidates') > 0;

  return jsonb_build_object(
    'enabled', true,
    'year', v_year,
    'phase', v_phase.phase,
    'closes_at', v_phase.closes_at,
    'can_vote', v_can_vote,
    'voters', v_voters,
    'electorate', v_electorate,
    'categories', v_categories
  );
end;
$function$;

create or replace function public.cast_year_ceremony_vote(
  p_category text, p_candidate uuid
)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
  v_uid uuid := private.uid();
  v_phase text;
begin
  if not public.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;
  v_year := private.year_ceremony_year();
  if v_year is null then
    raise exception 'La cérémonie n’est pas ouverte.' using errcode = '22023';
  end if;
  select phase.phase into v_phase from private.year_ceremony_phase(v_year) phase;
  if v_phase is distinct from 'voting' then
    raise exception 'Le vote est terminé.' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.year_wrapped w
    where w.year = v_year and w.profile_id = v_uid
  ) then
    raise exception 'Seuls les joueurs ayant joué en %, peuvent voter.', v_year
      using errcode = '42501';
  end if;
  if p_candidate = v_uid then
    raise exception 'Tu ne peux pas voter pour toi.' using errcode = '22023';
  end if;
  if not exists (
    select 1 from private.year_ceremony_candidates(v_year, p_category) cand
    where cand.profile_id = p_candidate
  ) then
    raise exception 'Ce joueur n’est pas candidat dans cette catégorie.'
      using errcode = '22023';
  end if;

  insert into public.year_ceremony_votes (year, category, voter_profile_id, candidate_profile_id)
  values (v_year, p_category, v_uid, p_candidate)
  on conflict (club_id, year, category, voter_profile_id)
  do update set candidate_profile_id = excluded.candidate_profile_id,
                voted_at = now();
  return jsonb_build_object('ok', true);
end;
$function$;

create or replace function public.get_year_ceremony_results()
 returns jsonb
 language plpgsql
 stable
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
  v_phase record;
  v_voters integer;
  v_results jsonb;
begin
  if not public.is_active_profile() then
    return jsonb_build_object('available', false);
  end if;
  v_year := private.year_ceremony_year();
  if v_year is null then
    return jsonb_build_object('available', false);
  end if;
  select * into v_phase from private.year_ceremony_phase(v_year);
  if v_phase.phase is distinct from 'closed' then
    return jsonb_build_object('available', false);
  end if;

  select count(distinct vote.voter_profile_id)::integer into v_voters
  from public.year_ceremony_votes vote where vote.year = v_year;

  select coalesce(jsonb_agg(category.item order by category.sort_order), '[]'::jsonb)
  into v_results
  from (
    select c.sort_order,
      jsonb_build_object(
        'key', c.key,
        'label', c.label,
        'podium', (
          select coalesce(jsonb_agg(jsonb_build_object(
            'id', ranked.candidate_profile_id,
            'name', cand.name,
            'photo', cand.photo,
            'votes', ranked.votes,
            'rank', ranked.rank
          ) order by ranked.rank, cand.name), '[]'::jsonb)
          from (
            select tally.candidate_profile_id, tally.votes,
                   rank() over (order by tally.votes desc)::integer as rank
            from (
              select vote.candidate_profile_id, count(*)::integer as votes
              from public.year_ceremony_votes vote
              where vote.year = v_year and vote.category = c.key
              group by vote.candidate_profile_id
            ) tally
          ) ranked
          join private.year_ceremony_candidates(v_year, c.key) cand
            on cand.profile_id = ranked.candidate_profile_id
          where ranked.rank <= 3
        )
      ) as item
    from private.year_ceremony_categories() c
  ) category
  where jsonb_array_length(category.item -> 'podium') > 0;

  return jsonb_build_object(
    'available', true,
    'year', v_year,
    'voters', v_voters,
    'results', v_results
  );
end;
$function$;

-- ---------------------------------------------------------------------------
-- Administration
-- ---------------------------------------------------------------------------
create or replace function public.admin_close_year_ceremony()
 returns boolean
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  v_year := private.year_ceremony_year();
  if v_year is null then
    return false;
  end if;
  update public.year_ceremony
  set closed_at = now()
  where year = v_year and closed_at is null;
  return found;
end;
$function$;

create or replace function public.admin_get_year_ceremony_over40()
 returns jsonb
 language plpgsql
 stable
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    return '[]'::jsonb;
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', cand.profile_id,
      'name', cand.name,
      'over40', exists (
        select 1 from public.year_ceremony_over40 o where o.profile_id = cand.profile_id
      )
    ) order by cand.name)
    from private.year_ceremony_candidates(v_year, 'revelation') cand
  ), '[]'::jsonb);
end;
$function$;

create or replace function public.admin_set_year_ceremony_over40(p_profile_ids uuid[])
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  delete from public.year_ceremony_over40;
  insert into public.year_ceremony_over40 (profile_id)
  select distinct profile.id
  from public.profiles profile
  where profile.id = any (coalesce(p_profile_ids, '{}'::uuid[]));
  return coalesce(array_length(p_profile_ids, 1), 0);
end;
$function$;

-- ---------------------------------------------------------------------------
-- Travail de fond : ouverture, notifications
-- ---------------------------------------------------------------------------
create or replace function private.year_ceremony_push(
  p_ids uuid[], p_title text, p_message text
)
 returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_token text;
begin
  if coalesce(array_length(p_ids, 1), 0) = 0
     or private.is_feature_enabled('notifications_paused') then
    return;
  end if;
  select secret.decrypted_secret into v_token
  from private.vault_secrets() secret
  where secret.name = 'push_internal_token';
  if v_token is null then
    return;
  end if;
  perform private.http_post(
    url := private.edge_function_url('send-push'),
    body := jsonb_build_object(
      'kind', 'custom',
      'log_kind', 'year_ceremony',
      'profile_ids', to_jsonb(p_ids),
      'title', p_title,
      'message', p_message,
      'url', 'wrapped/ceremony'
    ),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-token', v_token
    ),
    timeout_milliseconds := 10000
  );
exception when others then
  raise warning 'year_ceremony_push: %', sqlerrm;
end;
$function$;

create or replace function private.process_year_ceremony(p_year integer)
 returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_ids uuid[];
  v_phase text;
begin
  if p_year is null or private.year_ceremony_year() is distinct from p_year then
    return;
  end if;
  -- Chiffres des joueurs : calculés à l'ouverture si le récap ne l'a pas déjà
  -- fait (la cérémonie est indépendante du récap).
  if not exists (select 1 from public.year_ceremony c where c.year = p_year)
     or not exists (select 1 from public.year_wrapped w where w.year = p_year) then
    perform private.build_year_wrapped(p_year);
  end if;
  if not exists (select 1 from public.year_wrapped w where w.year = p_year) then
    return;
  end if;

  insert into public.year_ceremony (year) values (p_year)
  on conflict (club_id, year) do nothing;

  select phase.phase into v_phase from private.year_ceremony_phase(p_year) phase;

  select coalesce(array_agg(cand.profile_id), '{}'::uuid[]) into v_ids
  from private.year_ceremony_candidates(p_year, 'revelation') cand;

  -- Ouverture du vote : une seule annonce.
  if v_phase = 'voting' and (
    select c.open_notified_at is null from public.year_ceremony c where c.year = p_year
  ) then
    update public.year_ceremony set open_notified_at = now() where year = p_year;
    perform private.year_ceremony_push(
      v_ids,
      'La cérémonie ' || p_year || ' est ouverte 🏆',
      'Vote pour les nominés de chaque catégorie !');
  end if;

  -- Résultats : une seule annonce.
  if v_phase = 'closed' and (
    select c.results_notified_at is null from public.year_ceremony c where c.year = p_year
  ) then
    update public.year_ceremony set results_notified_at = now() where year = p_year;
    perform private.year_ceremony_push(
      v_ids,
      'Les résultats de la cérémonie sont là 🏆',
      'Viens découvrir les gagnants !');
  end if;
end;
$function$;

create or replace function private.process_year_wrapped()
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_year integer;
  v_last timestamptz;
  v_done integer := 0;
begin
  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    -- Récap fermé : la cérémonie, elle, suit son propre interrupteur.
    perform private.process_year_ceremony(private.year_ceremony_year());
    return 0;
  end if;

  select max(m.updated_at) into v_last
  from public.matches m
  where m.kickoff_at >= make_timestamptz(v_year, 1, 1, 0, 0, 0, 'Europe/Paris')
    and m.kickoff_at < make_timestamptz(v_year + 1, 1, 1, 0, 0, 0, 'Europe/Paris')
    and m.status in ('termine', 'archive');

  if not exists (
    select 1 from public.year_wrapped w
    where w.year = v_year and w.computed_at >= v_last
  ) then
    v_done := private.build_year_wrapped(v_year);
    perform private.build_year_wrapped_xi(v_year);
  end if;

  perform private.notify_year_wrapped_ready(v_year);
  perform private.process_year_ceremony(private.year_ceremony_year());
  return v_done;
end;
$function$;

-- Droits et propriétaire.
revoke all on function private.year_ceremony_categories() from public;
revoke all on function private.year_ceremony_year() from public;
revoke all on function private.year_ceremony_candidates(integer, text) from public;
revoke all on function private.year_ceremony_phase(integer) from public;
revoke all on function private.year_ceremony_push(uuid[], text, text) from public;
revoke all on function private.process_year_ceremony(integer) from public;
revoke all on function public.get_year_ceremony_state() from public, anon;
revoke all on function public.cast_year_ceremony_vote(text, uuid) from public, anon;
revoke all on function public.get_year_ceremony_results() from public, anon;
revoke all on function public.admin_close_year_ceremony() from public, anon;
revoke all on function public.admin_get_year_ceremony_over40() from public, anon;
revoke all on function public.admin_set_year_ceremony_over40(uuid[]) from public, anon;
alter function private.year_ceremony_categories() owner to club_scope;
alter function private.year_ceremony_year() owner to club_scope;
alter function private.year_ceremony_candidates(integer, text) owner to club_scope;
alter function private.year_ceremony_phase(integer) owner to club_scope;
alter function private.year_ceremony_push(uuid[], text, text) owner to club_scope;
alter function private.process_year_ceremony(integer) owner to club_scope;
alter function private.process_year_wrapped() owner to club_scope;
alter function public.get_year_ceremony_state() owner to club_scope;
alter function public.cast_year_ceremony_vote(text, uuid) owner to club_scope;
alter function public.get_year_ceremony_results() owner to club_scope;
alter function public.admin_close_year_ceremony() owner to club_scope;
alter function public.admin_get_year_ceremony_over40() owner to club_scope;
alter function public.admin_set_year_ceremony_over40(uuid[]) owner to club_scope;
grant execute on function private.year_ceremony_categories() to club_scope;
grant execute on function private.year_ceremony_year() to club_scope;
grant execute on function private.year_ceremony_candidates(integer, text) to club_scope;
grant execute on function private.year_ceremony_phase(integer) to club_scope;
grant execute on function private.year_ceremony_push(uuid[], text, text) to club_scope;
grant execute on function private.process_year_ceremony(integer) to club_scope;
grant execute on function private.process_year_wrapped() to club_scope;
grant execute on function public.get_year_ceremony_state() to authenticated, service_role;
grant execute on function public.cast_year_ceremony_vote(text, uuid) to authenticated, service_role;
grant execute on function public.get_year_ceremony_results() to authenticated, service_role;
grant execute on function public.admin_close_year_ceremony() to authenticated, service_role;
grant execute on function public.admin_get_year_ceremony_over40() to authenticated, service_role;
grant execute on function public.admin_set_year_ceremony_over40(uuid[]) to authenticated, service_role;

commit;
