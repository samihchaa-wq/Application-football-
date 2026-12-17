import 'package:petit_filet/core/club/club_feature.dart';
import 'package:flutter/foundation.dart';

export 'package:petit_filet/core/club/club_feature.dart';

/// Règles du club qui pilotent les horaires d'un match (ouverture des
/// pronostics, fermeture, mode live…). Les valeurs par défaut sont celles
/// de la version d'origine ; le club les modifie dans ses réglages et le
/// serveur reste la référence. Même mécanisme que [ClubIdentity] : tenues
/// ici pour ne pas les faire descendre dans chaque écran.
abstract final class ClubRules {
  static const String featuresOpenDaysKey = 'features_open_days';
  static const String featuresOpenHourKey = 'features_open_hour';
  static const String predictionCloseMinutesKey = 'prediction_close_minutes';
  static const String correctionWindowHoursKey = 'correction_window_hours';
  static const String waitlistModeKey = 'waitlist_mode';
  static const String waitlistPriorityEnabledKey = 'waitlist_priority_enabled';
  static const String predictionPointsExactKey = 'prediction_points_exact';
  static const String predictionPointsGoalDifferenceKey =
      'prediction_points_goal_difference';
  static const String predictionPointsOneScoreKey =
      'prediction_points_one_score';
  static const String predictionPointsWinnerKey = 'prediction_points_winner';
  static const String oddsModeKey = 'odds_mode';
  static const String livePilotModeKey = 'live_pilot_mode';
  static const String notifyLiveGoalsKey = 'notify_live_goals';
  static const String motmSelfVoteKey = 'motm_self_vote';
  static const String wrappedMusicKey = 'wrapped_music';
  static const String showCrestInFixturesKey = 'show_crest_in_fixtures';
  static const String wrappedStatsMaskKey = 'wrapped_stats_mask';
  static const String yearWrappedOpenNowKey = 'year_wrapped_open_now';
  static const String yearCeremonyEnabledKey = 'year_ceremony_enabled';
  static const String yearCeremonyDaysKey = 'year_ceremony_days';
  static const String yearCeremonyEndHourKey = 'year_ceremony_end_hour';

  /// Unité des règles enregistrées en dixièmes de multiplicateur (20 = × 2).
  static const String multiplierUnit = '×';

  /// Unité des règles oui/non (1 = oui, 0 = non) : un interrupteur.
  static const String boolUnit = 'bool';

  /// Unité des règles à choix : une liste déroulante.
  static const String modeUnit = 'mode';

  /// Libellés des choix des règles à choix (index = valeur enregistrée).
  /// La liste d'attente a son propre menu, plus détaillé ([WaitlistMode]).
  static const Map<String, List<String>> modeLabels = {
    oddsModeKey: ['Calculées automatiquement', 'Sans cotes (barème seul)'],
    livePilotModeKey: [
      'Coach seulement',
      'Coach et administrateurs',
      'Administrateurs seulement',
      'Coach et personnes choisies',
    ],
  };

  /// Pas des boutons +/− : 1 par défaut, plus grand pour les longues durées
  /// (sinon passer de 15 à 60 minutes demanderait 45 appuis).
  static int stepFor(String key) => switch (key) {
        'odds_form_memory_days' => 30,
        'odds_h2h_memory_days' => 90,
        'match_duration_minutes' => 5,
        predictionCloseMinutesKey => 5,
        'prediction_reminder_lead_minutes' => 15,
        'motm_window_hours' => 6,
        correctionWindowHoursKey => 6,
        predictionPointsExactKey ||
        predictionPointsGoalDifferenceKey ||
        predictionPointsOneScoreKey ||
        predictionPointsWinnerKey =>
          5,
        _ => 1,
      };

  /// Valeur suivante (ou précédente) d'un bouton +/− : on se cale sur un
  /// multiple du pas, pour retomber sur des valeurs rondes même si la valeur
  /// enregistrée n'en est pas une, sans sortir des bornes.
  static int stepValue(
    String key,
    int value, {
    required bool up,
    required int min,
    required int max,
  }) {
    final step = stepFor(key);
    final next = up
        ? (value ~/ step + 1) * step
        : ((value + step - 1) ~/ step - 1) * step;
    return next.clamp(min, max);
  }

