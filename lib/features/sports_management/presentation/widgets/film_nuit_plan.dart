part of 'film_nuit.dart';

/// Un joueur (ou le coach) de la vidéo.
class _Joueur {
  _Joueur(this.prenom, this.vue, {this.entree, this.coach = false});

  /// La taille à laquelle il est dessiné, avant d'être mis à l'échelle.
  static const dessin = 132.0;

  final String prenom;
  final Widget vue;
  final MatchCompositionEntry? entree;
  final bool coach;

  bool terrain = false;

  /// Dans la bulle du bas : où est sa photo (repère de l'écran), sa taille,
  /// et la place de son prénom (repère de la bulle).
  Offset de = Offset.zero;
  double t = 0;
  Rect place = Rect.zero;
  bool aCote = false;

  /// Sur la pelouse, en mètres depuis le rond central.
  double x = 0, y = 0;

  /// Son prénom sur la page : décalage depuis la photo, et taille.
  ({double dx, double dy, double width, double height}) nom =
      (dx: 0, dy: 23, width: 0, height: 0);
  Widget etiquette = const SizedBox.shrink();

  /// Le décalage de son prénom quand la caméra est penchée.
  double sous = 0, cote = 0;

  /// Il apparaît, il part, il arrive ; sa ligne est complète.
  double t0 = 0, t1 = 0, t2 = 0, fin = 0;
  bool derniere = false;
}

class _Ligne {
  _Ligne(this.titre, this.joueurs);

  final String titre;
  final List<_Joueur> joueurs;
  double debut = 0, fin = 0;
}

/// Où est posée la page sous la vidéo : son échelle et son coin.
class _Base {
  const _Base(this.z, this.x, this.y);

  factory _Base.entre(_Base a, _Base b, double s) =>
      _Base(_mi(a.z, b.z, s), _mi(a.x, b.x, s), _mi(a.y, b.y, s));

  final double z, x, y;
}

/// Une caméra qui se penche plus ou moins : droite au-dessus, on a exactement
/// le terrain de la page ; penchée, on est dans la tribune, derrière notre
/// but.
class _Camera {
  const _Camera({
    required this.x,
    required this.y,
    required this.th,
    required this.p,
    required this.s,
    required this.cx,
    required this.cy,
  });

  final double x, y, th, p, s, cx, cy;

  ({double x, double y, double k}) regard(double a, double b, [double z = 0]) {
    final si = math.sin(th), co = math.cos(th), dy = b - y;
    final k = 1 / math.max(.05, 1 + (dy * si - z * co) * p);
    return (
      x: cx + s * (a - x) * k,
      y: cy - s * (dy * co + z * si) * k,
      k: k,
    );
  }
}

/// Une courbe qui passe par des points sans jamais les dépasser : la caméra ne
/// s'arrête ni ne repart d'un coup.
double Function(double) _courbe(List<double> ts, List<double> ys) {
  final n = ts.length;
  final d = [
    for (var i = 0; i < n - 1; i++) (ys[i + 1] - ys[i]) / (ts[i + 1] - ts[i]),
  ];
  final m = [
    for (var i = 0; i < n; i++)
      i == 0 || i == n - 1 || d[i - 1] * d[i] <= 0
          ? 0.0
          : 2 * d[i - 1] * d[i] / (d[i - 1] + d[i]),
  ];
  return (t) {
    if (t <= ts.first) return ys.first;
    if (t >= ts.last) return ys.last;
    var i = 0;
    while (t > ts[i + 1]) {
      i++;
    }
    final h = ts[i + 1] - ts[i], u = (t - ts[i]) / h, u2 = u * u, u3 = u2 * u;
    return (2 * u3 - 3 * u2 + 1) * ys[i] +
        (u3 - 2 * u2 + u) * h * m[i] +
        (-2 * u3 + 3 * u2) * ys[i + 1] +
        (u3 - u2) * h * m[i + 1];
  };
}

