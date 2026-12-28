import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/club/club_identity.dart';

/// Titre d'onglet du navigateur pour une adresse de l'appli.
///
/// Sans lui, l'onglet affiche toujours le seul nom de l'appli : une personne
/// qui utilise un lecteur d'écran n'entend aucun changement quand elle
/// change de page, et l'historique du navigateur n'est qu'une liste de
/// « Petit Filet » identiques.
@visibleForTesting
String pageTitleForPath(String path) {
  final label = _pageLabel(path);
  return label == null
      ? ClubIdentity.appName
      : '$label · ${ClubIdentity.appName}';
}

const _legalLabels = {
  'mentions': 'Mentions légales',
  'cgu': 'Conditions générales d’utilisation',
  'confidentialite': 'Politique de confidentialité',
  'cgv': 'Conditions d’abonnement',
  'donnees-club': 'Traitement des données',
};

String? _pageLabel(String path) {
  final segments = path.split('/').where((s) => s.isNotEmpty).toList();
  if (segments.isEmpty) return null;
  final first = segments.first;
  final second = segments.length > 1 ? segments[1] : null;
  switch (first) {
    case 'auth':
      return switch (second) {
        'sign-in' => 'Connexion',
        'register' => 'Inscription',
        'choose-club' => 'Choisir un club',
        'confirm-email' => 'Confirmer ton e-mail',
        _ => null,
      };
    case 'legal':
      return second == null ? null : _legalLabels[second];
    case 'control':
      return 'Console gestionnaire';
    case 'matches':
      if (segments.length == 1) return 'Calendrier';
      return switch (segments.last) {
        'lineup' || 'composition' => 'Composition',
        'vote' => 'Vote',
        'finalize' => 'Fin du match',
        'prediction' => 'Pronostic',
        'guests' => 'Invités',
        _ => 'Match',
      };
    case 'admin':
      return 'Administration';
    case 'more':
      return 'Paramètres';
    case 'effectif' || 'players':
      return 'Effectif';
    case 'profile':
      return 'Profil';
    case 'armoire':
      return 'Badges';
    case 'notifications' || 'notification-settings':
      return 'Notifications';
    case 'unavailability':
      return 'Indisponibilité';
    case 'stats' || 'statistics':
      return 'Statistiques';
    case 'pronos' || 'predictions':
      return 'Pronostics';
    case 'wrapped':
      return second == 'ceremony' ? 'Cérémonie' : 'Bilan de l’année';
    case 'waitlist':
      return 'Liste d’attente';
  }
  return null;
}

/// Adresse de l'écran réellement affiché.
///
/// `currentConfiguration.uri` ignore les écrans ouverts par-dessus un autre
/// (`context.push`) : la cérémonie ouverte depuis l'Accueil passait pour
/// l'Accueil, avec son titre d'onglet et ses bandeaux.
String currentRoutePath(GoRouter router) {
  final configuration = router.routerDelegate.currentConfiguration;
  return configuration.isEmpty || configuration.isError
      ? configuration.uri.path
      : configuration.last.matchedLocation;
}

/// Tient le titre de l'onglet à jour. À placer une fois dans l'arbre.
class PageTitleSync extends StatelessWidget {
  const PageTitleSync({required this.router, super.key});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: router.routerDelegate,
      builder: (context, _) {
        final title = pageTitleForPath(currentRoutePath(router));
        SystemChrome.setApplicationSwitcherDescription(
          ApplicationSwitcherDescription(label: title),
        );
        return const SizedBox.shrink();
      },
    );
  }
}
