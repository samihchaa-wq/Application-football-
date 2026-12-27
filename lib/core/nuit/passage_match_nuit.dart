import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit_messages.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';

part 'envol_score_nuit.dart';
part 'montee_match_nuit.dart';

/// Le passage de l'accueil à la fiche du match, et retour. La fenêtre du match
/// a la place de la bulle verte : seul le bas de la bulle remonte. La date
/// peinte dans l'herbe monte dans la fenêtre, l'adresse suit le bord, Présent
/// et Absent descendent sous le pouce. Le reste s'efface avant leur passage, ou
/// arrive après.
///
/// La bulle du dernier match, elle, monte tout entière : voir [MonteeNuit].
///
/// La fiche se dessine par-dessus l'accueil, et chaque morceau cherche sa place
/// au moment de se peindre. Au repos, tout ceci ne change rien.
enum PieceNuit {
  // Des repères : on y lit une place, rien n'y bouge.
  bulle,
  corps,
  fenetre,
  bandeau,
  pied,

  // Ce qui s'efface de l'accueil : dans la bulle, sous la bulle.
  reste,
  avis,

  // La bulle du dernier match, qui monte elle aussi devenir une fenêtre.
  dernier,

  // Ce qui voyage de l'un à l'autre.
  epingle,
  adresse,
  date,
  reponse,

  // Ce qui arrive sur la fiche. Le titre est aussi sur l'accueil.
  entete,
  type,
  equipes,
  equipe,
  fleche,
  onglets,
  panneau,
  barre,
  fonduBarre,
  contenuBarre,

  // Le compte rendu validé : ce qui change de place, arrive ou s'en va.
  score,
  vote,
  jeu,
  bloc,
  page,
}

/// Un mot peint dans l'herbe : le milieu de ses capitales, depuis le coin de la
/// bulle, et la taille de ses lettres.
typedef MotPeint = ({String mot, Offset milieu, double taille});

/// Une part du trajet, entre 0, le départ, et 1, l'arrivée. Le retour la rejoue
/// à l'envers, à ses propres heures s'il en a.
class _Moment {
  const _Moment(this.de, this.a, [double? retourDe, double? retourA])
      : retourDe = retourDe ?? 1 - a,
        retourA = retourA ?? 1 - de;

  final double de;
  final double a;
  final double retourDe;
  final double retourA;

  static const tout = _Moment(0, 1);

  double fondu(Animation<double> t) => _vu(t, Curves.linear);
  double glisse(Animation<double> t) => _vu(t, const Cubic(.5, 0, .1, 1));

  double _vu(Animation<double> t, Curve courbe) {
    double part(double v, double x, double y) =>
        courbe.transform(((v - x) / (y - x)).clamp(0, 1));
    return t.status == AnimationStatus.reverse
        ? 1 - part(1 - t.value, retourDe, retourA)
        : part(t.value, de, a);
  }
}

/// Comment se montre un morceau à un instant du trajet.
@immutable
class AspectNuit {
  const AspectNuit({
    this.opacite = 1,
    this.ecart = Offset.zero,
    this.echelle = 1,
    this.coupe = 0,
  });

  static const repos = AspectNuit();
  static const absent = AspectNuit(opacite: 0);

  final double opacite;
  final Offset ecart;

  /// Autour de son milieu.
  final double echelle;

  /// Ce qui manque encore en bas d'une bulle.
  final double coupe;

  Matrix4 autour(Offset milieu) =>
      Matrix4.translationValues(ecart.dx + milieu.dx, ecart.dy + milieu.dy, 0)
        ..scaleByDouble(echelle, echelle, 1, 1)
        ..translateByDouble(-milieu.dx, -milieu.dy, 0, 1);

  @override
  bool operator ==(Object other) =>
      other is AspectNuit &&
      other.opacite == opacite &&
      other.ecart == ecart &&
      other.echelle == echelle &&
      other.coupe == coupe;

  @override
  int get hashCode => Object.hash(opacite, ecart, echelle, coupe);

  @override
  String toString() => 'AspectNuit($opacite, $ecart, ×$echelle, -$coupe)';
}

