import 'package:petit_filet/core/logging/error_category.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Erreur dont le message est déjà rédigé pour l'utilisateur, en français :
/// il est affiché tel quel.
class UserFacingError extends StateError {
  UserFacingError(super.message);
}

/// Convertit l'échec d'une fonction serveur (statut hors 2xx) en message
/// affichable.
///
/// `functions_client` lève [FunctionsHttpException] avant que l'application
/// puisse lire la réponse : l'explication précise du serveur (« Trop de
/// tentatives… », règle du mot de passe…) était alors remplacée par un
/// message générique. Le champ `error` du corps JSON est repris quand il est
/// en français ; sinon, [fallback].
UserFacingError functionHttpError(
  FunctionsHttpException error, {
  required String fallback,
}) {
  final details = error.details;
  final message = details is Map ? details['error']?.toString().trim() : null;
  if (message != null && message.isNotEmpty && looksFrench(message)) {
    return UserFacingError(message);
  }
  return UserFacingError(fallback);
}

const _frenchWords = {
  'au',
  'aucun',
  'aux',
  'ce',
  'de',
  'des',
  'du',
  'est',
  'et',
  'inactif',
  'inconnu',
  'introuvable',
  'invalide',
  'la',
  'le',
  'les',
  'manquant',
  'manquante',
  'moins',
  'ne',
  'ou',
  'pas',
  'plus',
  'pour',
  'requis',
  'requise',
  'ta',
  'tes',
  'ton',
  'un',
  'une',
};

final _englishWords = RegExp(
  r'\b(the|is|are|has|have|must|not|cannot|only|already|requires|required|'
  r'invalid|unknown|missing|found|and|of|to|too|for|by|with|from|before|'
  r'after|another|contains?|exceeds?)\b',
);

/// Vrai si [text] est rédigé en français : une lettre accentuée ou une
/// apostrophe typographique, ou un mot courant du français. Les messages
/// techniques du serveur (« Valid user id is required ») sont en anglais.
@visibleForTesting
bool looksFrench(String text) {
  if (RegExp('[àâäçéèêëîïôöùûüÿœæÀÂÄÇÉÈÊËÎÏÔÖÙÛÜŸŒÆ’«»]').hasMatch(text)) {
    return true;
  }
  return text.toLowerCase().split(RegExp('[^a-z]+')).any(_frenchWords.contains);
}

/// Ce que dit une page qui n'a pas pu s'ouvrir : [coupure] si le réseau
/// manque, sinon la raison de l'erreur.
String phraseDePanne(Object error, String coupure) =>
    isNetworkFailure(error) ? coupure : humanizeError(error);

/// Traduit une erreur technique (PostgREST, Postgres, Auth…) en un message
/// clair et rassurant pour l'utilisateur. On ne montre jamais de trace brute
/// du type « PostgrestException(message: …, code: 23505) ».
String humanizeError(Object? error) {
  if (error == null) {
    return 'Une erreur est survenue. Réessaie dans un instant.';
  }
  if (error is UserFacingError) return error.message;
  // Une coupure réseau doit se dire avant tout le reste. Reconnue trop tard,
  // elle ressortait en « Vérifie ton identifiant et ton mot de passe » pendant
  // une connexion, ou en message générique partout ailleurs.
  if (isNetworkFailure(error)) {
    return 'Connexion au serveur impossible. Vérifie ton réseau.';
  }
  if (error is String) return _fromMessage(error);
  if (error is StateError) return _fromMessage(error.message);
  if (error is ArgumentError) {
    return _fromMessage(error.message?.toString() ?? '');
  }
  if (error is AuthException) {
    return 'Connexion impossible. Vérifie ton identifiant et ton mot de passe.';
  }
  if (error is PostgrestException) {
    switch (error.code) {
      case '23505':
        // Un seul match par jour et par club : le dire, au lieu d'un
        // « Cet élément existe déjà. » sans explication.
        if (error.message.contains('matches_match_date_uidx')) {
          return 'Un match est déjà prévu ce jour-là pour ton club. '
              'Un seul match par jour est possible pour le moment.';
        }
        // Vote déjà enregistré depuis un autre appareil : le dire.
        return _knownMessage(error.message) ?? 'Cet élément existe déjà.';
      case '23503':
        // Suppression d'un joueur qui a de l'historique : la base explique
        // quoi faire à la place, sous l'ancien nom du bouton.
        if (error.message.contains('« Archiver »')) {
          return error.message.replaceFirst(
              '« Archiver » pour le sortir de l’effectif',
              '« Retirer de l’effectif » pour le mettre de côté');
        }
        return _knownMessage(error.message) ??
            'Action impossible : cet élément est encore utilisé ailleurs.';
      case 'PGRST116':
        return 'Ce contenu est introuvable ou a été supprimé.';
      case 'PT409':
        return 'Un autre administrateur a modifié cet écran entre-temps. '
            'Recharge la page avant d’enregistrer.';
    }
    return _fromMessage(error.message);
  }
  return _fromMessage(error.toString());
}

