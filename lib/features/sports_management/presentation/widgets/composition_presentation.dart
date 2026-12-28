import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/club/club_kits.dart';

import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/film_nuit.dart';
import 'package:flutter/material.dart';

/// Le coach présenté à la fin de la vidéo, quand il s'est dit présent.
class CompositionPresentationCoach {
  const CompositionPresentationCoach({
    required this.id,
    required this.name,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String? photoUrl;
}

/// Tout ce que la vidéo de la composition affiche.
class CompositionPresentationData {
  const CompositionPresentationData({
    required this.homeName,
    required this.awayName,
    required this.ownIsHome,
    required this.field,
    this.bench = const [],
    this.coach,
    this.kickoffAt,
    this.typeLabel,
    this.address,
    this.formationCode,
    this.kit,
  });

  /// Couleurs capturées pour cette vidéo (joueurs et gardien).
  final ClubKit? kit;

  final String homeName;
  final String awayName;
  final bool ownIsHome;

  /// Titulaires, déjà alignés sur le dispositif comme sur l'écran
  /// Composition : la vidéo les pose exactement là où l'écran les montre.
  final List<MatchCompositionEntry> field;
  final List<MatchCompositionEntry> bench;
  final CompositionPresentationCoach? coach;
  final DateTime? kickoffAt;

  /// « Amical », « Championnat · J4 »…
  final String? typeLabel;
  final String? address;
  final String? formationCode;
}

/// Repères de la vraie page sur laquelle la vidéo se pose : [pitch] sur le
/// terrain, [area] sur le bloc terrain + remplaçants.
///
/// Avec eux, la vidéo se pose sur la page elle-même, laissée visible dessous,
/// puis se referme d'elle-même : on retombe exactement sur ce qu'on avait.
class CompositionLanding {
  final GlobalKey pitch = GlobalKey(debugLabel: 'compo-landing-pitch');
  final GlobalKey area = GlobalKey(debugLabel: 'compo-landing-area');

  bool get isOnScreen {
    final box = pitch.currentContext?.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize;
  }
}

/// Ouvre la vidéo de la composition en plein écran.
Future<void> showCompositionPresentation(
  BuildContext context, {
  required CompositionPresentationData data,
  CompositionLanding? landing,
}) {
  if (!ClubRules.enabled(ClubFeature.compositionVideo)) {
    return Future<void>.value();
  }
  return montreFilmNuit(
    context,
    data: data,
    landing: landing != null && landing.isOnScreen ? landing : null,
  );
}
