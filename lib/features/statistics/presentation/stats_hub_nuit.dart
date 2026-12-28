part of 'stats_hub_page.dart';

extension _PageNuit on _StatsHubPageState {
  Widget _nuit(BuildContext context, _StatsSection section, bool pronos) {
    return BadgeDisplayScope(
      showBadges: true,
      child: PlayerCardLinkScope(
        enabled: true,
        child: NuitPage(
          titre: 'Stats',
          retour: false,
          actions: pfHomeActions(context),
          large: true,
          // Les titres du tableau restent en haut : pas de fondu par-dessus.
          corps: NotificationListener<ScrollNotification>(
            onNotification: (_) => section == _StatsSection.players,
            child: RefreshIndicator(
              color: Colors.white,
              backgroundColor: NuitCouleurs.rouge,
              onRefresh: () => _relit(section),
              child: CustomScrollView(
                controller: _defilement,
                // Le classement des pronos défile tout seul, dans sa place.
                physics: section == _StatsSection.rankings
                    ? const ClampingScrollPhysics()
                    : const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final deux = c.maxWidth >= NuitPlace.deuxColonnes;
                        final parties = NuitOnglets(
                          nom: 'Stats',
                          choix: [
                            (_StatsSection.players, 'Joueurs'),
                            (_StatsSection.team, 'Équipe'),
                            if (pronos) (_StatsSection.rankings, 'Prono'),
                          ],
                          valeur: section,
                          onChange: _choisitPartie,
                        );
                        final periode = NuitOnglets(
                          nom: 'Période',
                          hauteur: deux ? 50 : 46,
                          choix: const [
                            (StatisticsPeriod.current, 'Actuelle'),
                            (StatisticsPeriod.previous, 'Précédente'),
                            (StatisticsPeriod.allTime, 'Toutes'),
                          ],
                          valeur: _period,
                          onChange: _choisitPeriode,
                        );
                        // Avec la place, les deux choix sur une seule ligne.
                        return deux
                            ? NuitColonnes(
                                gauche: [parties],
                                droite: [periode],
                              )
                            : Column(children: [parties, periode]);
                      },
                    ),
                  ),
                  switch (section) {
                    _StatsSection.players => _PlayersPanel(
                        key: ValueKey(_resetGeneration),
                        period: _period,
                        short: false,
                      ),
                    _StatsSection.team => SliverToBoxAdapter(
                        child: TeamStatisticsPanel(period: _period),
                      ),
                    _StatsSection.rankings => SliverLayoutBuilder(
                        key: ValueKey(_resetGeneration),
                        builder: (context, c) => SliverToBoxAdapter(
                          child: SizedBox(
                            height: math.max(
                              300,
                              c.viewportMainAxisExtent -
                                  c.precedingScrollExtent,
                            ),
                            child: RankingsPanel(period: _period),
                          ),
                        ),
                      ),
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _relit(_StatsSection section) async {
    switch (section) {
      case _StatsSection.players:
        ref.invalidate(statisticsPeriodProvider(_period));
        await ref.read(statisticsPeriodProvider(_period).future);
      case _StatsSection.team:
        ref.invalidate(teamStatisticsPeriodProvider(_period));
        await ref.read(teamStatisticsPeriodProvider(_period).future);
      case _StatsSection.rankings:
        break;
    }
  }
}

/// Le mot en haut de la colonne, puis son nom entier.
const _colonnesNuit = <(_PlayerStatCol, String, String)>[
  (_PlayerStatCol.played, 'Matchs', 'matchs joués'),
  (_PlayerStatCol.goals, 'Buts', 'buts'),
  (_PlayerStatCol.assists, 'Passes décisives', 'passes décisives'),
  (
    _PlayerStatCol.cleanSheets,
    'Clean sheets',
    'clean sheets, les matchs sans but encaissé'
  ),
  (_PlayerStatCol.hdm, 'Homme du match', 'homme du match'),
  (_PlayerStatCol.wins, 'Gagnés', 'matchs gagnés'),
  (_PlayerStatCol.draws, 'Nuls', 'matchs nuls'),
  (_PlayerStatCol.losses, 'Perdus', 'matchs perdus'),
];

const _fondTete = Color(0xFF364152);
const _claire = Color(0xFFDBE3EC);

/// Une ligne par joueur. Le joueur reste à gauche, les chiffres glissent ; les
/// titres des colonnes restent en haut, et glissent avec eux.
class _TableauNuit extends StatefulWidget {
  const _TableauNuit({
    required this.joueurs,
    required this.rangs,
    required this.moi,
    required this.passesSuivies,
    required this.tri,
    required this.surTri,
    required this.valeur,
  });

  final List<PlayerStatistics> joueurs;
  final List<int?> rangs;
  final String? moi;
  final bool passesSuivies;
  final _PlayerStatCol tri;
  final ValueChanged<_PlayerStatCol> surTri;
  final num Function(_PlayerStatCol, PlayerStatistics) valeur;

  @override
  State<_TableauNuit> createState() => _TableauNuitState();
}

class _TableauNuitState extends State<_TableauNuit> {
  final _titres = ScrollController();
  final _chiffres = ScrollController();

  @override
  void initState() {
    super.initState();
    _titres.addListener(() => _suit(_titres, _chiffres));
    _chiffres.addListener(() => _suit(_chiffres, _titres));
  }

  void _suit(ScrollController de, ScrollController vers) {
    if (!de.hasClients || !vers.hasClients) return;
    if ((de.offset - vers.offset).abs() > .5) vers.jumpTo(de.offset);
  }

  @override
  void dispose() {
    _titres.dispose();
    _chiffres.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final echelle = MediaQuery.textScalerOf(context);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        NuitMesures.espace,
        0,
        NuitMesures.espace,
        NuitMesures.espace,
      ),
      sliver: SliverLayoutBuilder(
        builder: (context, c) {
          final g = _GrilleNuit(
            CalendarMesuresNuit(largeur: c.crossAxisExtent, echelle: echelle),
            [
              for (final j in widget.joueurs) capitalizePersonName(j.playerName)
            ],
          );
          return SliverMainAxisGroup(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _TitresNuit(
                  grille: g,
                  tri: widget.tri,
                  surTri: widget.surTri,
                  glisse: _titres,
                ),
              ),
              SliverToBoxAdapter(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(NuitMesures.rayonBulle),
                  ),
                  child: ColoredBox(
                    color: NuitTeinte.ardoise.fond,
                    child: SingleChildScrollView(
                      controller: _chiffres,
                      scrollDirection: Axis.horizontal,
                      physics: const ClampingScrollPhysics(),
                      child: SizedBox(
                        width: g.total,
                        child: NuitLignes([
                          for (final (i, j) in widget.joueurs.indexed)
                            _ligne(g, j, widget.rangs[i]),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _ligne(_GrilleNuit g, PlayerStatistics j, int? rang) {
    final moi = widget.moi != null && j.profileId == widget.moi;
    final nom = capitalizePersonName(j.playerName);
    final encre = moi ? NuitCouleurs.sol : NuitCouleurs.encre;
    return PlayerCardLink(
      playerKey: (
        profileId: j.profileId,
        fullName: j.fullName,
        isGoalkeeper: j.isGoalkeeper,
      ),
      child: ColoredBox(
        color: moi ? Colors.white : Colors.transparent,
        child: _RangeeNuit(
          grille: g,
          glisse: _chiffres,
          joueur: Container(
            constraints: const BoxConstraints(minHeight: 62),
            padding: const EdgeInsets.fromLTRB(8, 3, 6, 3),
            decoration: BoxDecoration(
              color: moi ? Colors.white : NuitTeinte.ardoise.fond,
              border: Border(
                right: BorderSide(
                  color:
                      moi ? const Color(0x240B0F14) : const Color(0x1FFFFFFF),
                ),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: g.rang,
                  child: Text(
                    rang == null ? '–' : '$rang',
                    textAlign: TextAlign.right,
                    softWrap: false,
                    style: NuitTexte.texte.copyWith(
                      color: moi ? const Color(0xFF3B4653) : NuitCouleurs.gris,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                PhotoMembre(profil: j.profileId, nom: nom, taille: 36),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    nom,
                    textScaler: g.echelleDe(nom),
                    style: _GrilleNuit.nom.copyWith(color: encre),
                  ),
                ),
                BadgeDuJoueur(profileId: j.profileId, hauteur: 54),
              ],
            ),
          ),
          colonnes: [
            for (final (col, _, entier) in _colonnesNuit)
              _chiffre(
                nom,
                entier,
                col == _PlayerStatCol.assists && !widget.passesSuivies
                    ? null
                    : widget.valeur(col, j),
                tri: col == widget.tri,
                moi: moi,
              ),
          ],
        ),
      ),
    );
  }

  // Chaque chiffre est lu avec le nom du joueur et de sa colonne.
  Widget _chiffre(
    String nom,
    String colonne,
    num? valeur, {
    required bool tri,
    required bool moi,
  }) =>
      Semantics(
        container: true,
        label: '$nom, $colonne : ${valeur ?? 'non suivi'}',
        excludeSemantics: true,
        child: Container(
          alignment: Alignment.center,
          color: !tri
              ? null
              : moi
                  ? const Color(0x1A0B0F14)
                  : const Color(0x17FFFFFF),
          child: Text(
            valeur == null ? '–' : '$valeur',
            softWrap: false,
            style: (tri ? NuitTexte.texte.enDemi : NuitTexte.texte).copyWith(
              color: moi
                  ? NuitCouleurs.sol
                  : tri
                      ? Colors.white
                      : _claire,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      );
}

/// Les largeurs du tableau. On voit toujours la moitié de la colonne suivante :
/// on comprend que ça glisse. Sur grand écran, tout tient.
class _GrilleNuit {
  _GrilleNuit(this.m, List<String> noms) {
    rang = m.echelle.scale(17);
    final fixe = 8 + rang + 6 + 36 + 6 + 40 + 6 + 1;
    final voulu = noms.fold<double>(
      0,
      (l, n) => math.max(l, _mot(n)),
    );
    final mot = _colonnesNuit.fold<double>(
      46,
      (l, c) => math.max(l, m.motDe(c.$2, tete.enDemi)),
    );
    // Il reste au moins la place d'une colonne et demie de chiffres.
    joueur = math.max(188, math.min(fixe + voulu, m.largeur - 1.5 * mot));
    _place = joueur - fixe;
    final reste = m.largeur - joueur;
    final n = (reste / mot - .5).floor();
    colonne = reste >= mot * _colonnesNuit.length
        ? reste / _colonnesNuit.length
        : math.max(mot, reste / (math.max(1, n) + .5));
  }

  static final nom = NuitTexte.texte.enDemi.copyWith(height: 20 / 18);
  static final tete = NuitTexte.petit.copyWith(height: 16 / 15);

  final CalendarMesuresNuit m;
  late final double rang;
  late final double joueur;
  late final double colonne;
  late final double _place;

  double get total => joueur + colonne * _colonnesNuit.length;

  /// Le morceau le plus long d'un nom, qui se coupe après un espace ou un
  /// trait d'union.
  double _mot(String t) => t.split(RegExp(r'\s+|(?<=-)')).fold<double>(
        0,
        (l, p) => math.max(l, m.largeurDe(p, nom) * 1.03),
      );

  /// Un mot trop long rétrécit au lieu de se couper en deux.
  TextScaler echelleDe(String nom) {
    final mot = _mot(nom);
    if (mot <= _place) return m.echelle;
    return TextScaler.linear(m.echelle.scale(18) / 18 * _place / mot);
  }
}

/// Le joueur, collé à gauche, puis ses colonnes qui passent dessous.
class _RangeeNuit extends StatelessWidget {
  const _RangeeNuit({
    required this.grille,
    required this.glisse,
    required this.joueur,
    required this.colonnes,
  });

  final _GrilleNuit grille;
  final ScrollController glisse;
  final Widget joueur;
  final List<Widget> colonnes;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          // Le joueur en dernier : il se dessine par-dessus les chiffres.
          textDirection: TextDirection.rtl,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final c in colonnes.reversed)
              SizedBox(width: grille.colonne, child: c),
            SizedBox(
              width: grille.joueur,
              child: AnimatedBuilder(
                animation: glisse,
                builder: (context, enfant) => Transform.translate(
                  offset: Offset(glisse.hasClients ? glisse.offset : 0, 0),
                  child: enfant,
                ),
                child: joueur,
              ),
            ),
          ],
        ),
      );
}

class _TitresNuit extends SliverPersistentHeaderDelegate {
  _TitresNuit({
    required this.grille,
    required this.tri,
    required this.surTri,
    required this.glisse,
  }) : _phrase = grille.m.hauteurDe(
          'Classés par ${_nomDe(tri)}',
          NuitTexte.petit.enDemi,
          grille.m.largeur - 2 * NuitMesures.marge,
        );

  final _GrilleNuit grille;
  final _PlayerStatCol tri;
  final ValueChanged<_PlayerStatCol> surTri;
  final ScrollController glisse;
  final double _phrase;

  static String _nomDe(_PlayerStatCol c) => c == _PlayerStatCol.name
      ? 'nom'
      : _colonnesNuit.firstWhere((e) => e.$1 == c).$3;

  double get _boutons => _colonnesNuit.fold<double>(
        58,
        (h, c) => math.max(
          h,
          12 +
              grille.m.hauteurDe(
                c.$2,
                _GrilleNuit.tete.enDemi,
                grille.colonne - 2,
              ),
        ),
      );

  @override
  double get minExtent => 10 + _phrase + _boutons + 1;

  @override
  double get maxExtent => minExtent;

  @override
  Widget build(BuildContext context, double cache, bool dessus) {
    return ClipRRect(
      // Une fois en haut, les lignes passent dessous : plus de coins ronds.
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(math.max(0, NuitMesures.rayonBulle - cache)),
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: _fondTete,
          border: Border(bottom: BorderSide(color: NuitCouleurs.sol)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NuitMesures.marge,
                8,
                NuitMesures.marge,
                2,
              ),
              child: SizedBox(
                height: _phrase,
                child: Text.rich(
                  TextSpan(
                    text: 'Classés par ',
                    children: [
                      TextSpan(
                        text: _nomDe(tri),
                        style: NuitTexte.petit.enDemi
                            .copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                  style: NuitTexte.petit.copyWith(color: _claire),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: glisse,
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: SizedBox(
                  width: grille.total,
                  child: _RangeeNuit(
                    grille: grille,
                    glisse: glisse,
                    joueur: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: _fondTete,
                        border: Border(
                          right: BorderSide(color: Color(0x1FFFFFFF)),
                        ),
                      ),
                      child: _bouton(_PlayerStatCol.name, 'Joueur', 'Nom'),
                    ),
                    colonnes: [
                      for (final (c, mot, entier) in _colonnesNuit)
                        _bouton(c, mot, entier),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bouton(_PlayerStatCol c, String mot, String entier) {
    final choisi = c == tri;
    final nom = c == _PlayerStatCol.name;
    return Semantics(
      container: true,
      button: true,
      selected: choisi,
      label: 'Classer par $entier',
      excludeSemantics: true,
      onTap: () => surTri(c),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => surTri(c),
        child: Container(
          alignment: nom ? Alignment.centerLeft : Alignment.center,
          padding: nom
              ? const EdgeInsets.only(left: NuitMesures.marge)
              : EdgeInsets.zero,
          foregroundDecoration: choisi
              ? const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Colors.white, width: 3),
                  ),
                )
              : null,
          child: Text(
            mot,
            textAlign: nom ? TextAlign.left : TextAlign.center,
            style: choisi
                ? _GrilleNuit.tete.enDemi.copyWith(color: Colors.white)
                : _GrilleNuit.tete.copyWith(color: _claire),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _TitresNuit o) => true;
}
