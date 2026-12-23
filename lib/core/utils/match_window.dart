import 'package:petit_filet/core/club/club_rules.dart';

/// Règles temporelles communes aux écrans liés à un match.
///
/// L'API Supabase reste la source de vérité. Côté interface, les règles qui
/// dépendent d'une heure civile utilisent explicitement Europe/Paris afin que
/// le résultat ne change jamais avec le fuseau réglé sur le téléphone.
///
/// Les trois premières valeurs sont des règles du club (réglables par son
/// administrateur, 6 jours / 12 h / 15 min par défaut) : voir [ClubRules].
int get kMatchOpensDaysBefore => ClubRules.featuresOpenDays;
int get kMatchOpensLocalHour => ClubRules.featuresOpenHour;

/// Le module Live devient accessible quelques minutes avant le coup d'envoi.
Duration get kMatchLiveOpensBeforeKickoff =>
    ClubRules.predictionCloseBeforeKickoff;

/// Les pronostics ferment au même instant que l'ouverture du Live. Cette
/// frontière unique évite le chevauchement historique Live + prono.
Duration get kMatchPredictionClosesBeforeKickoff =>
    ClubRules.predictionCloseBeforeKickoff;

/// Marge civile ajoutée à la durée sportive planifiée lorsqu'aucune session
/// Live ne nous donne explicitement « fin du match ». Pour un match de 90 min,
/// cela place l'état « À valider » à T+1h45.
const Duration kMatchPostgameBuffer = Duration(minutes: 15);

enum MatchDisplayPhase {
  upcoming,
  next,
  live,
  awaitingValidation,
  past,
  cancelled,
}

/// Instant absolu d'ouverture de l'effectif, de la composition et du prono :
/// J-6 à 12 h, heure de Paris.
DateTime matchFeaturesOpenAt(DateTime kickoffAt) {
  final kickoffUtc = kickoffAt.toUtc();
  final parisKickoff = kickoffUtc.add(_parisOffsetAt(kickoffUtc));
  final localOpenDate = DateTime.utc(
    parisKickoff.year,
    parisKickoff.month,
    parisKickoff.day - kMatchOpensDaysBefore,
    kMatchOpensLocalHour,
  );
  return localOpenDate.subtract(_parisOffsetForLocalNoon(localOpenDate));
}

/// Instant réel d'ouverture de l'effectif, de la composition et du prono :
/// J-6 à 12 h, ou plus tôt quand un admin a ouvert les disponibilités avant
/// (« maintenant » ou une date choisie). Une ouverture des disponibilités
/// plus tardive ne retarde jamais la fiche. Même règle côté Supabase
/// (private.match_predictions_open_at).
DateTime matchEffectiveFeaturesOpenAt(
  DateTime kickoffAt, {
  DateTime? availabilityOpensAt,
}) {
  final standard = matchFeaturesOpenAt(kickoffAt);
  if (availabilityOpensAt == null) return standard;
  final early = availabilityOpensAt.toUtc();
  return early.isBefore(standard) ? early : standard;
}

/// Instant commun d'ouverture du Live et de fermeture des pronostics.
DateTime matchLiveOpensAt(DateTime kickoffAt) =>
    kickoffAt.toUtc().subtract(kMatchLiveOpensBeforeKickoff);

/// « Le Live ouvre à 14:45 », ou « Le Live ouvre le 30/11 à 14:45 » si ce
/// n'est pas aujourd'hui. Heure de Paris, quel que soit le fuseau du
/// téléphone.
String matchLiveOpensLabel(DateTime opensAt, {DateTime? now}) {
  final open = _toParisWallClock(opensAt);
  final today = _toParisWallClock(now ?? DateTime.now());
  String two(int value) => value.toString().padLeft(2, '0');
  final time = '${two(open.hour)}:${two(open.minute)}';
  final sameDay = open.year == today.year &&
      open.month == today.month &&
      open.day == today.day;
  if (sameDay) return 'Le Live ouvre à $time.';
  return 'Le Live ouvre le ${two(open.day)}/${two(open.month)} à $time.';
}

DateTime _toParisWallClock(DateTime instant) {
  final utc = instant.toUtc();
  return utc.add(_parisOffsetAt(utc));
}

DateTime matchPredictionClosesAt(DateTime kickoffAt) =>
    kickoffAt.toUtc().subtract(kMatchPredictionClosesBeforeKickoff);

