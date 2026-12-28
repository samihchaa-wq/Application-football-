part of 'pronos_hub_page.dart';

const _colonnesNuit = <(_LbCol, String)>[
  (_LbCol.pronos, 'Pronos'),
  (_LbCol.first, 'Bons'),
  (_LbCol.second, 'Exacts'),
  (_LbCol.points, 'Points'),
];

/// Une ligne du classement, prête à écrire.
typedef _PronoLigne = ({
  String? profileId,
  String nom,
  int rang,
  bool moi,
  Map<_LbCol, String> valeurs,
});

/// Le classement des pronos dans le nouveau design. Toucher un titre de colonne
/// classe dessus ; ta ligne est en blanc.
class _ClassementNuit extends StatelessWidget {
  const _ClassementNuit({
    required this.lignes,
    required this.tri,
    required this.surTri,
  });

  final List<_PronoLigne> lignes;
  final _LbCol tri;
  final ValueChanged<_LbCol> surTri;

  static const _clair = Color(0xFFDBE3EC);

  @override
  Widget build(BuildContext context) {
    final t = MediaQuery.textScalerOf(context).scale(10) / 10;
    // Texte très agrandi : les chiffres passent sous le nom.
    final serre = t > 1.25 && MediaQuery.sizeOf(context).width < 500;
    return NuitBulle(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: NuitTeinte.ardoise.bandeau,
            child: _rangee(
              t: t,
              serre: serre,
              nom: _titre(_LbCol.name, 'Joueur', gauche: true),
              cases: [for (final (c, mot) in _colonnesNuit) _titre(c, mot)],
            ),
          ),
          NuitLignes([for (final l in lignes) _joueur(l, t, serre)]),
        ],
      ),
    );
  }

  Widget _rangee({
    required double t,
    required bool serre,
    required Widget nom,
    required List<Widget> cases,
  }) {
    final chiffres = [
      for (final (i, c) in cases.indexed)
        serre
            ? Expanded(child: c)
            : SizedBox(width: (i == cases.length - 1 ? 52 : 44) * t, child: c),
    ];
    if (serre) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [nom, Row(children: chiffres)],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Row(children: [Expanded(child: nom), ...chiffres]),
    );
  }

  Widget _titre(_LbCol c, String mot, {bool gauche = false}) {
    final ici = c == tri;
    return Semantics(
      container: true,
      button: true,
      selected: ici,
      label: 'Classer par $mot',
      excludeSemantics: true,
      onTap: () => surTri(c),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => surTri(c),
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          alignment: gauche ? Alignment.centerLeft : Alignment.center,
          padding: EdgeInsets.only(left: gauche ? 14 : 0),
          foregroundDecoration: ici
              ? const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Colors.white, width: 3),
                  ),
                )
              : null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              mot,
              style: (ici ? NuitTexte.petit.enDemi : NuitTexte.petit)
                  .copyWith(color: ici ? Colors.white : _clair),
            ),
          ),
        ),
      ),
    );
  }

  /// Un mot trop long rétrécit au lieu de se couper en deux, comme dans
  /// « Joueurs ».
  Widget _nom(_PronoLigne l) {
    final style = l.moi
        ? NuitTexte.texte.enDemi.copyWith(color: NuitCouleurs.sol)
        : NuitTexte.texte;
    return LayoutBuilder(
      builder: (context, c) {
        final echelle = MediaQuery.textScalerOf(context);
        final mot = CalendarMesuresNuit(largeur: c.maxWidth, echelle: echelle)
            .motDe(l.nom, style);
        return Text(
          l.nom,
          style: style,
          textScaler: mot <= c.maxWidth
              ? echelle
              : TextScaler.linear(
                  echelle.scale(18) / 18 * c.maxWidth / mot,
                ),
        );
      },
    );
  }

  Widget _joueur(_PronoLigne l, double t, bool serre) {
    final ligne = Container(
      color: l.moi ? Colors.white : null,
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(vertical: 4),
      alignment: Alignment.center,
      child: _rangee(
        t: t,
        serre: serre,
        nom: Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Row(
            children: [
              SizedBox(
                width: 20 * t,
                child: Text(
                  '${l.rang}',
                  textAlign: TextAlign.right,
                  style: NuitTexte.texte.copyWith(
                    color: l.moi ? const Color(0xFF3B4653) : NuitCouleurs.gris,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              PhotoMembre(profil: l.profileId, nom: l.nom, taille: 32),
              const SizedBox(width: 6),
              Expanded(child: _nom(l)),
              BadgeDuJoueur(profileId: l.profileId, hauteur: 46),
            ],
          ),
        ),
        cases: [
          for (final (c, mot) in _colonnesNuit)
            Text(
              l.valeurs[c]!,
              semanticsLabel: '$mot : ${l.valeurs[c]}',
              textAlign: TextAlign.center,
              softWrap: false,
              style: (c == tri ? NuitTexte.texte.enDemi : NuitTexte.texte)
                  .copyWith(
                color: l.moi
                    ? NuitCouleurs.sol
                    : c == tri
                        ? Colors.white
                        : _clair,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
    if (l.profileId == null) return ligne;
    return PlayerCardLink(
      playerKey: (profileId: l.profileId, fullName: '', isGoalkeeper: false),
      child: ligne,
    );
  }
}
