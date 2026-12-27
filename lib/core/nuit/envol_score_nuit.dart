part of 'passage_match_nuit.dart';

/// Le compte rendu validé : le score s'envole de la question jusqu'à la fenêtre
/// du match terminé. La fenêtre, le banc et le terrain partent d'où ils étaient,
/// ce qui n'a plus lieu d'être s'efface sur place, le reste arrive.
///
/// La page du match terminé remplace la saisie tout de suite, mais garde son
/// image devant elle, sous la question, tant que ses données ne sont pas là.

/// La question « Valider ? » : elle prête la place de son score.
class QuestionNuit extends CoteNuit {
  /// Referme la question.
  VoidCallback? ferme;

  void _seFerme() {
    final f = ferme;
    ferme = null;
    f?.call();
  }
}

/// Une partie de la page qui s'en va : son image, ou seulement sa place si la
/// page suivante la montre encore.
class TraceNuit extends SingleChildRenderObjectWidget {
  const TraceNuit(
    this.piece, {
    required super.child,
    super.key,
  });

  final PieceNuit piece;

  @override
  RenderTraceNuit createRenderObject(BuildContext context) =>
      RenderTraceNuit(piece);

  @override
  void updateRenderObject(BuildContext context, RenderTraceNuit renderObject) {
    assert(renderObject.piece == piece, 'Une trace ne change pas de morceau.');
  }
}

class RenderTraceNuit extends RenderProxyBox {
  RenderTraceNuit(this.piece);

  final PieceNuit piece;

  @override
  bool get isRepaintBoundary =>
      piece != PieceNuit.fenetre && piece != PieceNuit.jeu;

  Rect get place => localToGlobal(Offset.zero) & size;

  /// Son image, si elle est à l'écran.
  _Image? get _image => switch (layer) {
        final OffsetLayer l when l.attached => _Image(piece, place, l),
        _ => null,
      };
}

/// L'image d'un morceau, gardée après lui.
class _Image {
  _Image(this.piece, this.place, OffsetLayer calque) {
    _calque.layer = calque;
  }

  final PieceNuit piece;
  final Rect place;
  final _calque = LayerHandle<OffsetLayer>();

  void peint(PaintingContext context, Offset offset) =>
      context.addLayer(_calque.layer!..offset = offset);

  void lache() => _calque.layer = null;
}

/// Un signe du score en vol.
typedef SigneNuit = ({
  Offset milieu,
  double echelle,
  Color couleur,
  RenderParagraph texte,
});

/// Le vol que la saisie a confié à la page qu'elle ouvre.
EnvolNuit? envolDe(GoRouterState state) =>
    switch (state.extra) { final EnvolNuit e => e, _ => null };

/// La page du match terminé, et ce qu'elle a gardé de la saisie.
class EnvolNuit extends CoteNuit {
  EnvolNuit._(this._question, this._page, this._restes, this._fenetre,
      this._jeu, this._defile);

  /// Garde l'image de la page où est [context]. Rien si elle n'est pas à
  /// l'écran.
  static EnvolNuit? depuis(BuildContext context, QuestionNuit question) {
    RenderObject? r = context.findRenderObject();
    while (r != null && !(r is RenderTraceNuit && r.piece == PieceNuit.page)) {
      r = r.parent;
    }
    final page = (r as RenderTraceNuit?)?._image;
    if (page == null) return null;
    final traces = <RenderTraceNuit>[];
    void visite(RenderObject o) {
      if (o is RenderTraceNuit && o.hasSize) traces.add(o);
      o.visitChildren(visite);
    }

    r!.visitChildren(visite);
    Rect? place(PieceNuit piece) =>
        traces.where((t) => t.piece == piece).firstOrNull?.place;
    return EnvolNuit._(
      question,
      page,
      [
        for (final t in traces)
          if (t._image case final i? when t.isRepaintBoundary) i,
      ],
      place(PieceNuit.fenetre),
      place(PieceNuit.jeu),
      Scrollable.maybeOf(context)?.position.pixels ?? 0,
    );
  }

  static EnvolNuit? de(BuildContext context) =>
      switch (PorteeNuit._cote(context)) {
        final EnvolNuit e => e,
        _ => null,
      };

  final QuestionNuit _question;
  final _Image _page;

  /// Ce qui s'efface à son ancienne place.
  final List<_Image> _restes;
  final Rect? _fenetre;
  final Rect? _jeu;

