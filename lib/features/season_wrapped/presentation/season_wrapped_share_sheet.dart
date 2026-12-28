import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/domain/wrapped_stat_selection.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_theme.dart';
import 'package:flutter/material.dart';

part 'fiche_annee_nuit.dart';

/// Taille logique des images partagées. Capturées à trois fois cette taille,
/// elles sortent en 1080 × 1350, le format portrait des messageries.
const double kSeasonWrappedShareWidth = 360;

const double kSeasonWrappedSharePixelRatio = 3;

/// La saison entière : les neuf critères sur une seule image.
class SeasonWrappedFullShareSheet extends StatelessWidget {
  const SeasonWrappedFullShareSheet({
    super.key,
    required this.wrapped,
    required this.playerName,
    this.statsMask = WrappedStatOption.allMask,
  });

  final SeasonWrapped wrapped;
  final int statsMask;
  final String? playerName;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: NuitCouleurs.sol,
      child: SizedBox(
        width: kSeasonWrappedShareWidth,
        child: FicheAnneeNuit(
          wrapped: wrapped,
          playerName: playerName,
          statsMask: statsMask,
        ),
      ),
    );
  }
}