  static final Map<String, int> defaults = {
    for (final feature in ClubFeature.values)
      feature.key: feature.defaultEnabled ? 1 : 0,
    featuresOpenDaysKey: 6,
    featuresOpenHourKey: 12,
    predictionCloseMinutesKey: 15,
    correctionWindowHoursKey: 24,
    waitlistModeKey: 0,
    // Rétrocompatibilité : les crédits influencent la sélection par défaut.
    waitlistPriorityEnabledKey: 1,
    predictionPointsExactKey: 20,
    predictionPointsGoalDifferenceKey: 15,
    predictionPointsOneScoreKey: 15,
    predictionPointsWinnerKey: 10,
    oddsModeKey: 0,
    livePilotModeKey: 1,
    notifyLiveGoalsKey: 1,
    motmSelfVoteKey: 0,
    wrappedMusicKey: 1,
    showCrestInFixturesKey: 1,
    wrappedStatsMaskKey: 65535,
    yearWrappedOpenNowKey: 0,
    yearCeremonyEnabledKey: 0,
    yearCeremonyDaysKey: 7,
    yearCeremonyEndHourKey: 20,
  };

  static bool _liveEnabled = true;

  /// Faux quand l'administrateur a désactivé le mode live du club.
  static bool get liveEnabled => _liveEnabled;

  static void setLiveEnabled(bool value) {
    if (value == _liveEnabled) return;
    _liveEnabled = value;
    _revision.value += 1;
  }

  static final ValueNotifier<int> _revision = ValueNotifier<int>(0);
  static Map<String, int> _values = Map.of(defaults);

  /// Change à chaque mise à jour : les écrans qui l'écoutent se redessinent.
  static ValueListenable<int> get revision => _revision;

  static int _get(String key) => _values[key] ?? defaults[key]!;

  /// Une dépendance coupée rend ses sous-options inactives sans les effacer.
  static bool enabled(ClubFeature feature) {
    if (_get(feature.key) != 1) return false;
    return switch (feature) {
      ClubFeature.liveAssists ||
      ClubFeature.liveOwnGoals =>
        enabled(ClubFeature.liveScorers),
      ClubFeature.compositionVideoAutoplay => enabled(
          ClubFeature.compositionVideo,
        ),
      ClubFeature.compositionVideoNotificationReplay => enabled(
          ClubFeature.compositionVideoAutoplay,
        ),
      _ => true,
    };
  }

  static int get featuresOpenDays => _get(featuresOpenDaysKey);
  static int get featuresOpenHour => _get(featuresOpenHourKey);
  static Duration get predictionCloseBeforeKickoff =>
      Duration(minutes: _get(predictionCloseMinutesKey));

  /// Délai pendant lequel un résultat validé peut encore être corrigé.
  static Duration get correctionWindow =>
      Duration(hours: _get(correctionWindowHoursKey));

  /// Qui passe en premier quand il y a trop de disponibles.
  static WaitlistMode get waitlistMode =>
      WaitlistMode.fromValue(_get(waitlistModeKey));

  /// Le +1 est toujours attribué au coup d'envoi. Cette case détermine
  /// uniquement s'il départage les convocations automatiques.
  static bool get waitlistPriorityEnabled =>
      _get(waitlistPriorityEnabledKey) == 1;

  /// Barème des pronostics : multiplicateurs de la cote choisis par le club.
  static double get predictionExactMultiplier =>
      _get(predictionPointsExactKey) / 10;
  static double get predictionGoalDifferenceMultiplier =>
      _get(predictionPointsGoalDifferenceKey) / 10;
  static double get predictionOneScoreMultiplier =>
      _get(predictionPointsOneScoreKey) / 10;
  static double get predictionWinnerMultiplier =>
      _get(predictionPointsWinnerKey) / 10;