/// Heure de repli vers « À valider » si aucun Live n'a explicitement été
/// terminé. La durée sportive ne contient pas la pause, d'où la marge de 15 min.
DateTime matchExpectedValidationAt(
  DateTime kickoffAt,
  int plannedDurationMinutes,
) =>
    kickoffAt.toUtc().add(
          Duration(minutes: plannedDurationMinutes) + kMatchPostgameBuffer,
        );

/// `true` tant que la fiche complète n'est pas encore ouverte.
///
/// Un coup d'envoi inconnu est considéré comme ouvert : mieux vaut afficher
/// la fiche complète que de la vider sur une donnée manquante.
bool isMatchTooFarAway(
  DateTime? kickoffAt, {
  DateTime? availabilityOpensAt,
  DateTime? now,
}) {
  if (kickoffAt == null) return false;
  final reference = (now ?? DateTime.now()).toUtc();
  return reference.isBefore(
    matchEffectiveFeaturesOpenAt(
      kickoffAt,
      availabilityOpensAt: availabilityOpensAt,
    ),
  );
}

/// `true` tant que le module Live doit rester masqué et inaccessible.
///
/// Un club qui a désactivé le mode live ne l'ouvre jamais.
bool isMatchLiveTooEarly(DateTime? kickoffAt, {DateTime? now}) {
  if (!ClubRules.liveEnabled) return true;
  if (kickoffAt == null) return false;
  final reference = (now ?? DateTime.now()).toUtc();
  return reference.isBefore(matchLiveOpensAt(kickoffAt));
}

/// Délai après le coup d'envoi au-delà duquel un match dont le Live n'a jamais
/// été lancé n'a plus de direct à montrer : les joueurs n'ont rien à voir,
/// l'administrateur passe directement à la saisie du compte rendu.
const Duration kMatchLiveAbandonedAfterKickoff = Duration(hours: 2);

/// Délai après l'heure de fin prévue (durée du match + 15 min) au-delà duquel
/// un direct jamais terminé est considéré comme oublié.
const Duration kMatchLiveForgottenAfter = Duration(hours: 2);

bool isMatchLiveAbandoned(DateTime? kickoffAt, {DateTime? now}) {
  if (kickoffAt == null) return false;
  final reference = (now ?? DateTime.now()).toUtc();
  return !reference.isBefore(
    kickoffAt.toUtc().add(kMatchLiveAbandonedAfterKickoff),
  );
}

/// `true` dès T-15. Utilisé par l'UI en complément du garde-fou Supabase.
bool isMatchPredictionClosed(DateTime? kickoffAt, {DateTime? now}) {
  if (kickoffAt == null) return true;
  final reference = (now ?? DateTime.now()).toUtc();
  return !reference.isBefore(matchPredictionClosesAt(kickoffAt));
}

/// Les actions qui changent l'identité du match (date, adversaire, annulation,
/// suppression) sont figées à T-15. Les corrections post-match utilisent leur
/// workflow dédié et ne passent pas par l'édition classique du match.
bool isMatchAdminEditLocked(DateTime? kickoffAt, {DateTime? now}) {
  if (kickoffAt == null) return false;
  final reference = (now ?? DateTime.now()).toUtc();
  return !reference.isBefore(matchLiveOpensAt(kickoffAt));
}

/// Phase d'affichage unique pour l'onglet Matchs.
///
/// Une session Live active reste autoritaire même si le match dépasse son heure
/// de fin théorique. `finished` bascule vers « À valider » seulement à partir
/// du coup d'envoi. Sans Live actif, la durée planifiée + 15 minutes sert de repli.
MatchDisplayPhase matchDisplayPhase({
  required DateTime kickoffAt,
  required String status,
  required int plannedDurationMinutes,
  String? liveState,
  DateTime? now,
}) {
  if (status == 'annule') return MatchDisplayPhase.cancelled;
  if (status == 'termine' || status == 'archive') {
    return MatchDisplayPhase.past;
  }

  final reference = (now ?? DateTime.now()).toUtc();
  final kickoff = kickoffAt.toUtc();

  if (reference.isBefore(matchFeaturesOpenAt(kickoff))) {
    return MatchDisplayPhase.upcoming;
  }
  if (reference.isBefore(matchLiveOpensAt(kickoff))) {
    return MatchDisplayPhase.next;
  }
  if (liveState == 'finished' && !reference.isBefore(kickoff)) {
    return MatchDisplayPhase.awaitingValidation;
  }
  if (liveState == 'running' ||
      liveState == 'paused' ||
      liveState == 'halftime') {
    // Direct oublié (le coach n'a pas appuyé sur « Fin du match ») : sans
    // limite, le match restait « en direct » pour toujours et le vote de
    // l'Homme du match ne s'ouvrait jamais. Passé ce délai, il est présenté
    // « À valider » pour que l'admin le clôture.
    if (!reference.isBefore(
      matchExpectedValidationAt(kickoff, plannedDurationMinutes)
          .add(kMatchLiveForgottenAfter),
    )) {
      return MatchDisplayPhase.awaitingValidation;
    }
    return MatchDisplayPhase.live;
  }
  if (!reference.isBefore(
    matchExpectedValidationAt(kickoff, plannedDurationMinutes),
  )) {
    return MatchDisplayPhase.awaitingValidation;
  }
  return MatchDisplayPhase.live;
}