/// Un des deux écrans du passage, et ses morceaux.
sealed class CoteNuit {
  final _morceaux = <(PieceNuit, int), RenderMorceauNuit>{};

  /// Où en est le trajet. Arrêté : chaque chose est à sa place.
  final avance = ProxyAnimation(kAlwaysDismissedAnimation);

  /// On relève une place : même en route, chaque chose est à la sienne.
  bool _mesure = false;

  RenderMorceauNuit? morceau(PieceNuit piece, [int rang = 0]) {
    final m = _morceaux[(piece, rang)];
    return m != null && m.attached && m.hasSize ? m : null;
  }

  Rect? place(PieceNuit piece, [int rang = 0]) => morceau(piece, rang)?.place;
}

/// L'accueil : il prête sa bulle et sa pelouse à la fiche du match [matchId].
class DepartNuit extends CoteNuit {
  static DepartNuit? de(BuildContext context) =>
      switch (PorteeNuit._cote(context)) {
        final DepartNuit d => d,
        _ => null,
      };

  String? matchId;

  /// Le match de l'autre bulle, le dernier joué.
  String? dernierId;

  /// Les mots de la date, dans l'ordre : le jour, la date, l'heure. Vide si
  /// elle n'est pas peinte dans l'herbe.
  List<MotPeint> Function()? motsPeints;

  /// Arrête la pelouse sur une image, ou la rend au mouvement.
  void Function({required bool oui, required bool sansDate})? fige;

  ArriveeNuit? _arrivee;
}

/// La fiche du match, ouverte depuis l'accueil.
class ArriveeNuit extends CoteNuit {
  ArriveeNuit._(this._depart);

  static ArriveeNuit? de(BuildContext context) =>
      switch (PorteeNuit._cote(context)) {
        final ArriveeNuit a => a,
        _ => null,
      };

  final DepartNuit _depart;
  List<MotPeint> _mots = const [];
  double _defile = 0;

  Duration get _duree => const Duration(milliseconds: 560);

  /// La bulle qui devient sa fenêtre, et le match que montre cette bulle.
  PieceNuit get _bulle => PieceNuit.bulle;
  String? get _match => _depart.matchId;

  /// De combien le bas de la bulle est encore sous celui de la fenêtre.
  double get _monte {
    final bulle = _depart.place(_bulle);
    final fenetre = place(PieceNuit.fenetre);
    if (bulle == null || fenetre == null) return 0;
    return math.max(0, bulle.bottom - fenetre.bottom) *
        (1 - _Moment.tout.glisse(avance));
  }

  /// Le mot peint dans l'herbe, s'il est écrit pareil dans la fenêtre.
  MotPeint? _mot(int rang, String ecrit) =>
      rang < _mots.length && _mots[rang].mot == ecrit ? _mots[rang] : null;

  /// Toute la date écrite est celle de l'herbe : elle voyage en entier.
  bool get _dateVole => [0, 1, 2].every((rang) {
        final m = morceau(PieceNuit.date, rang);
        return m is RenderMotsNuit && _mot(rang, m.mots[rang]!) != null;
      });

  /// L'adresse est coupée au même endroit sur les deux écrans.
  bool get _adresseVole {
    final a = _depart.morceau(PieceNuit.adresse)?._lignes;
    final b = morceau(PieceNuit.adresse)?._lignes;
    return a != null &&
        b != null &&
        a.$1 == b.$1 &&
        a.$2.length == b.$2.length &&
        [
          for (final (i, l) in a.$2.indexed) (l.width - b.$2[i].width).abs(),
        ].every((ecart) => ecart < .5);
  }

  /// Une réponse passe d'un écran à l'autre : la barre du bas l'attend.
  bool get _repond => [0, 1, 2, 3, 4].any(
        (rang) =>
            morceau(PieceNuit.reponse, rang) != null &&
            _depart.morceau(PieceNuit.reponse, rang) != null,
      );