/// Tout ce qui se décide avant de lancer la vidéo : qui passe quand, où, et le
/// chemin de la caméra.
class _Plan {
  _Plan({
    required this.data,
    required this.taille,
    required this.echelle,
    required this.haut,
    required this.bas,
    required this.calme,
    required Rect? page,
    required Rect? fenetre,
  }) {
    _bandeau();
    this.fenetre = fenetre != null && fenetre.top > 30 && fenetre.bottom < h
        ? fenetre
        : Rect.fromLTWH(10, haut + 52, w - 20, 0);
    _page = page ??
        Rect.fromCenter(
          center: Offset(w / 2, h / 2),
          width: math.min(w - 20, 540),
          height: math.min(w - 20, 540) / TerrainNuit.forme,
        );
    hBulle = (h * .3).clamp(196, 236) * math.min(1.35, echelle.scale(18) / 18);
    yBulle = h - bas - 10 - hBulle;
    // Vu d'au-dessus, le terrain entier tient entre le bandeau et la bulle.
    final libre = yBulle - 10 - (yb + 10);
    final z = math.min(1.0, libre / _page.height);
    enHaut = _Base(
      z,
      w / 2 - _page.center.dx * z,
      yb + 10 + (libre - _page.height * z) / 2,
    );
    _joueursEtLignes();
    _minutage();
    _chemin();
    _nomsPenches();
  }

  /// La pelouse de la page, en mètres.
  static const large_ = LignesNuit.largeur, long_ = LignesNuit.longueur;
  static const sousLesPieds = -9.0;

  static TextStyle get style =>
      NuitTexte.texte.enDemi.copyWith(height: 21 / 18);
  static TextStyle get styleClub => NuitTexte.petit.copyWith(height: 17 / 15);

  final CompositionPresentationData data;
  final Size taille;
  final TextScaler echelle;
  final double haut, bas;
  final bool calme;

  double get w => taille.width;
  double get h => taille.height;

  /// Sur un grand écran, le bandeau et la bulle gardent la largeur d'un
  /// téléphone.
  double get large => math.min(w, 560);
  double get gauche => (w - large) / 2;

  late final Rect fenetre;
  late final Rect _page;

  // ---------------------------------------------------------- le bandeau
  late final double hb, largePasse;
  late final bool codeDessous;
  double get yb => haut + 10 + hb;
  Rect get bandeau => Rect.fromLTWH(gauche + 10, haut + 10, large - 20, hb);
  String get club => data.ownIsHome ? data.homeName : data.awayName;
  String? get code => data.formationCode;

  Size _mesure(String texte, TextStyle style, [double max = double.infinity]) {
    final p = TextPainter(
      text: TextSpan(text: texte, style: style),
      textDirection: TextDirection.ltr,
      textScaler: echelle,
    )..layout(maxWidth: math.max(1, max));
    final s = Size(p.width.ceilToDouble(), p.height.ceilToDouble());
    p.dispose();
    return s;
  }

  /// Il prend la hauteur de son texte : un nom de club long passe sur deux ou
  /// trois lignes.
  void _bandeau() {
    largePasse = _mesure('Passer', NuitTexte.texte.enDemi).width + 32;
    final place = large - 20 - 12 - 44 - largePasse - 22;
    final c = code == null ? 0.0 : _mesure(code!, style).width + 10;
    codeDessous = code != null && place - c < 90;
    final l = place - (codeDessous ? 0 : c);
    final texte = _mesure(club, styleClub, l).height +
        _mesure('Le onze de départ', style, l).height +
        (codeDessous ? _mesure(code!, style, l).height : 0);
    hb = math.max(66, texte + 17);
  }

  // ----------------------------------------------------------- la bulle
  late final double hBulle, yBulle;
  double get hTitre => math.max(38, echelle.scale(18) * 1.5);

  final lignes = <_Ligne>[];
  late final List<_Joueur> joueurs;

  /// Le haut du terrain d'abord : un joueur plus proche passe devant.
  late final List<_Joueur> surPelouse;