/// Europe/Paris suit actuellement les règles européennes : UTC+1 en hiver et
/// UTC+2 entre le dernier dimanche de mars à 01:00 UTC et le dernier dimanche
/// d'octobre à 01:00 UTC. Cette conversion est volontairement locale à ce
/// fichier pour éviter que l'interface dépende du fuseau horaire du terminal.
Duration _parisOffsetAt(DateTime instantUtc) {
  final utc = instantUtc.toUtc();
  final marchSunday = _lastSundayOfMonth(utc.year, DateTime.march);
  final octoberSunday = _lastSundayOfMonth(utc.year, DateTime.october);
  final dstStarts = DateTime.utc(utc.year, DateTime.march, marchSunday, 1);
  final dstEnds = DateTime.utc(utc.year, DateTime.october, octoberSunday, 1);
  final isSummer = !utc.isBefore(dstStarts) && utc.isBefore(dstEnds);
  return Duration(hours: isSummer ? 2 : 1);
}

/// Décalage applicable à un midi civil parisien représenté ici sous forme
/// d'un DateTime UTC factice. Midi n'est jamais dans l'heure ambiguë du
/// changement d'heure, donc la règle est déterministe.
Duration _parisOffsetForLocalNoon(DateTime localNoon) {
  final year = localNoon.year;
  final month = localNoon.month;
  final day = localNoon.day;
  if (month < DateTime.march || month > DateTime.october) {
    return const Duration(hours: 1);
  }
  if (month > DateTime.march && month < DateTime.october) {
    return const Duration(hours: 2);
  }
  if (month == DateTime.march) {
    return Duration(
      hours: day >= _lastSundayOfMonth(year, DateTime.march) ? 2 : 1,
    );
  }
  return Duration(
    hours: day < _lastSundayOfMonth(year, DateTime.october) ? 2 : 1,
  );
}

int _lastSundayOfMonth(int year, int month) {
  final lastDay = DateTime.utc(year, month + 1, 0);
  return lastDay.day - (lastDay.weekday % DateTime.daysPerWeek);
}

/// Message d'erreur si `kickoffAt` est déjà passé, `null` sinon.
///
/// Un match daté dans le passé bascule immédiatement sous le verrou T-15 :
/// il devient non modifiable, non annulable et **non supprimable** depuis
/// l'application. Une erreur de mois ou d'année laissait donc un match fantôme
/// que plus personne ne pouvait retirer.
String? pastKickoffError(DateTime? kickoffAt, {DateTime? now}) {
  if (kickoffAt == null) return null;
  final reference = (now ?? DateTime.now()).toUtc();
  if (kickoffAt.toUtc().isAfter(reference)) return null;
  return 'La date et l’heure doivent être à venir. Pour un match déjà joué, '
      'utilise «\u00A0Ajouter un match passé\u00A0».';
}

/// Refus côté écran d'une création de match trop proche du coup d'envoi.
///
/// Un match qui commence avant l'ouverture du Live (T-15 par défaut) naîtrait
/// déjà verrouillé : Supabase le refuse avec le même message
/// (private.assert_new_match_kickoff_open). Le dire avant l'envoi évite le
/// message trompeur « verrouillé depuis l'ouverture du Live ».
String? newMatchKickoffError(DateTime? kickoffAt, {DateTime? now}) {
  if (kickoffAt == null) return null;
  final reference = (now ?? DateTime.now()).toUtc();
  final kickoff = kickoffAt.toUtc();
  if (!kickoff.isAfter(reference)) {
    return 'Impossible de créer un match dont l’heure est déjà passée.';
  }
  final lockAt = kickoff.subtract(kMatchLiveOpensBeforeKickoff);
  if (reference.isBefore(lockAt)) return null;
  return 'Impossible de créer un match qui commence dans moins de '
      '${kMatchLiveOpensBeforeKickoff.inMinutes} minutes.';
}