  /// Le papier de la fenêtre, en route. [bulle] et [fenetre] sont au repos, et
  /// [canvas] peint sur tout l'écran.
  void _papier(Canvas canvas, Rect bulle, Rect fenetre) {
    final g = _Moment.tout.glisse(avance);
    // La bulle peut passer sous le titre de l'accueil, si on l'a fait défiler.
    final haut = math.max(
      bulle.top,
      _depart.place(PieceNuit.corps)?.top ?? bulle.top,
    );
    final papier = RRect.fromLTRBR(
      lerpDouble(bulle.left, fenetre.left, g)!,
      lerpDouble(haut, fenetre.top, g)!,
      lerpDouble(bulle.right, fenetre.right, g)!,
      fenetre.bottom + _monte,
      const Radius.circular(NuitMesures.rayonBulle),
    );
    final rideau = Rect.fromLTRB(
      papier.left,
      papier.bottom - NuitMesures.rayonBulle,
      papier.right,
      math.max(bulle.bottom, papier.bottom),
    );
    canvas
      ..save()
      ..clipRect(rideau)
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(rideau.inflate(1))
          ..addRRect(papier),
        Paint()..color = NuitCouleurs.sol,
      )
      ..restore();

    void bande(Rect r, Color? couleur, _Moment m) {
      if (couleur == null) return;
      canvas.drawRect(
        r,
        Paint()..color = couleur.withValues(alpha: couleur.a * m.fondu(avance)),
      );
    }

    const couvre = _Moment(.03, .4);
    final bandeau = place(PieceNuit.bandeau)?.bottom ?? papier.top;
    canvas.clipRRect(papier);
    bande(
      Rect.fromLTRB(papier.left, papier.top, papier.right, bandeau),
      morceau(PieceNuit.bandeau)?.couleur,
      couvre,
    );
    bande(
      Rect.fromLTRB(papier.left, bandeau, papier.right, papier.bottom),
      morceau(PieceNuit.fenetre)?.couleur,
      couvre,
    );
    final pied = place(PieceNuit.pied);
    if (pied != null) {
      bande(
        pied.shift(Offset(0, _monte)),
        morceau(PieceNuit.pied)?.couleur,
        const _Moment(.12, .5),
      );
    }
  }
}

/// Dit aux morceaux de quel écran ils sont.
class PorteeNuit extends InheritedWidget {
  const PorteeNuit({
    required this.cote,
    required super.child,
    this.enRoute = false,
    super.key,
  });

  final CoteNuit cote;
  final bool enRoute;

  static CoteNuit? _cote(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PorteeNuit>()?.cote;

  /// Le trajet se joue : la fiche n'a pas encore de fond, on voit l'accueil.
  static bool enRouteDe(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PorteeNuit>()?.enRoute ??
      false;

  @override
  bool updateShouldNotify(PorteeNuit old) => enRoute != old.enRoute;
}

/// Un morceau d'écran qui voyage, s'efface ou arrive. Hors du passage, il ne
/// fait rien.
class MorceauNuit extends StatelessWidget {
  const MorceauNuit(
    this.piece, {
    required this.child,
    this.rang = 0,
    this.couleur,
    super.key,
  });

  final PieceNuit piece;

  /// Sa place parmi ceux du même nom.
  final int rang;

  /// Sa couleur de fond, pour la peindre à sa place pendant le trajet.
  final Color? couleur;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cote = PorteeNuit._cote(context);
    return cote == null
        ? child
        : _Morceau(cote, piece, rang, couleur, child: child);
  }
}

class _Morceau extends SingleChildRenderObjectWidget {
  const _Morceau(
    this.cote,
    this.piece,
    this.rang,
    this.couleur, {
    required super.child,
  });

  final CoteNuit cote;
  final PieceNuit piece;
  final int rang;
  final Color? couleur;

  @override
  RenderMorceauNuit createRenderObject(BuildContext context) =>
      RenderMorceauNuit(cote, piece, rang)..couleur = couleur;

  @override
  void updateRenderObject(
      BuildContext context, RenderMorceauNuit renderObject) {
    renderObject
      ..range(cote, piece, rang)
      ..couleur = couleur;
  }
}

class RenderMorceauNuit extends RenderProxyBox {
  RenderMorceauNuit(this._cote, this._piece, this._rang);

  CoteNuit _cote;
  PieceNuit _piece;
  int _rang;
  Color? couleur;

