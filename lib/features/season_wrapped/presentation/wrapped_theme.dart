import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// L'habillage d'un écran : fond, couleur des chiffres, motif.
///
/// Huit écrans du même fond se ressembleraient tous. La rotation des
/// habillages donne au bilan son rythme — et l'inversion rouge sur anthracite
/// marque les moments forts.
class WrappedSkin {
  const WrappedSkin({
    required this.text,
  });

  final Color text;

  static const WrappedSkin royal = WrappedSkin(
    text: AppTheme.textPrimary,
  );

  /// L'inversion : fond rouge clair, encre anthracite. Réservée aux écrans qu'on
  /// veut faire claquer.
  static const WrappedSkin flash = WrappedSkin(
    text: AppTheme.background,
  );

  static WrappedSkin get deep => WrappedSkin(
        text: AppTheme.textPrimary,
      );
}

/// Nombre de joueurs classés : permet d'écrire « 8e sur 19 » plutôt que « 8E »
/// (sans lui, la pastille ne disait pas « parmi qui »).
class WrappedRosterSize extends InheritedWidget {
  const WrappedRosterSize(
      {super.key, required this.size, required super.child});

  final int? size;

  static int? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WrappedRosterSize>()?.size;

  @override
  bool updateShouldNotify(WrappedRosterSize old) => old.size != size;
}

class WrappedRankBadge extends StatelessWidget {
  const WrappedRankBadge({
    super.key,
    required this.rank,
    this.outOf,
  });

  final int rank;

  /// Taille du classement (sinon celle de l'effectif).
  final int? outOf;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Text(
        _label(context),
        style: NuitTexte.texte.enDemi
            .copyWith(color: NuitCouleurs.sol, height: 22 / 18),
      ),
    );
  }

  String _label(BuildContext context) {
    final total = outOf ?? WrappedRosterSize.of(context);
    final base = wrappedOrdinal(rank);
    return total != null && total >= rank && total > 1
        ? '$base sur $total'
        : base;
  }
}

/// « 1er », puis « 2e », « 3e »…
String wrappedOrdinal(int rank) => rank == 1 ? '1er' : '${rank}e';
