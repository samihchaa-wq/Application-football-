import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/word_safe_text.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/badges/presentation/locked_badge_emblem.dart';

/// L'or des badges, des jauges et du premier du club.
const orNuit = Color(0xFFFFC53D);

/// Le badge de l'appli, sans y toucher.
class EmblemeNuit extends StatelessWidget {
  const EmblemeNuit(
    this.def, {
    required this.largeur,
    this.valeur,
    this.annee,
    this.etoiles = 1,
    this.cadenas = false,
    super.key,
  });

  final BadgeDef def;
  final double largeur;
  final int? valeur;
  final int? annee;
  final int etoiles;

  /// Pas encore gagné : en noir et blanc, sous cadenas.
  final bool cadenas;

  @override
  Widget build(BuildContext context) {
    final e = BadgeEmblem(
      emoji: def.emoji,
      imageUrl: def.imageUrl,
      color: def.color,
      baremeLabel: baremeLabelFor(def.metric, valeur),
      descriptor: _socle(def, annee),
      showStar: def.hasStar,
      starCount: etoiles,
      size: largeur,
    );
    return ExcludeSemantics(
      child: cadenas ? LockedBadgeEmblem(emblem: e, size: largeur) : e,
    );
  }
}

BadgeDescriptor _socle(BadgeDef def, int? annee) => badgeDescriptorFor(
      code: def.code,
      metric: def.metric,
      category: def.category,
      name: def.name,
      year: annee,
    );

/// Ce que le badge compte, en clair : « Buts, saison », « En un match ».
/// Vide quand son nom suffit.
String badgeCompteNuit(BadgeDef def, {int? annee}) {
  if (def.isBallonDor) return annee == null ? '' : '$annee';
  if (def.metric?.startsWith('title_') ?? false) return 'Saison';
  if (def.metric == 'app_days') return 'Jours sur l’appli';
  final s = _socle(def, annee);
  if (s.period case final p?) {
    final quoi = switch (s.label) {
      'PASSES D.' => 'Passes décisives',
      'HDM' => 'Homme du match',
      final l => '${l[0]}${l.substring(1).toLowerCase()}',
    };
    return '$quoi, ${p.toLowerCase()}';
  }
  return def.category == 'faits_de_jeu' ? 'En un match' : '';
}

/// Quatre badges par ligne au téléphone, cinq ou plus dès que la place le permet.
class GrilleBadgesNuit extends StatelessWidget {
  const GrilleBadgesNuit(this.tuiles, {super.key});

  final List<Widget> tuiles;

  static const _ecart = 8.0;

  /// Largeur d'une tuile à partir de laquelle on en ajoute une de plus.
  static const _tuile = 76.0;

  static int parLigne(double largeur) =>
      math.max(4, (largeur + _ecart) ~/ (_tuile + _ecart));

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 16),
        child: LayoutBuilder(
          builder: (context, place) {
            final n = parLigne(place.maxWidth);
            return Column(
              children: [
                for (var i = 0; i < tuiles.length; i += n) ...[
                  if (i > 0) const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var j = i; j < i + n; j++) ...[
                        if (j > i) const SizedBox(width: _ecart),
                        Expanded(
                          child:
                              j < tuiles.length ? tuiles[j] : const SizedBox(),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      );
}

/// Un badge, son nom, et ce qu'il compte.
class TuileBadgeNuit extends StatelessWidget {
  const TuileBadgeNuit({
    required this.nom,
    required this.embleme,
    this.dit = '',
    this.styleDit,
    this.onTap,
    super.key,
  });

  TuileBadgeNuit.gagne(
    ArmoireBadge b, {
    required this.onTap,
    bool porte = false,
    bool neuf = true,
    super.key,
  })  : nom = b.def.name,
        embleme = EmblemeNuit(
          b.def,
          largeur: 84,
          valeur: b.displayValue,
          annee: b.wonYear,
          etoiles: b.stars,
        ),
        dit = porte
            ? 'Arboré'
            : neuf && b.isNew
                ? 'Nouveau'
                : badgeCompteNuit(b.def, annee: b.wonYear),
        styleDit = porte
            ? NuitTexte.petit.copyWith(color: orNuit)
            : neuf && b.isNew
                ? NuitTexte.petit.enDemi.copyWith(color: Colors.white)
                : null;

  /// Le carré noir d'un badge que personne n'a encore gagné.
  const TuileBadgeNuit.mystere({super.key})
      : nom = 'Mystère',
        embleme = const _Mystere(),
        dit = '',
        styleDit = null,
        onTap = null;

  final String nom;
  final Widget embleme;
  final String dit;
  final TextStyle? styleDit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final h = Column(
      children: [
        // Le badge rétrécit avec sa tuile, sans changer de forme.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            width: 84,
            height: 134,
            alignment: Alignment.bottomCenter,
            child: embleme,
          ),
        ),
        const SizedBox(height: 7),
        WordSafeText(
          nom,
          textAlign: TextAlign.center,
          minScale: .4,
          style: NuitTexte.petit.copyWith(height: 17 / 15),
        ),
        if (dit.isNotEmpty)
          WordSafeText(
            dit,
            textAlign: TextAlign.center,
            minScale: .4,
            style:
                (styleDit ?? NuitTexte.petit.enGris).copyWith(height: 18 / 15),
          ),
      ],
    );
    return MergeSemantics(
      child: onTap == null
          ? h
          : Semantics(
              button: true,
              child: NuitAppui(onTap: onTap, echelle: .95, child: h),
            ),
    );
  }
}

class _Mystere extends StatelessWidget {
  const _Mystere();

  @override
  Widget build(BuildContext context) => Container(
        width: 84,
        height: 125,
        decoration: BoxDecoration(
          color: NuitCouleurs.sol,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          NuitIcones.cadenas,
          size: 34,
          color: NuitCouleurs.gris,
        ),
      );
}