  void range(CoteNuit cote, PieceNuit piece, int rang) {
    if (cote == _cote && piece == _piece && rang == _rang) return;
    if (attached) _part();
    _cote = cote;
    _piece = piece;
    _rang = rang;
    if (attached) _arrive();
    markNeedsPaint();
  }

  Iterable<int> get _rangs => [_rang];

  void _arrive() {
    for (final rang in _rangs) {
      _cote._morceaux[(_piece, rang)] = this;
    }
    _cote.avance
      ..addListener(markNeedsPaint)
      ..addStatusListener(_change);
  }

  void _part() {
    // Un autre a pu prendre sa place entre-temps.
    _cote._morceaux.removeWhere((_, m) => identical(m, this));
    _cote.avance
      ..removeListener(markNeedsPaint)
      ..removeStatusListener(_change);
  }

  void _change(AnimationStatus _) {
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _arrive();
  }

  @override
  void detach() {
    _part();
    super.detach();
  }

  @override
  void dispose() {
    _glisse.layer = null;
    super.dispose();
  }

  /// Où il est au repos, sur l'écran, même pris dans un morceau qui voyage.
  Rect get place {
    _cote._mesure = true;
    try {
      return localToGlobal(Offset.zero) & size;
    } finally {
      _cote._mesure = false;
    }
  }

  String? get _mot => _paragraphe?.text.toPlainText();

  /// La taille de ses lettres.
  double get _taille {
    final p = _paragraphe!;
    return p.textScaler.scale(p.text.style!.fontSize!);
  }