  void _joueursEtLignes() {
    Widget vue(String nom, String? photo, String? famille, bool gardien) =>
        RepaintBoundary(
          child: ExcludeSemantics(
            child: PlayerAvatar(
              photoUrl: photo,
              name: nom,
              lastName: famille,
              isGoalkeeper: gardien,
              size: _Joueur.dessin,
              fallbackScale: .86,
            ),
          ),
        );
    _Joueur de(MatchCompositionEntry e) => _Joueur(
          e.displayName.trim(),
          vue(
            e.displayName,
            e.photoUrl,
            e.lastInitial,
            e.wearsGoalkeeperKit,
          ),
          entree: e,
        );
    final onze = [
      for (final e in data.field)
        if (!e.isVacant) e,
    ];
    final equipe = EquipeNuit.lecture(onze);
    final noms = TerrainNuit.noms(equipe, _page.size, echelle);
    final photo = TerrainNuit.photo(_page.width);
    int metier(MatchCompositionEntry e) {
      final p = (e.slotLabel ?? '').trim().toUpperCase();
      if (p.startsWith('GB')) return 0;
      if (p.startsWith('D')) return 1;
      if (p.startsWith('M')) return 2;
      if (p.isNotEmpty) return 3;
      // Un ancien match sans poste écrit : sa place sur le terrain le dit.
      final y = e.y ?? .5;
      return y > .86
          ? 0
          : y > .64
              ? 1
              : y > .36
                  ? 2
                  : 3;
    }

    for (final (m, un, des) in const [
      (0, 'Gardien', 'Gardiens'),
      (1, 'Défenseur', 'Défenseurs'),
      (2, 'Milieu', 'Milieux'),
      (3, 'Attaquant', 'Attaquants'),
    ]) {
      final les = [
        for (var i = 0; i < onze.length; i++)
          if (metier(onze[i]) == m) i,
      ]..sort((a, b) => (onze[a].x ?? .5).compareTo(onze[b].x ?? .5));
      if (les.isEmpty) continue;
      lignes.add(
        _Ligne(les.length > 1 ? des : un, [
          for (final i in les)
            () {
              final j = de(onze[i])..terrain = true;
              final c = TerrainNuit.surPelouse(equipe.places[i].position);
              final n = noms[i]!;
              return j
                ..x = (c.dx - .5) * large_
                ..y = (.5 - c.dy) * long_
                ..nom = (
                  dx: n.place.center.dx - n.centre.dx,
                  dy: n.place.top - n.centre.dy,
                  width: n.place.width,
                  height: n.place.height,
                )
                ..etiquette = NomSurPelouse(j.prenom, deux: n.surDeuxLignes);
            }(),
        ]),
      );
    }
    for (var i = 0; i < data.bench.length; i += 8) {
      lignes.add(
        _Ligne(data.bench.length > 1 ? 'Remplaçants' : 'Remplaçant', [
          for (final e in data.bench.skip(i).take(8)) de(e),
        ]),
      );
    }
    if (data.coach case final c?) {
      lignes.add(
        _Ligne('Coach', [
          _Joueur(
            c.name.trim(),
            vue(c.name, c.photoUrl, null, false),
            coach: true,
          ),
        ]),
      );
    }
    joueurs = [for (final e in lignes) ...e.joueurs];
    surPelouse = [
      for (final j in joueurs)
        if (j.terrain) j,
    ]..sort((a, b) => b.y.compareTo(a.y));
    _photo = photo;
    for (final e in lignes) {
      _dispose(e.joueurs);
    }
  }

  late final double _photo;

  /// Range une ligne de joueurs dans la bulle.
  void _dispose(List<_Joueur> js) {
    final n = js.length;
    final lp = large - 20 - 16, hp = hBulle - hTitre - 20;
    double mot(String t) => RegExp(r'[^\s-]+-?')
        .allMatches(t)
        .map((m) => _mesure(m[0]!, style).width)
        .fold(0, math.max);
    final long = js.map((j) => mot(j.prenom)).reduce(math.max);
    var c = math.min(n, 4);
    while (c > 1 && (long > lp / c - 4 || n > 4 && c > (n / 2).ceil())) {
      c--;
    }
    c = [c, n > 9 ? 4 : 1, (n / 3).ceil()].reduce(math.max);
    var rangs = (n / c).ceil();
    var lc = lp / c;
    final interligne = echelle.scale(21);
    final hn = js.any((j) => _mesure(j.prenom, style).width > lc - 6)
        ? interligne * 2
        : interligne + 1;
    var hl = hp / rangs;
    var t = [_Joueur.dessin, lc - 8, hl - hn - 6].reduce(math.min);
    // Trop serré pour écrire dessous : le prénom passe à droite de la photo,
    // sur deux colonnes.
    final aCote = t < 46 && n > 1;
    if (aCote) {
      c = math.min(2, n);
      rangs = (n / c).ceil();
      lc = lp / c;
      hl = hp / rangs;
      t = math.min(56, hl - 3);
    }
    t = math.max(20, t);
    for (final (i, j) in js.indexed) {
      final r = i ~/ c;
      final nb = r < rangs - 1 ? c : n - c * r;
      final x = 8 + lp / 2 + lc * (i % c - (nb - 1) / 2);
      final y = hTitre + 10 + hl * r;
      j
        ..t = t
        ..aCote = aCote;
      if (aCote) {
        final g = x - lc / 2 + 8;
        j
          ..de = Offset(gauche + 10 + g + t / 2, yBulle + y + hl / 2)
          ..place = Rect.fromLTWH(g + t + 9, y, lc - t - 19, hl);
      } else {
        final v = y + (hl - (t + 6 + hn)) / 2;
        j
          ..de = Offset(gauche + 10 + x, yBulle + v + t / 2)
          ..place = Rect.fromLTWH(x - lc / 2, v + t + 6, lc, hn + 4);
      }
    }
  }