const _squadChanged = 'L’effectif a changé entre-temps. Vérifie la '
    'composition, puis enregistre-la de nouveau.';

const _tooSlow = 'Le serveur met trop de temps à répondre. Réessaie.';

/// Messages du serveur reconnus, et le libellé à montrer à la place.
const _patterns = <String, String>{
  // Fin de saison refusée : dire quoi faire, pas seulement « impossible ».
  'saison ne peut pas être archivée pendant une fenêtre de correction':
      'Un match vient d’être validé et peut encore être corrigé. '
          'Tu pourras finir la saison une fois ce délai passé.',
  'données de compétition ne peut pas être rouverte':
      'Cette saison est terminée et ne peut pas être rouverte. '
          'Choisis un autre nom pour la nouvelle saison.',
  'matchs non terminés ne peut pas être archivée':
      'Il reste des matchs à jouer ou à valider dans cette saison. '
          'Valide-les ou annule-les avant de finir la saison.',
  'season not found': 'Aucune saison n’est ouverte pour le moment. '
      'Crée une saison dans Réglages du club › Saison pour utiliser cet écran.',
  'admin role required': 'Action réservée à l’administrateur.',
  'staff role required': 'Action réservée au staff.',
  'admin or moderator role required': 'Action réservée au staff.',
  'last active administrator':
      'Impossible : c’est le dernier administrateur actif.',
  'last active admin': 'Impossible : c’est le dernier administrateur actif.',
  'cannot delete your own account':
      'Tu ne peux pas supprimer ton propre compte.',
  'historical import actor': 'Ce compte technique ne peut pas être supprimé.',
  'target account not found': 'Ce compte est introuvable.',
  'only upcoming or finished matches': 'Ce match ne peut plus être modifié.',
  'cannot be finalized before kickoff':
      'Démarre puis termine le match dans le Live avant de le valider.',
  'end the match before exporting':
      'Termine le match avant d’exporter le compte rendu.',
  'already been exported': 'Ce match a déjà été exporté.',
  'the match is not currently live': 'Le match n’est pas en cours.',
  // Messages serveur hérités qui citent « AS Grinta » quel que soit le
  // club : on les traduit sans nom de club.
  'only an as grinta goal can have a scorer':
      'Seul un but de ton équipe peut avoir un buteur.',
  'attributed goals exceed the as grinta score':
      'Il y a plus de buteurs que de buts marqués par ton équipe.',
  'event not found': 'Cette action du match a déjà été supprimée.',
  'match kickoff is required':
      'Indique l’heure du coup d’envoi avant d’ouvrir le Live.',
  'coach or administrator role required':
      'Action réservée au coach ou à l’administrateur.',
  'administrator role required': 'Action réservée à l’administrateur.',
  'only a moderator can grant or revoke the moderator role':
      'Seul un modérateur peut nommer ou retirer un modérateur.',
  'the last active moderator cannot be removed':
      'Il doit rester au moins un modérateur actif.',
  'moderator role required': 'Action réservée au modérateur.',
  'live tracking is only available for upcoming matches':
      'Le Live n’est disponible que pour les prochains matchs.',
  'no published composition to start from':
      'Publie d’abord la composition du match pour ouvrir le Live.',
  'player is not waiting for an availability response':
      'Ce joueur n’attend pas de réponse de disponibilité pour ce match.',
  'season squad': 'Ce joueur ne fait pas partie de l’effectif de la saison.',
  // L'effectif s'enregistre à chaque décision : l'écran peut avoir une
  // demi-longueur de retard sur une réponse de joueur arrivée entre-temps.
  'effectif decision': 'L’effectif a changé entre-temps. L’écran vient d’être '
      'remis à jour : refais ta décision.',
  'effectif contains an ineligible':
      'L’effectif a changé entre-temps. L’écran vient d’être '
          'remis à jour : refais ta décision.',
  'effectif already locked':
      'L’effectif ne peut plus changer : le match a commencé.',
  // Un joueur a répondu, un invité est arrivé… pendant que l'admin composait.
  'composition zones conflict': _squadChanged,
  'every eligible participant must appear': _squadChanged,
  'composition contains an ineligible': _squadChanged,
  'every selected player must be placed': _squadChanged,
  'every finalized participant must appear': _squadChanged,
  'every actual present player must be': _squadChanged,
  'composition must contain only actual present': _squadChanged,
  'more than 11 starters': 'Une composition compte 11 titulaires au maximum.',
  'selected squad exceeds':
      'Il y a plus de joueurs que la limite prévue pour ce match.',
  'convocations must be available': 'Prépare d’abord l’effectif du match.',
  'finished match compositions are immutable':
      'La composition d’un match terminé ne se modifie plus.',
  'match not found': 'Ce match n’existe plus, ou il ne peut plus être modifié.',
  'match date is outside': 'Cette date n’est pas possible.',
  'meeting time must be before':
      'Le rendez-vous doit être avant le coup d’envoi.',
  'opponent not found': 'Cette équipe n’existe plus.',
  'opponent is used by match history':
      'Cette équipe a déjà des matchs : elle ne peut pas être supprimée.',
  'availability window is not open yet':
      'Les réponses pour ce match ne sont pas encore ouvertes.',
  'availability window is closed': 'Les réponses pour ce match sont fermées.',
  'availability must open before':
      'Les réponses doivent ouvrir avant le coup d’envoi.',
  'availability reminders are not open':
      'Les relances ne sont pas possibles pour ce match en ce moment.',
  'match participant not found':
      'Réponse impossible : ce joueur n’est pas dans l’effectif du match.',
  'guests can only be managed before':
      'Les invités ne changent plus après le coup d’envoi.',
  'guest not found': 'Cet invité n’est plus disponible.',
  'guest player not found': 'Cet invité n’est plus disponible.',
  'guest player is unavailable': 'Cet invité n’est plus disponible.',
  'motm vote is closed': 'Le vote est fermé.',
  'motm vote is unavailable': 'Le vote est fermé.',
  'vote cannot be restarted':
      'Le vote ne peut plus être relancé : le délai est passé.',
  'has already been cast': 'Ton vote est déjà enregistré.',
  'only a registered player from the lineup':
      'Seuls les joueurs du match peuvent voter.',
  'cannot vote for himself': 'Tu ne peux pas voter pour toi.',
  'unknown badge': 'Ce badge n’existe plus.',
  'badge not found': 'Ce badge n’existe plus.',
  'can only be awarded to a goalkeeper': 'Ce badge est réservé aux gardiens.',
  'cannot exceed': 'Ce texte est trop long.',
  'is too long': 'Ce texte est trop long.',
  'active profile required': 'Ton compte n’est pas actif.',
  'authentication required': 'Ta session a expiré. Reconnecte-toi.',
  'effectif can only be edited before kickoff':
      'L’effectif ne peut plus changer : le match a commencé.',
  'valeur de pronostic hors limites':
      'Le pronostic dépasse la limite autorisée : 99 buts ou 30 clean sheets maximum.',
  'prediction value out of range':
      'Le pronostic dépasse la limite autorisée : 99 buts ou 30 clean sheets maximum.',
  'only a goalkeeper': 'Seul un gardien peut avoir un clean sheet.',
  'clean sheet is impossible':
      'Un clean sheet est impossible si l’adversaire a marqué.',
  'assists cannot exceed goals':
      'Le nombre de passes décisives ne peut pas dépasser le nombre de buts.',
  'motm must be a present player':
      'L’Homme du match doit être un joueur présent.',
  'absent players cannot have statistics':
      'Un joueur absent ne peut pas avoir de statistiques.',
  'absent guests cannot have statistics':
      'Un invité absent ne peut pas avoir de statistiques.',
  'guest names must be present and unique':
      'Les noms des invités doivent être renseignés et uniques.',
  'negative statistics': 'Les statistiques ne peuvent pas être négatives.',
  'duplicate': 'Cet élément existe déjà.',
  'row-level security': 'Tu n’as pas les droits pour cette action.',
  'permission denied': 'Tu n’as pas les droits pour cette action.',
  'jwt expired': 'Ta session a expiré. Reconnecte-toi.',
  'failed host lookup': 'Connexion au serveur impossible. Vérifie ton réseau.',
  'socketexception': 'Connexion au serveur impossible. Vérifie ton réseau.',
  'timeoutexception': _tooSlow,
  // Serveur chargé : demande interrompue, ou file d'attente trop longue.
  'statement timeout': _tooSlow,
  'timed out acquiring connection': _tooSlow,
};