  /// Ce qu'il écrit, et la place de chaque ligne.
  (String, List<Rect>)? get _lignes {
    final p = _paragraphe;
    if (p == null) return null;
    final texte = p.text.toPlainText();
    return (
      texte,
      [
        for (final b in p.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: texte.length),
        ))
          b.toRect(),
      ],
    );
  }

  RenderParagraph? get _paragraphe {
    RenderObject? r = child;
    while (r != null && r is! RenderParagraph) {
      r = r is RenderObjectWithChildMixin ? r.child : null;
    }
    return r as RenderParagraph?;
  }

  AspectNuit get aspect {
    if (_cote._mesure || !_cote.avance.isAnimating) return AspectNuit.repos;
    return switch (_cote) {
      DepartNuit(_arrivee: final MonteeNuit m) => m._surAccueil(_piece),
      DepartNuit(:final _arrivee?) => _surAccueil(_arrivee),
      final MonteeNuit m => m._surFiche(this),
      final ArriveeNuit a => _surFiche(a),
      final EnvolNuit e => e._aspect(_piece),
      _ => AspectNuit.repos,
    };
  }

  AspectNuit _surAccueil(ArriveeNuit a) => switch (_piece) {
        PieceNuit.entete ||
        PieceNuit.reste ||
        PieceNuit.avis ||
        PieceNuit.dernier =>
          AspectNuit(
            opacite: 1 - const _Moment(0, .27, .66, 1).fondu(a.avance),
          ),
        // C'est celui de la fiche qui voyage.
        PieceNuit.epingle ||
        PieceNuit.adresse when a._adresseVole =>
          AspectNuit.absent,
        PieceNuit.reponse when a.morceau(_piece, _rang) != null =>
          AspectNuit.absent,
        _ => AspectNuit.repos,
      };

  AspectNuit _surFiche(ArriveeNuit a) {
    final t = a.avance;
    AspectNuit arrive(_Moment m, [double bas = 0]) =>
        AspectNuit(opacite: m.fondu(t), ecart: Offset(0, bas));
    // Sans la date à laisser passer, la fenêtre se remplit plus tôt.
    final tot = a._dateVole ? 0 : .18;
    const barre = _Moment(.4, .8, 0, .3);
    switch (_piece) {
      case PieceNuit.entete:
        return arrive(const _Moment(.4, .8, 0, .36));
      case PieceNuit.type || PieceNuit.date:
        return arrive(_Moment(.62 - tot, .94 - tot, 0, .15));
      case PieceNuit.equipes:
        return arrive(_Moment(.56 - tot, .92 - tot, 0, .17));
      case PieceNuit.epingle || PieceNuit.adresse:
        if (!a._adresseVole) {
          return arrive(const _Moment(.45, .8, 0, .2), a._monte);
        }
        return _vole(a._depart.place(_piece)!, _Moment.tout);
      case PieceNuit.fleche:
        return arrive(const _Moment(.5, .85, 0, .2), a._monte);
      case PieceNuit.onglets:
        return arrive(const _Moment(.28, .55, .08, .36), a._monte);
      case PieceNuit.panneau:
        final i = math.min(_rang, 4);
        return arrive(
          _Moment(.4 + .04 * i, .72 + .05 * i, 0, .26),
          a._monte + 12 * (i + 1) * (1 - _Moment.tout.glisse(t)),
        );
      case PieceNuit.reponse:
        final accueil = a._depart.place(_piece, _rang);
        return accueil == null
            ? arrive(barre)
            : _vole(accueil, const _Moment(0, .9));
      case PieceNuit.barre:
        return arrive(a._repond ? const _Moment(.3, .7, 0, .4) : barre);
      case PieceNuit.fonduBarre:
        return arrive(a._repond ? const _Moment(.7, 1, 0, .1) : barre);
      case PieceNuit.contenuBarre:
        return arrive(barre);
      default:
        return AspectNuit.repos;
    }
  }

  /// De sa place sur l'accueil à la sienne.
  AspectNuit _vole(Rect accueil, _Moment m) {
    final ici = place;
    final reste = 1 - m.glisse(_cote.avance);
    return AspectNuit(
      // Un texte part de son début : sa boîte n'a pas la même largeur.
      ecart: (_piece == PieceNuit.adresse
              ? accueil.topLeft - ici.topLeft
              : accueil.center - ici.center) *
          reste,
      echelle: _piece == PieceNuit.epingle
          ? 1 + (accueil.width / ici.width - 1) * reste
          : 1,
    );
  }

  final _glisse = LayerHandle<TransformLayer>();

  @override
  bool get alwaysNeedsCompositing => _cote.avance.isAnimating;

  @override
  void paint(PaintingContext context, Offset offset) {
    final a = aspect;
    if (a.opacite <= 0 || a == AspectNuit.repos) {
      layer = null;
      _glisse.layer = null;
      if (a.opacite > 0) super.paint(context, offset);
      return;
    }
    void coupe(PaintingContext context, Offset offset) => context.pushClipRRect(
          true,
          offset,
          Offset.zero & size,
          RRect.fromLTRBR(
            0,
            0,
            size.width,
            size.height - a.coupe,
            const Radius.circular(NuitMesures.rayonBulle),
          ),
          _peint,
        );

    void glisse(PaintingContext context, Offset offset) {
      _glisse.layer = context.pushTransform(
        true,
        offset,
        a.autour(size.center(Offset.zero)),
        a.coupe > 0 ? coupe : _peint,
        oldLayer: _glisse.layer,
      );
    }

    if (a.opacite == 1) {
      layer = null;
      glisse(context, offset);
    } else {
      layer = context.pushOpacity(
        offset,
        (a.opacite * 255).round(),
        glisse,
        oldLayer: layer as OpacityLayer?,
      );
    }
  }

  void _peint(PaintingContext context, Offset offset) {
    // Le message de l'accueil est dans un creux, celui de la fiche non.
    final creux = switch (_cote) {
      final ArriveeNuit a when _piece == PieceNuit.reponse =>
        a._depart.morceau(_piece, _rang)?.couleur,
      _ => null,
    };
    if (creux != null) {
      context.canvas.drawRRect(
        RRect.fromRectAndRadius(
          offset & size,
          const Radius.circular(NuitMesures.rayonBouton),
        ),
        Paint()
          ..color = creux.withValues(
            alpha: creux.a * (1 - const _Moment(0, .4).fondu(_cote.avance)),
          ),
      );
    }
    super.paint(context, offset);
  }

  @override
  bool paintsChild(RenderBox child) => aspect.opacite > 0;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(aspect.autour(size.center(Offset.zero)));
  }
}

/// La date et l'heure de la fenêtre. Chaque mot de [mots] part du même mot
/// peint dans l'herbe : 0 le jour, 1 la date, 2 l'heure. Ce qui suit, l'année,
/// arrive après.
class MotsNuit extends StatelessWidget {
  const MotsNuit(this.mots, {required this.child, super.key});