  // ---------------------------------------------------------- le minutage
  late final double tA, tT, fin, duree;

  void _minutage() {
    tA = calme ? 2.6 : 3.3;
    var t = tA + (calme ? .1 : 3.7);
    final pas = calme ? 0.0 : .12, vol = calme ? .5 : .78;
    for (final e in lignes) {
      final n = e.joueurs.length;
      e.debut = t;
      for (final (j, a) in e.joueurs.indexed) {
        a.t0 = t + .16 + .12 * j;
      }
      final lu = t + .16 + .12 * (n - 1) + .45 + .95 + .26 * n;
      if (e.joueurs.first.coach) {
        e.fin = t = lu + .5;
      } else {
        for (final (j, a) in e.joueurs.indexed) {
          a
            ..t1 = lu + pas * j
            ..t2 = a.t1 + vol;
        }
        e.fin = lu + pas * (n - 1) + vol;
        t = e.fin - (calme ? 0 : .3);
      }
      for (final a in e.joueurs) {
        a.fin = e.fin;
      }
    }
    fin = t + (data.coach == null ? 1.1 : 0);
    duree = fin + (calme ? .5 : 1.05);
  }

  Map<String, double> get moments => {
        'Affiche': 1.9,
        for (final e in lignes)
          e.titre: e.debut + .16 + .12 * (e.joueurs.length - 1) + .6,
        'Dessus': tT + .2,
        'Fin': fin,
        'Durée': duree,
      };

  // ----------------------------------------------------------- la caméra
  late final _Base enHaut;
  late final double _avantDessus, rang1;
  late final List<double Function(double)> _c;

  double get _sP => _page.width / large_;

  _Base baseDe(Rect? page) {
    final r = page ?? _page;
    return _Base(1, r.center.dx - _page.center.dx, r.top);
  }

  Rect terrainDe(_Base b) => Rect.fromLTWH(
        b.x + _page.left * b.z,
        b.y,
        _page.width * b.z,
        _page.height * b.z,
      );

  double tailleDe(_Camera c, double k, double v) =>
      _photo * c.s * k / _sP * _mi(1, .86, math.min(1, v * 2));

  /// Elle descend derrière notre but, remonte le terrain ligne après ligne,
  /// puis passe au-dessus.
  void _chemin() {
    // Sur un écran large, elle ne s'approche pas plus que sur un téléphone.
    final l = math.min(w, h * .62);
    final t0 = tA + 1.15;
    final onze = [
      for (final e in lignes)
        if (e.joueurs.first.terrain) e,
    ];
    if (onze.isNotEmpty) {
      for (final a in onze.last.joueurs) {
        a.derniere = true;
      }
    }
    final pts = <List<double>>[];
    void plan(
      double t,
      double y,
      double th,
      double d,
      double s,
      double cy,
    ) =>
        pts.add([t, y, th * math.pi / 180, d == 0 ? 0 : 1 / d, s, cy]);
    double milieu(double u) => yb + (yBulle - yb) * u;
    double plein(double u) => yb + (h - yb) * u;
    rang1 = lignes.isEmpty ? t0 + 2.5 : lignes.first.debut;
    plan(tA - .1, 4, 75, 118, l / 73, plein(.54));
    plan(t0 + .2, 6, 75, 116, l / 69, plein(.55));
    plan(math.max(t0 + .4, rang1 - .35), 9, 74, 110, l / 63, plein(.54));
    for (final e in onze) {
      final ys = e.joueurs.map((a) => a.y),
          xs = e.joueurs.map((a) => a.x.abs());
      final bas = ys.reduce(math.min), haut = ys.reduce(math.max);
      final m = (bas + haut) / 2;
      final r = ((m + 44) / 80).clamp(0.0, 1.0);
      final ou = milieu(m < -34 ? .8 : _mi(.74, .62, r));
      final et = math.max(0.0, haut - bas - 8);
      final s = math.min(
            l / 60,
            (l / 2 - 46) / math.max(14, xs.reduce(math.max)),
          ) *
          (1 - math.min(.16, et * .008));
      final f = m - et * .1;
      plan(
        math.max(pts.last[0] + .05, e.joueurs.first.t1 - .1),
        f - 1,
        m < -34 ? 64 : _mi(56, 54, r),
        95,
        s * .98,
        ou,
      );
      plan(e.fin + .3, f + 1, m < -34 ? 63 : _mi(55, 53, r), 95, s * 1.01, ou);
    }
    tT = (onze.isEmpty ? pts.last[0] : onze.last.fin + .3) + 1.25;
    plan(
      tT,
      0,
      0,
      0,
      _sP * enHaut.z,
      enHaut.y + _page.height * enHaut.z / 2,
    );
    _avantDessus = pts[pts.length - 2][0];
    final ts = [for (final p in pts) p[0]];
    _c = [
      for (var i = 1; i < 6; i++) _courbe(ts, [for (final p in pts) p[i]]),
    ];
  }

