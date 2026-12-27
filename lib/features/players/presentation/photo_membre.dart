import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';

/// Les photos de l'effectif de la saison, par compte. Vide tant que l'effectif
/// n'est pas lu, ou s'il ne peut pas l'être : la silhouette suffit alors.
final photosMembresProvider =
    Provider.autoDispose<Map<String, RosterPlayer>>((ref) {
  final saison = ref.watch(openSeasonIdProvider).valueOrNull;
  if (saison == null) return const {};
  return {
    for (final p in ref.watch(rosterProvider(saison)).valueOrNull ??
        const <RosterPlayer>[])
      if (p.linkedProfileId case final id?) id: p,
  };
});

/// La photo d'une personne dont l'écran ne connaît que le compte.
class PhotoMembre extends ConsumerWidget {
  const PhotoMembre({
    required this.profil,
    required this.nom,
    this.taille = 40,
    super.key,
  });

  final String? profil;
  final String nom;
  final double taille;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(photosMembresProvider)[profil];
    return PlayerAvatar(
      photoUrl: p?.photoUrl,
      name: nom,
      isGoalkeeper: p?.isGoalkeeper ?? false,
      size: taille,
    );
  }
}