  final Map<int, String> mots;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cote = PorteeNuit._cote(context);
    return cote == null ? child : _Mots(cote, mots, child: child);
  }
}

class _Mots extends SingleChildRenderObjectWidget {
  const _Mots(this.cote, this.mots, {required super.child});

  final CoteNuit cote;
  final Map<int, String> mots;

  @override
  RenderMotsNuit createRenderObject(BuildContext context) =>
      RenderMotsNuit(cote, mots);

  @override
  void updateRenderObject(BuildContext context, RenderMotsNuit renderObject) {
    renderObject
      ..mots = mots
      ..range(cote, PieceNuit.date, 0);
  }
}

class RenderMotsNuit extends RenderMorceauNuit {
  RenderMotsNuit(CoteNuit cote, this.mots) : super(cote, PieceNuit.date, 0);

  Map<int, String> mots;

  @override
  Iterable<int> get _rangs => mots.keys;

  // Un texte se peint sans rien d'autre.
  @override
  bool get alwaysNeedsCompositing => false;

  /// La place de chaque mot, et de ce qui suit.
  List<(int?, Rect)> get _mots {
    final p = _paragraphe!;
    final texte = p.text.toPlainText();
    Rect boite(int de, int a) => p
        .getBoxesForSelection(TextSelection(baseOffset: de, extentOffset: a))
        .map((b) => b.toRect())
        .reduce((a, b) => a.expandToInclude(b));
    final places = <(int?, Rect)>[];
    var fin = 0;
    for (final MapEntry(key: rang, value: mot) in mots.entries) {
      final de = texte.indexOf(mot, fin);
      fin = de + mot.length;
      places.add((rang, boite(de, fin)));
    }
    if (fin < texte.length) places.add((null, boite(fin, texte.length)));
    return places;
  }

  AspectNuit aspectDe(int rang) =>
      _aspect(rang, _mots.firstWhere((m) => m.$1 == rang).$2);

  AspectNuit _aspect(int? rang, Rect boite) {
    final a = _cote;
    if (a is! ArriveeNuit || !a.avance.isAnimating) return AspectNuit.repos;
    if (a is MonteeNuit) return a._surFiche(this);
    if (rang == null) return _surFiche(a);
    final t = a.avance;
    final bulle = a._depart.place(PieceNuit.bulle);
    final peint = a._mot(rang, mots[rang]!);
    if (peint == null || bulle == null) {
      return AspectNuit(opacite: const _Moment(.36, .7, 0, .2).fondu(t));
    }
    // Le milieu d'une ligne est un peu sous celui des capitales.
    final dela = bulle.topLeft +
        peint.milieu +
        Offset(0, .036 * peint.taille) -
        (place.topLeft + boite.center);
    // De côté d'abord, puis elle monte, chaque mot un peu après le précédent :
    // ils ne se croisent jamais.
    final cote = const _Moment(0, .62, .2, 1).glisse(t);
    final haut = _Moment(.03 + .055 * rang, .86 + .055 * rang).glisse(t);
    return AspectNuit(
      ecart: Offset(dela.dx * (1 - cote), dela.dy * (1 - haut)),
      echelle: lerpDouble(peint.taille / _taille, 1, haut)!,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_cote is! ArriveeNuit || !_cote.avance.isAnimating) {
      return super.paint(context, offset);
    }
    for (final (rang, boite) in _mots) {
      final a = _aspect(rang, boite);
      if (a.opacite <= 0) continue;
      final ici = boite.shift(offset).inflate(2);
      final canvas = context.canvas
        ..save()
        ..transform(a.autour(ici.center).storage)
        ..clipRect(ici);
      if (a.opacite < 1) {
        canvas.saveLayer(
          ici,
          Paint()..color = Color.fromRGBO(0, 0, 0, a.opacite),
        );
      }
      context.paintChild(child!, offset);
      if (a.opacite < 1) canvas.restore();
      canvas.restore();
    }
  }

  @override
  bool paintsChild(RenderBox child) => true;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {}
}

