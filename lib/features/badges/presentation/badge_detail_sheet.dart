import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/word_safe_text.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_nuit.dart';
import 'package:petit_filet/features/players/presentation/photo_membre.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'badge_detail_nuit.dart';

/// Ouvre la feuille de détail d'un badge : sa description, tout son barème
/// (chaque palier + sa description). [showLadder] à false n'affiche que le badge lui-même,
/// sans les autres paliers de sa famille. [owned] à false montre l'emblème en
/// noir et blanc, sous cadenas ; [showHolders] ajoute la liste des membres du
/// club qui l'ont obtenu. [value] et [stars] : le badge tel qu'il a été gagné.
void showBadgeDetailSheet(
  BuildContext context,
  BadgeDef badge, {
  int? wonYear,
  int? value,
  int stars = 1,
  bool isFeatured = false,
  bool showLadder = true,
  bool owned = true,
  bool showHolders = false,
  VoidCallback? onToggleFeatured,
}) {
  nuitFeuilleLibre<void>(
    context,
    contenu: (_) => BadgeDetailSheet(
      badge: badge,
      wonYear: wonYear,
      value: value,
      stars: stars,
      isFeatured: isFeatured,
      showLadder: showLadder,
      owned: owned,
      showHolders: showHolders,
      onToggleFeatured: onToggleFeatured,
    ),
  );
}

class BadgeDetailSheet extends ConsumerWidget {
  const BadgeDetailSheet({
    super.key,
    required this.badge,
    this.wonYear,
    this.value,
    this.stars = 1,
    this.isFeatured = false,
    this.showLadder = true,
    this.owned = true,
    this.showHolders = false,
    this.onToggleFeatured,
  });

  final BadgeDef badge;

  /// Badge du Ballon d'or : année de la victoire de la personne affichée.
  final int? wonYear;
  final int? value;
  final int stars;
  final bool isFeatured;
  final bool showLadder;
  final bool owned;
  final bool showHolders;
  final VoidCallback? onToggleFeatured;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref
        .watch(badgeCatalogProvider)
        .maybeWhen(data: (c) => c, orElse: () => const <BadgeDef>[]);

    // Une mise à jour d'image invalide badgeCatalogProvider. On repart donc
    // immédiatement du badge frais au lieu de conserver l'objet passé à
    // l'ouverture de la feuille.
    final currentBadge = catalog.cast<BadgeDef?>().firstWhere(
              (b) => b?.code == badge.code,
              orElse: () => null,
            ) ??
        badge;

    final tiers = (currentBadge.metric == null || currentBadge.standalone)
        ? <BadgeDef>[currentBadge]
        : (catalog
            .where(
              (b) =>
                  b.metric == currentBadge.metric &&
                  b.kind == currentBadge.kind &&
                  !b.standalone,
            )
            .toList()
          ..sort((a, b) => (a.threshold ?? 0).compareTo(b.threshold ?? 0)));
    final ladder = tiers.isEmpty ? <BadgeDef>[currentBadge] : tiers;
    return _FeuilleBadgeNuit(
      feuille: this,
      badge: currentBadge,
      paliers: showLadder && ladder.length > 1 ? ladder : const [],
    );
  }
}
