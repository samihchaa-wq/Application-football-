part of 'season_wrapped_share_sheet.dart';

/// La fiche de l'année, nouveau design : la même à l'écran et dans l'image
/// partagée. Toutes les lignes ont la même taille.
class FicheAnneeNuit extends StatelessWidget {
  const FicheAnneeNuit({
    required this.wrapped,
    required this.playerName,
    required this.statsMask,
    super.key,
  });

  final SeasonWrapped wrapped;
  final String? playerName;
  final int statsMask;

  @override
  Widget build(BuildContext context) {
    const marge = NuitMesures.marge;
    final stats = wrapped.ficheStatsForMask(statsMask);
    final nom = (playerName ?? '').trim();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: NuitCouleurs.sol,
        borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(marge, 12, marge, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${ClubIdentity.name}, ${wrapped.seasonName}',
                  style: NuitTexte.petit.enGris,
                ),
                Text(
                  'Mon année',
                  style: NuitTexte.grand.copyWith(height: 30 / 24),
                ),
              ],
            ),
          ),
          for (final (i, s) in stats.indexed) _ligne(s, i.isEven),
          if (nom.isEmpty)
            const SizedBox(height: 12)
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(marge, 8, marge, 12),
              child: Text(nom, style: NuitTexte.grand),
            ),
        ],
      ),
    );
  }

  Widget _ligne(SeasonWrappedStat s, bool teinte) {
    final texte = NuitTexte.texte.copyWith(height: 22 / 18);
    return MergeSemantics(
      child: Container(
        color: teinte ? NuitTeinte.ardoise.fond : null,
        padding: const EdgeInsets.symmetric(
          horizontal: NuitMesures.marge,
          vertical: 3,
        ),
        child: LayoutBuilder(
          builder: (context, c) => Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(_nom(s), style: texte.enGris)),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: c.maxWidth * .46),
                child: Text(
                  // « 12 V, 4 N, 5 D », « – » quand il n'y a pas de chiffre.
                  s.value.replaceAll(' · ', ', ').replaceAll('\u2014', '–'),
                  textAlign: TextAlign.right,
                  style: texte.enDemi,
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 28),
                child: Text(
                  s.isRanked ? wrappedOrdinal(s.rank!) : '',
                  textAlign: TextAlign.right,
                  style: NuitTexte.petit.copyWith(height: 22 / 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Sans abréviation.
  static String _nom(SeasonWrappedStat s) => switch (s.shortLabel) {
        '% de victoire' => 'Pourcentage de victoires',
        'Ton 1er supporter' => s.label,
        final n => n,
      };
}