/// Le papier de la couleur du match, qui recouvre l'herbe et remonte avec le
/// bord. Dessous, un rideau de la couleur du fond.
class PapierNuit extends SingleChildRenderObjectWidget {
  const PapierNuit._(this._route, {required super.child});

  final _RouteFiche _route;

  @override
  RenderPapierNuit createRenderObject(BuildContext context) =>
      RenderPapierNuit._(_route);
}

class RenderPapierNuit extends RenderProxyBox {
  RenderPapierNuit._(this._route);

  final _RouteFiche _route;
  Animation<double> get _temps => _route.animation!;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _temps
      ..addListener(markNeedsPaint)
      ..addStatusListener(_change);
  }

  @override
  void detach() {
    _temps
      ..removeListener(markNeedsPaint)
      ..removeStatusListener(_change);
    super.detach();
  }

  void _change(AnimationStatus _) {
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  void dispose() {
    _glisse.layer = null;
    super.dispose();
  }

  /// La page entière, quand elle s'en va sans se replier.
  AspectNuit get efface {
    if (_route._retour != _Retour.fondu) return AspectNuit.repos;
    final v = Curves.easeIn.transform(1 - _temps.value);
    return AspectNuit(opacite: 1 - v, ecart: Offset(0, 26 * v));
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!_temps.isAnimating) return super.hitTest(result, position: position);
    // Rien ne se touche pendant le trajet, l'accueil non plus.
    if (!size.contains(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  final _glisse = LayerHandle<TransformLayer>();

  @override
  bool get alwaysNeedsCompositing => _temps.isAnimating;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_route._arrivee!.avance.isAnimating) {
      _papier(context.canvas, offset);
    } else if (_route._retour == _Retour.fondu) {
      final a = efface;
      layer = context.pushOpacity(
        offset,
        (a.opacite * 255).round(),
        (context, offset) => _glisse.layer = context.pushTransform(
          true,
          offset,
          a.autour(Offset.zero),
          super.paint,
          oldLayer: _glisse.layer,
        ),
        oldLayer: layer as OpacityLayer?,
      );
      return;
    }
    layer = null;
    super.paint(context, offset);
  }

  void _papier(Canvas canvas, Offset offset) {
    final a = _route._arrivee!;
    final bulle = a._depart.place(a._bulle);
    final fenetre = a.place(PieceNuit.fenetre);
    if (bulle == null || fenetre == null) {
      canvas.drawRect(offset & size, Paint()..color = NuitCouleurs.sol);
      return;
    }
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..transform((Matrix4.inverted(getTransformTo(null))).storage);
    a._papier(canvas, bulle, fenetre);
    canvas.restore();
  }
}

/// La page de la fiche du match [matchId] : avec le passage si l'accueil l'a
/// ouverte ([GoRouterState.extra] est son [DepartNuit]), d'un coup si le score
/// d'un compte rendu y vole ([envolDe]), sinon la page ordinaire. [retourNet] :
/// le navigateur a déjà montré la page d'avant, rien ne se rejoue. [net] : sans
/// passage, elle s'ouvre et se ferme sans aucun mouvement.
Page<void> pageFicheMatch(
  GoRouterState state, {
  required String matchId,
  required Widget child,
  bool Function()? retourNet,
  bool net = false,
}) =>
    _PageFiche(
      key: state.pageKey,
      name: state.name ?? state.path,
      arguments: <String, String>{
        ...state.pathParameters,
        ...state.uri.queryParameters,
      },
      restorationId: state.pageKey.value,
      depart: switch (state.extra) { final DepartNuit d => d, _ => null },
      envole: envolDe(state) != null,
      matchId: matchId,
      retourNet: retourNet,
      net: net,
      child: child,
    );

class _PageFiche extends MaterialPage<void> {
  const _PageFiche({
    required this.depart,
    required this.envole,
    required this.matchId,
    required this.retourNet,
    required this.net,
    required super.child,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
  });

  final DepartNuit? depart;
  final bool envole;
  final String matchId;
  final bool Function()? retourNet;
  final bool net;

  @override
  Route<void> createRoute(BuildContext context) => _RouteFiche(this);
}