  _Camera camera(double t, _Base b) {
    final dessus = terrainDe(b).center;
    if (calme || t >= tT) {
      return _Camera(
        x: 0,
        y: 0,
        th: 0,
        p: 0,
        s: _sP * b.z,
        cx: dessus.dx,
        cy: dessus.dy,
      );
    }
    return _Camera(
      x: 0,
      y: _c[0](t),
      th: _c[1](t),
      p: _c[2](t),
      s: _c[3](t),
      cy: _c[4](t),
      cx: _mi(w / 2, dessus.dx, _doux(_seg(t, _avantDessus, tT))),
    );
  }

  /// Sous la caméra penchée, le prénom est posé sur le bas du maillot, comme à
  /// la télé. S'il touche un visage ou un autre prénom, il se décale au plus
  /// près.
  void _nomsPenches() {
    final onze = [
      for (final e in lignes)
        if (e.joueurs.first.terrain) e,
    ];
    final la = <_Joueur>[];
    double touche(double x, double y, double l, double h, _Boite b) => math.max(
          0,
          math.min(
            (b.l + l) / 2 - (b.x - x).abs(),
            math.min(y + h, b.y + b.h) - math.max(y, b.y),
          ),
        );
    for (final e in onze) {
      la.addAll(e.joueurs);
      // La caméra avance pendant qu'on lit : on regarde la place au début et à
      // la fin.
      final vues = [
        for (final d in const [.05, .4, .75])
          () {
            final c = camera(e.fin + d, enHaut);
            return (
              c: c,
              photos: [
                for (final a in la)
                  () {
                    final p = c.regard(a.x, a.y);
                    final k = tailleDe(c, p.k, 1);
                    return _Boite(a, p.x, p.y - k - 2, k * .68 + 3, k * .64);
                  }(),
              ],
              noms: <_Boite>[],
            );
          }(),
      ];
      final tri = [...e.joueurs]
        ..sort((a, b) => b.nom.width.compareTo(a.nom.width));
      for (final a in tri) {
        final l = a.nom.width + 4, hn = a.nom.height + 2;
        final pieds = [for (final v in vues) v.c.regard(a.x, a.y)];
        Offset ou(int j, double dx, double dy) => Offset(
              _dans(pieds[j].x + dx, l / 2 + 2, w - l / 2 - 2),
              pieds[j].y + sousLesPieds + dy,
            );
        var mieux = double.infinity;
        for (var dy = -6.0; dy <= 34; dy += 2) {
          for (var k = 0; k <= 16; k++) {
            final dx = (k.isOdd ? 1 : -1) * (k / 2).ceil() * 4.0;
            var cout = dy.abs() + dx.abs() * .7;
            for (final (j, v) in vues.indexed) {
              final o = ou(j, dx, dy);
              for (final b in v.photos) {
                if (b.a != a) cout += touche(o.dx, o.dy, l, hn, b) * 30;
              }
              for (final b in v.noms) {
                cout += touche(o.dx, o.dy, l, hn, b) * 45;
              }
            }
            if (cout < mieux - .01) {
              mieux = cout;
              a
                ..sous = dy
                ..cote = dx;
            }
          }
        }
        for (final (j, v) in vues.indexed) {
          final o = ou(j, a.cote, a.sous);
          v.noms.add(_Boite(a, o.dx, o.dy, l, hn));
        }
      }
    }
  }
}

class _Boite {
  const _Boite(this.a, this.x, this.y, this.l, this.h);

  final _Joueur a;
  final double x, y, l, h;
}