/// Le libellé prévu pour ce message du serveur, ou `null` s'il est inconnu.
String? _knownMessage(String message) {
  final lower = message.toLowerCase();
  for (final entry in _patterns.entries) {
    if (lower.contains(entry.key)) return entry.value;
  }
  return null;
}

/// Associe les messages connus (souvent levés par les fonctions SQL en
/// anglais) à un libellé français. Par défaut, renvoie un message générique
/// plutôt que d'exposer un texte technique.
String _fromMessage(String raw) {
  final message = raw.trim();
  if (message.isEmpty) {
    return 'Une erreur est survenue. Réessaie dans un instant.';
  }
  final lower = message.toLowerCase();

  const knownFrench = [
    'mot de passe',
    'identifiant',
    'saison',
    'adversaire',
    'cote',
    'match',
    'joueur',
    'badge',
    'arborer',
    'obligatoire',
    'invalide',
    'droits',
    'administrateur',
    'composition',
    'effectif',
    'notification',
    'indisponibilité',
    'période',
    'raison',
    // Messages rédigés en français par le serveur, qu'il faut afficher tels
    // quels plutôt que de les remplacer par l'erreur générique.
    'pronostic',
    'le live',
    'ce live',
    'titre',
    'destinataire',
    'prénom',
    'surnom',
    'le nom ',
    'équipe',
    'dispositif',
    'caractères',
    'fenêtre de correction',
    'homme du match',
    'ta session',
    'profil ',
  ];

  final known = _knownMessage(message);
  if (known != null) return known;

  // « Match not found », « Unknown badge »… : les mots « match » ou « badge »
  // ne suffisent pas à faire un message français. L'anglais ne s'affiche pas.
  if (!looksFrench(message) && _englishWords.hasMatch(lower)) {
    return 'Une erreur est survenue. Réessaie dans un instant.';
  }

  // Message déjà rédigé en français par l'application : on le garde tel quel.
  if (knownFrench.any(lower.contains)) return message;

  // Les messages du serveur (Live, compte rendu…) sont rédigés en français
  // simple : on les montre tels quels plutôt qu'un message générique.
  if (looksFrench(message)) return message;

  return 'Une erreur est survenue. Réessaie dans un instant.';
}