enum _Retour { passage, fondu, net }

class _RouteFiche extends PageRoute<void>
    with MaterialRouteTransitionMixin<void> {
  // Gardé tel quel : en revenant d'une page plus loin, le navigateur ne le
  // rend pas.
  _RouteFiche(_PageFiche page)
      : _arrivee = switch (page.depart) {
          final d? when d.dernierId == page.matchId => MonteeNuit._(d),
          final d? => ArriveeNuit._(d),
          _ => null,
        },
        _envole = page.envole,
        super(settings: page);

  final ArriveeNuit? _arrivee;

  /// Elle montre d'abord l'image de la page qu'elle remplace.
  final bool _envole;
  _Retour? _retour;

  /// Derrière un autre onglet : la refermer ne se voit pas.
  bool _cachee = false;

  _PageFiche get _page => settings as _PageFiche;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => _envole
      ? Duration.zero
      : _arrivee?._duree ??
          (_page.net ? Duration.zero : super.transitionDuration);

  @override
  Duration get reverseTransitionDuration => switch (_retour) {
        null => _page.net ? Duration.zero : super.reverseTransitionDuration,
        _Retour.passage => _arrivee!._duree,
        _Retour.fondu => const Duration(milliseconds: 240),
        _Retour.net => Duration.zero,
      };

  @override
  void install() {
    super.install();
    final a = _arrivee;
    if (a == null) return;
    a.avance.parent = animation;
    a._depart
      .._arrivee = a
      ..avance.parent = animation;
  }

  @override
  TickerFuture didPush() {
    final jeu = super.didPush();
    if (_arrivee != null) _joue();
    return jeu;
  }

  @override
  bool didPop(void result) {
    final a = _arrivee;
    if (a != null) {
      final d = a._depart;
      _retour = _cachee || (_page.retourNet?.call() ?? false)
          ? _Retour.net
          : a._defile > 24 ||
                  a._match != _page.matchId ||
                  d.morceau(a._bulle) == null ||
                  a.morceau(PieceNuit.fenetre) == null
              ? _Retour.fondu
              : _Retour.passage;
      if (_retour != _Retour.passage) {
        a.avance.parent = kAlwaysCompleteAnimation;
        d.avance.parent = kAlwaysDismissedAnimation;
      }
    }
    final fait = super.didPop(result);
    if (a != null && _retour != _Retour.net) _joue();
    return fait;
  }

  /// La pelouse ne calcule plus rien pendant le trajet. Sa date reste peinte
  /// jusqu'à ce que les mots écrits soient par-dessus.
  void _joue() {
    final a = _arrivee!;
    final d = a._depart;
    void fige() {
      final vole = a.avance.isAnimating && a._dateVole;
      d.fige?.call(oui: true, sansDate: vole);
    }

    d.fige?.call(oui: true, sansDate: false);
    a._mots = d.motsPeints?.call() ?? const [];
    // Une image pour poser la fiche, une pour la montrer.
    final images = SchedulerBinding.instance;
    images.addPostFrameCallback((_) {
      images
        ..addPostFrameCallback((_) {
          if (isInstalled) fige();
        })
        ..scheduleFrame();
    });
  }

  bool get isInstalled => navigator != null;

  @override
  void dispose() {
    final a = _arrivee;
    if (a != null && identical(a._depart._arrivee, a)) {
      a._depart
        .._arrivee = null
        ..avance.parent = kAlwaysDismissedAnimation
        ..fige?.call(oui: false, sansDate: false);
    }
    super.dispose();
  }

  @override
  Widget buildContent(BuildContext context) {
    final a = _arrivee;
    if (a == null) return _page.child;
    return PapierNuit._(
      this,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
            a._defile = n.metrics.pixels;
          }
          return false;
        },
        child: _page.child,
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final a = _arrivee;
    _cachee = !TickerMode.valuesOf(context).enabled;
    final page = a == null
        ? child
        : PorteeNuit(cote: a, enRoute: a.avance.isAnimating, child: child);
    return _page.net
        ? page
        : super.buildTransitions(
            context,
            a == null ? animation : kAlwaysCompleteAnimation,
            secondaryAnimation,
            page,
          );
  }
}