  /// La hauteur de sa barre du bas.
  double? get _barre => _restes
      .where((r) => r.piece == PieceNuit.barre)
      .firstOrNull
      ?.place
      .height;

  /// De combien la saisie avait défilé.
  final double _defile;

  /// Une page l'a déjà joué : il ne se rejoue pas.
  bool _pris = false;

  static const _duree = 1050;
  static const _vol = 760;
  static const _course = Cubic(.45, .05, .15, 1);
  static const _signes = [0, 1, 2];

  /// Où en est ce qui commence à [debut] et finit à [fin], en millisecondes.
  double _part(int fin, [int debut = 0]) {
    if (avance.isCompleted) return 1;
    final v = (avance.value * _duree - debut) / (fin - debut);
    return v > 1 - 1e-6 ? 1 : math.max(0, v);
  }

  /// Le score est posé.
  bool get _pose => _part(_vol) == 1;

  double get _reste => 1 - _course.transform(_part(_vol));

  bool _mesure = false;

  /// Sa place quand tout sera arrivé.
  Rect? auRepos(PieceNuit piece, [int rang = 0]) {
    _mesure = true;
    try {
      return place(piece, rang);
    } finally {
      _mesure = false;
    }
  }

  AspectNuit _aspect(PieceNuit piece) {
    if (_mesure) return AspectNuit.repos;
    final fenetre = auRepos(PieceNuit.fenetre);
    // Trop haut dans la page pour avoir encore une place : elle a défilé.
    final avant = _fenetre ?? fenetre?.translate(0, -_defile);
    final plus = fenetre == null || avant == null
        ? 0.0
        : math.max(0.0, fenetre.height - avant.height) * _reste;
    AspectNuit arrive() {
      final v = NuitMouvement.doux.transform(_part(420));
      return AspectNuit(opacite: v, ecart: Offset(0, -14 * (1 - v)));
    }

    switch (piece) {
      case PieceNuit.score:
        return _pose ? AspectNuit.repos : AspectNuit.absent;
      case PieceNuit.fenetre when avant != null:
        return AspectNuit(
          ecart: Offset(0, (avant.top - fenetre!.top) * _reste),
          coupe: plus,
        );
      case PieceNuit.pied:
        return AspectNuit(ecart: Offset(0, -plus));
      case PieceNuit.vote:
        final v = const Cubic(.2, .7, .2, 1).transform(_part(_duree, 651));
        return AspectNuit(opacite: v, echelle: .94 + .06 * v);
      case PieceNuit.jeu:
        final ici = auRepos(PieceNuit.jeu);
        return _jeu == null || ici == null
            ? arrive()
            : AspectNuit(ecart: Offset(0, (_jeu.top - ici.top) * _reste));
      case PieceNuit.bloc:
        return arrive();
      default:
        return AspectNuit.repos;
    }
  }

  /// Ce qui reste de la saisie s'efface.
  AspectNuit _efface(_Image reste) => switch (reste.piece) {
        PieceNuit.barre => AspectNuit(
            ecart: Offset(
              0,
              reste.place.height * Curves.easeIn.transform(_part(170)),
            ),
            opacite: _part(170) < 1 ? 1 : 0,
          ),
        PieceNuit.onglets => AspectNuit(
            opacite: 1 - NuitMouvement.doux.transform(_part(220)),
          ),
        _ => AspectNuit(
            opacite: 1 - Curves.easeIn.transform(_part(260)),
            echelle: 1 - .04 * Curves.easeIn.transform(_part(260)),
          ),
      };

  /// D'où partent les signes du score, avec la taille de leurs lettres. La
  /// question n'est plus là pendant le vol.
  List<(Offset, double)>? _departs;

  static double _taille(RenderParagraph p) =>
      p.textScaler.scale(p.text.style!.fontSize!);

  /// La question et la fenêtre montrent le même score : il peut voler.
  bool _vise() {
    final departs = <(Offset, double)>[];
    for (final rang in _signes) {
      final a = _question.morceau(PieceNuit.score, rang);
      final b = morceau(PieceNuit.score, rang);
      final de = a?._paragraphe;
      final vers = b?._paragraphe;
      if (de == null ||
          vers == null ||
          de.text.toPlainText() != vers.text.toPlainText()) {
        return false;
      }
      departs.add((a!.place.center, _taille(de)));
    }
    _departs = departs;
    return true;
  }

