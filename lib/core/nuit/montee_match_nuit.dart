part of 'passage_match_nuit.dart';

/// La fiche du dernier match, ouverte depuis sa bulle : toute la page monte de
/// là, sa fenêtre à la place de la bulle. Le score passe de l'une à l'autre ;
/// l'accueil s'efface autour, puis le reste arrive.
class MonteeNuit extends ArriveeNuit {
  MonteeNuit._(super._depart) : super._();

  /// Ce que dit la fenêtre, une fois la bulle recouverte.
  static const _textes = _Moment(.3, .65);

  @override
  Duration get _duree => const Duration(milliseconds: 620);

  @override
  PieceNuit get _bulle => PieceNuit.dernier;

  @override
  String? get _match => _depart.dernierId;

  @override
  bool get _dateVole => false;

  /// De combien la page est encore sous sa place.
  @override
  double get _monte => _chemin * (1 - _Moment.tout.glisse(avance));

  double get _chemin {
    final bulle = _depart.place(_bulle);
    final fenetre = place(PieceNuit.fenetre);
    return bulle == null || fenetre == null ? 0 : bulle.top - fenetre.top;
  }

  /// Les deux bulles montrent le même score.
  bool get _scoreVole =>
      _depart.morceau(PieceNuit.score)?._mot ==
      [
        for (final rang in EnvolNuit._signes)
          morceau(PieceNuit.score, rang)?._mot,
      ].join(' ');

  AspectNuit _surAccueil(PieceNuit piece) {
    AspectNuit efface(_Moment quand) =>
        AspectNuit(opacite: 1 - quand.fondu(avance));
    return switch (piece) {
      PieceNuit.entete => efface(const _Moment(0, .4)),
      PieceNuit.bulle => efface(const _Moment(0, .5)),
      PieceNuit.avis => efface(const _Moment(0, .3)),
      // Elle reste sous la fenêtre, qui la recouvre peu à peu.
      PieceNuit.dernier => AspectNuit(ecart: Offset(0, _monte - _chemin)),
      PieceNuit.score when _scoreVole => AspectNuit.absent,
      _ => AspectNuit.repos,
    };
  }

  AspectNuit _surFiche(RenderMorceauNuit morceau) {
    AspectNuit arrive(_Moment quand) =>
        AspectNuit(opacite: quand.fondu(avance));
    return switch (morceau._piece) {
      PieceNuit.corps => AspectNuit(ecart: Offset(0, _monte)),
      PieceNuit.entete => arrive(const _Moment(.45, .85)),
      PieceNuit.score when _scoreVole => _score(morceau),
      PieceNuit.score ||
      PieceNuit.date ||
      PieceNuit.type ||
      PieceNuit.equipe ||
      PieceNuit.vote ||
      PieceNuit.epingle ||
      PieceNuit.adresse ||
      PieceNuit.fleche =>
        arrive(_textes),
      _ => AspectNuit.repos,
    };
  }

  /// Le score voyage d'un bloc, d'une bulle à l'autre, en grandissant.
  AspectNuit _score(RenderMorceauNuit signe) {
    final depart = _depart.morceau(PieceNuit.score)!;
    final bloc = [
      for (final rang in EnvolNuit._signes) place(PieceNuit.score, rang)!,
    ].reduce((a, b) => a.expandToInclude(b)).center;
    final dela = (depart.place.center - _depart.place(_bulle)!.topLeft) -
        (bloc - place(PieceNuit.fenetre)!.topLeft);
    final reste = 1 - const _Moment(0, .9).glisse(avance);
    final echelle = lerpDouble(
      1,
      depart._taille / morceau(PieceNuit.score)!._taille,
      reste,
    )!;
    return AspectNuit(
      ecart: dela * reste + (signe.place.center - bloc) * (echelle - 1),
      echelle: echelle,
    );
  }

  /// Le fond de la fenêtre. La bulle est dessous : il la recouvre peu à peu,
  /// mais il est déjà plein là où la fenêtre la dépasse.
  @override
  void _papier(Canvas canvas, Rect bulle, Rect fenetre) {
    const rond = Radius.circular(NuitMesures.rayonBulle);
    final monte = Offset(0, _monte);
    final ici = RRect.fromRectAndRadius(fenetre.shift(monte), rond);
    final dessous =
        RRect.fromRectAndRadius(ici.outerRect.topLeft & bulle.size, rond);
    Paint peint(RenderMorceauNuit? morceau, [double opacite = 1]) {
      final couleur = morceau?.couleur ?? NuitCouleurs.sol;
      return Paint()..color = couleur.withValues(alpha: couleur.a * opacite);
    }

    final fond = morceau(PieceNuit.fenetre);
    canvas
      ..clipRRect(ici)
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(ici.outerRect)
          ..addRRect(dessous),
        peint(fond),
      )
      ..drawRRect(
        dessous,
        peint(fond, const _Moment(.05, .4).fondu(avance)),
      );
    for (final piece in const [PieceNuit.bandeau, PieceNuit.pied]) {
      final m = morceau(piece);
      if (m == null) continue;
      canvas.drawRect(m.place.shift(monte), peint(m, _textes.fondu(avance)));
    }
  }
}