  /// Vrai quand le club joue sans cotes : chaque issue vaut 1, seul le
  /// barème compte. Les cotes ne sont alors pas affichées.
  static bool get oddsDisabled => _get(oddsModeKey) == 1;

  /// Vrai quand les administrateurs peuvent piloter le direct (coach et
  /// administrateurs, ou administrateurs seulement).
  static bool get adminsCanPilotLive {
    final mode = _get(livePilotModeKey);
    return mode == 1 || mode == 2;
  }

  /// Vrai quand le coach peut piloter le direct (tous les choix sauf
  /// « administrateurs seulement »).
  static bool get coachCanPilotLive => _get(livePilotModeKey) != 2;

  /// Vrai quand le pilotage est ouvert à une liste choisie par le club.
  static bool get livePilotListMode => _get(livePilotModeKey) == 3;

  /// Vrai quand le club envoie encore des alertes de but : le mode live est
  /// actif, l'interrupteur « Notification : buts en direct » est allumé et au
  /// moins un des deux types de but (marqué, encaissé) est notifié. Sinon la
  /// cloche d'alerte de but ne servirait à rien.
  static bool get liveGoalAlertsAvailable =>
      liveEnabled &&
      _get(notifyLiveGoalsKey) == 1 &&
      (enabled(ClubFeature.notifyLiveGoalUs) ||
          enabled(ClubFeature.notifyLiveGoalThem));

  /// Vrai quand un joueur peut voter pour lui-même à l'Homme du match.
  static bool get motmSelfVoteAllowed => _get(motmSelfVoteKey) == 1;

  /// Faux quand le club a coupé la musique du bilan de saison.
  static bool get wrappedMusicEnabled => _get(wrappedMusicKey) == 1;

  /// Écusson du club à côté de son nom dans les affiches des matchs.
  static bool get showCrestInFixtures => _get(showCrestInFixturesKey) == 1;

  /// Les 9 catégories du bilan sont visibles par défaut.
  static int get wrappedStatsMask => _get(wrappedStatsMaskKey);

  /// « × 1,5 » pour une règle enregistrée en dixièmes (15).
  static String formatMultiplier(int tenths) {
    final whole = tenths ~/ 10;
    final decimal = tenths % 10;
    return '× $whole,$decimal';
  }

  /// Remplace les valeurs connues ; les clés absentes reprennent leur défaut.
  static void set(Map<String, int> values) {
    final next = {
      for (final entry in defaults.entries)
        entry.key: values[entry.key] ?? entry.value,
    };
    if (mapEquals(next, _values)) return;
    _values = next;
    _revision.value += 1;
  }

  static void reset() {
    set(const {});
    setLiveEnabled(true);
  }
}

/// Les trois façons de départager les disponibles quand il y a trop de monde.
/// La valeur numérique est celle enregistrée par le serveur.
enum WaitlistMode {
  /// Ceux qui sont le moins venus la saison passée attendent les premiers,
  /// puis chacun son tour (règle d'origine).
  lastSeasonAttendance(
    0,
    'Historique',
    'Le classement historique de l’équipe départage les joueurs. '
        'Le réglage séparé détermine si les +1 modifient ce classement.',
  ),

  /// Premier à se dire disponible, premier convoqué.
  arrivalOrder(
    1,
    'Ordre d’arrivée',
    'Les premiers joueurs présents prennent les places disponibles. '
        'Si la priorité des +1 est activée, ceux qui en ont le plus '
        'passent en premier.',
  ),

  /// Tout le monde est convoqué ; l'admin met lui-même en attente.
  adminChoice(
    2,
    'Par choix',
    'Tous les présents sont initialement convoqués. L’admin décide '
        'manuellement qui attend ou n’est pas retenu.',
  );

  const WaitlistMode(this.value, this.label, this.description);

  final int value;
  final String label;
  final String description;

  static WaitlistMode fromValue(int value) => WaitlistMode.values.firstWhere(
        (mode) => mode.value == value,
        orElse: () => WaitlistMode.lastSeasonAttendance,
      );
}
