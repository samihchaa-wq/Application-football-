part of 'player_stat_ranking_page.dart';

/// Le tableau d'un classement : le rang, la photo, le nom et les chiffres.
class _ClassementNuit extends StatelessWidget {
  const _ClassementNuit({
    required this.lignes,
    required this.stat,
    required this.mini,
    required this.moi,
    required this.cleMoi,
  });

  final List<PlayerStatRankingEntry> lignes;
  final PlayerStat stat;

  /// Les matchs qu'il faut pour être classé.
  final int mini;

  /// La ligne du joueur d'où l'on vient, ou -1.
  final int moi;
  final GlobalKey cleMoi;

  bool get _matchs => stat != PlayerStat.matches;

  @override
  Widget build(BuildContext context) {
    final coupe = lignes.indexWhere((e) => !e.isRanked);
    final tete = NuitTexte.petit;
    return NuitBulle(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: NuitTeinte.ardoise.bandeau,
            padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
            child: Row(
              children: [
                Expanded(child: Text('Joueur', style: tete)),
                _case(stat.fullColumnLabel, 62, tete.enFort),
                if (_matchs) _case('Matchs', 58, tete),
              ],
            ),
          ),
          NuitLignes([
            for (final (i, e) in lignes.indexed)
              if (i == coupe)
                NuitLignes([_note(), _ligne(e, i == moi)])
              else
                _ligne(e, i == moi),
          ]),
        ],
      ),
    );
  }

  Widget _case(String t, double largeur, TextStyle style) => Padding(
        padding: const EdgeInsets.only(left: 8),
        child: SizedBox(
          width: largeur,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              t,
              style: style.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      );

  Widget _note() => Container(
        color: const Color(0x520B0F14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Text(
          'Pas classés : moins de $mini matchs',
          style: NuitTexte.petit.enGris,
        ),
      );

  Widget _ligne(PlayerStatRankingEntry e, bool ici) {
    final j = e.player;
    final nom = capitalizePersonName(j.playerName);
    final encre = ici ? NuitCouleurs.sol : NuitCouleurs.encre;
    final texte = NuitTexte.texte.copyWith(color: encre);
    return ColoredBox(
      key: ici ? cleMoi : null,
      color: ici ? Colors.white : Colors.transparent,
      child: PlayerCardLink(
        playerKey: (
          profileId: j.profileId,
          fullName: j.fullName,
          isGoalkeeper: j.isGoalkeeper,
        ),
        child: MergeSemantics(
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
            child: Row(
              children: [
                SizedBox(
                  width: 26,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      e.rank == null ? '–' : '${e.rank}',
                      style: NuitTexte.texte.enChiffres.copyWith(
                        color:
                            ici ? const Color(0xFF3B4653) : NuitCouleurs.gris,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PhotoMembre(profil: j.profileId, nom: nom, taille: 32),
                const SizedBox(width: 8),
                Expanded(
                  child: WordSafeText(
                    nom,
                    minScale: .4,
                    style: ici ? texte.enDemi : texte,
                  ),
                ),
                _case(stat.display(j), 62, texte.enFort),
                if (_matchs) _case(PlayerStat.matches.display(j), 58, texte),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