  /// Le score en vol, dans l'ordre. Vide une fois posé.
  List<SigneNuit> get _enVol {
    final departs = _departs;
    if (departs == null || _pose) return const [];
    final reste = _reste;
    final signes = <SigneNuit>[];
    for (final (rang, (depart, taille)) in departs.indexed) {
      final texte = morceau(PieceNuit.score, rang)?._paragraphe;
      final vers = auRepos(PieceNuit.score, rang);
      if (texte == null || vers == null) return const [];
      signes.add((
        milieu: Offset.lerp(vers.center, depart, reste)!,
        echelle: lerpDouble(1, taille / _taille(texte), reste)!,
        couleur: Color.lerp(
          NuitCouleurs.encre,
          texte.text.style!.color,
          ((.4 - reste) / .4).clamp(0, 1),
        )!,
        texte: texte,
      ));
    }
    return signes;
  }

  void _lache() {
    _page.lache();
    for (final r in _restes) {
      r.lache();
    }
  }
}

/// Peint ce qui reste de la saisie : dessous, ce qui s'efface ; dessus, la barre
/// du bas, qui descend. Rien hors du vol.
class RestesNuit extends StatelessWidget {
  const RestesNuit({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => switch (EnvolNuit.de(context)) {
        final envol? => _Restes(envol, child: child),
        _ => child,
      };
}

class _Restes extends SingleChildRenderObjectWidget {
  const _Restes(this.envol, {required super.child});

  final EnvolNuit envol;

  @override
  _RenderRestes createRenderObject(BuildContext context) =>
      _RenderRestes(envol);
}

/// Se redessine à chaque pas du vol.
mixin _AuVol on RenderBox {
  EnvolNuit get _envol;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _envol.avance
      ..addListener(markNeedsPaint)
      ..addStatusListener(_change);
  }

  @override
  void detach() {
    _envol.avance
      ..removeListener(markNeedsPaint)
      ..removeStatusListener(_change);
    super.detach();
  }

  void _change(AnimationStatus _) {
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }
}

class _RenderRestes extends RenderProxyBox with _AuVol {
  _RenderRestes(this._envol);

  @override
  final EnvolNuit _envol;

  @override
  bool get alwaysNeedsCompositing => _envol.avance.isAnimating;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_envol.avance.isAnimating) return super.paint(context, offset);
    final ici = localToGlobal(Offset.zero);
    void restes(PaintingContext context, Offset offset, {required bool barre}) {
      for (final r in _envol._restes) {
        final a = _envol._efface(r);
        if ((r.piece == PieceNuit.barre) != barre || a.opacite <= 0) continue;
        final place = r.place.translate(-ici.dx, -ici.dy);
        context.pushOpacity(
          offset,
          (a.opacite * 255).round(),
          (context, offset) => context.pushTransform(
            true,
            offset,
            a.autour(place.center),
            (context, offset) => r.peint(context, offset + place.topLeft),
          ),
        );
      }
    }

    context.pushClipRect(true, offset, Offset.zero & size, (context, offset) {
      restes(context, offset, barre: false);
      super.paint(context, offset);
      restes(context, offset, barre: true);
    });
  }
}

/// Le score en vol, par-dessus tout l'écran.
class SignesNuit extends LeafRenderObjectWidget {
  const SignesNuit._(this.envol);

  final EnvolNuit envol;

  @override
  RenderSignesNuit createRenderObject(BuildContext context) =>
      RenderSignesNuit._(envol);
}

class RenderSignesNuit extends RenderBox with _AuVol {
  RenderSignesNuit._(this._envol);

  @override
  final EnvolNuit _envol;

  List<SigneNuit> get signes => _envol._enVol;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final dela = offset - localToGlobal(Offset.zero);
    for (final s in signes) {
      final texte = TextPainter(
        text: TextSpan(
          text: s.texte.text.toPlainText(),
          style: s.texte.text.style!.copyWith(color: s.couleur),
        ),
        textDirection: s.texte.textDirection,
        textScaler: s.texte.textScaler,
      )..layout();
      final milieu = s.milieu + dela;
      context.canvas
        ..save()
        ..translate(milieu.dx, milieu.dy)
        ..scale(s.echelle);
      texte.paint(context.canvas, -texte.size.center(Offset.zero));
      context.canvas.restore();
      texte.dispose();
    }
  }
}

/// La page du match terminé. Avec un [envol], elle montre d'abord l'image de la
/// saisie, jusqu'à ce que ses propres données soient là : [pret].
class SceneEnvol extends StatefulWidget {
  const SceneEnvol({
    required this.envol,
    required this.pret,
    required this.child,
    super.key,
  });

  final EnvolNuit? envol;
  final bool pret;
  final Widget child;

  @override
  State<SceneEnvol> createState() => _SceneEnvolState();
}

class _SceneEnvolState extends State<SceneEnvol>
    with SingleTickerProviderStateMixin {
  /// Gardé jusqu'au bout, même si l'adresse de la page l'a oublié.
  EnvolNuit? _envol;
  AnimationController? _vol;
  OverlayEntry? _signes;
  Timer? _attente;
  bool _fige = true;

  @override
  void initState() {
    super.initState();
    final e = widget.envol;
    if (e == null || e._pris) return;
    _envol = e.._pris = true;
    _vol = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: EnvolNuit._duree),
    )..addStatusListener((s) {
        if (s.isCompleted) _range();
      });
    e.avance.parent = _vol;
    // Une donnée tarde : on part sans elle.
    _attente = Timer(const Duration(milliseconds: 2500), _part);
    if (widget.pret) _apresImage();
  }

  @override
  void didUpdateWidget(SceneEnvol old) {
    super.didUpdateWidget(old);
    if (widget.pret && !old.pret && _fige && _envol != null) _apresImage();
  }

  /// Chaque morceau a d'abord besoin de sa place.
  void _apresImage() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _signes == null && _fige) _part();
      });

  void _part() {
    final e = _envol!;
    _attente?.cancel();
    if (!e._vise()) {
      // Rien vers quoi voler : la page, simplement.
      e._question._seFerme();
      e.avance.parent = kAlwaysCompleteAnimation;
      setState(() => _fige = false);
      _range();
      return;
    }
    Overlay.of(context, rootOverlay: true).insert(
      _signes = OverlayEntry(builder: (_) => SignesNuit._(e)),
    );
    e._question._seFerme();
    _attente = Timer(const Duration(milliseconds: 120), () {
      setState(() => _fige = false);
      _vol!.forward();
    });
  }

  void _range() {
    _signes
      ?..remove()
      ..dispose();
    _signes = null;
    _envol?._lache();
  }

  @override
  void dispose() {
    final e = _envol;
    if (e != null) {
      _attente?.cancel();
      _range();
      // Repartie avant la fin : la question ne reste pas toute seule.
      WidgetsBinding.instance
          .addPostFrameCallback((_) => e._question._seFerme());
      e.avance.parent = kAlwaysCompleteAnimation;
      _vol!.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = _envol;
    return e == null
        ? widget.child
        : PorteeNuit(
            cote: e,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                _Scene(e, fige: _fige, child: widget.child),
                // On voit encore la barre de la saisie : le petit message se
                // pose au-dessus d'elle.
                if (e._barre case final barre? when _fige)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: barre,
                    child: const SousLeMot(ecart: 10, child: SizedBox.expand()),
                  ),
              ],
            ),
          );
  }
}

class _Scene extends SingleChildRenderObjectWidget {
  const _Scene(this.envol, {required this.fige, required super.child});

  final EnvolNuit envol;
  final bool fige;

  @override
  _RenderScene createRenderObject(BuildContext context) =>
      _RenderScene(envol, fige: fige);

  @override
  void updateRenderObject(BuildContext context, _RenderScene renderObject) =>
      renderObject.fige = fige;
}

class _RenderScene extends RenderProxyBox {
  _RenderScene(this._envol, {required bool fige}) : _fige = fige;

  final EnvolNuit _envol;

  /// L'image de la saisie est encore devant.
  bool _fige;
  set fige(bool v) {
    if (v == _fige) return;
    _fige = v;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _fige;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_fige) return super.paint(context, offset);
    final page = _envol._page;
    page.peint(
      context,
      offset + page.place.topLeft - localToGlobal(Offset.zero),
    );
  }

  @override
  bool paintsChild(RenderBox child) => !_fige;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // Rien ne se touche avant que le score soit posé.
    final libre = !_fige && (!_envol.avance.isAnimating || _envol._pose);
    if (libre) return super.hitTest(result, position: position);
    if (!size.contains(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}
