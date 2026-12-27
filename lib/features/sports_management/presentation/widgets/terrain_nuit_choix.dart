part of 'terrain_nuit.dart';

/// Ce qui est touché : une place du terrain (et celui qui y joue), ou un
/// remplaçant. Tient aussi le mouvement des joueurs d'un endroit à l'autre.
class ChoixNuit extends ChangeNotifier {
  FootballFormationSlot? _place;
  MatchCompositionEntry? _joueur;
  bool _glisse = false;

  /// La place touchée, libre ou non. Rien quand c'est un remplaçant.
  FootballFormationSlot? get place => _place;

  /// Celui qui y joue, ou le remplaçant touché.
  MatchCompositionEntry? get joueur => _joueur;

  bool get actif => _place != null || _joueur != null;

  /// Le bas de l'écran propose un choix (pas pendant qu'on glisse un joueur
  /// du doigt).
  bool get ouvert => actif && !_glisse;

  /// Le terrain, pour l'amener à l'écran.
  final terrain = GlobalKey();

  final _vols = _Vols();

  int? _indexTouche(EquipeNuit e) {
    final p = _place;
    if (p == null) return null;
    final i = e.places.indexWhere(
      (s) => s.label == p.label && (s.position - p.position).distance < .001,
    );
    return i < 0 ? null : i;
  }

  void _montre({FootballFormationSlot? place, MatchCompositionEntry? joueur}) {
    _place = place;
    _joueur = joueur;
    notifyListeners();
    if (actif) unawaited(cadre());
  }

  void annule() {
    if (actif || _glisse) {
      _glisse = false;
      _montre();
    }
  }

  /// Une place du terrain est touchée.
  void touchePlace(EquipeNuit e, int i) {
    final slot = e.places[i];
    final ici = e.onze[i];
    if (e._attend(ici)) return e.live!.surAttente?.call();
    final depuis = _indexTouche(e);
    if (!actif) return _montre(place: slot, joueur: ici);
    if (depuis == i) return annule();
    if (depuis == null) {
      // Un remplaçant était touché : il vient ici.
      final entre = _joueur!;
      return _va(e, () => e.surPlace!(entre, slot));
    }
    final la = e.onze[depuis];
    // Deux places vides : on change simplement de choix.
    if (la == null && ici == null) return _montre(place: slot);
    _va(
      e,
      () => la != null
          ? e.surPlace!(la, slot)
          : e.surPlace!(ici!, e.places[depuis]),
    );
  }

  /// Un remplaçant est touché, sous le terrain ou dans le choix du bas.
  /// [suite] : la place libre suivante s'allume, jusqu'à la dernière.
  void toucheRemplacant(
    EquipeNuit e,
    MatchCompositionEntry j, {
    bool suite = false,
  }) {
    if (e._attend(j)) return e.live!.surAttente?.call();
    if (!actif) return _montre(joueur: j);
    final depuis = _indexTouche(e);
    if (depuis == null) {
      return _joueur?.participantId == j.participantId
          ? annule()
          : _montre(joueur: j);
    }
    FootballFormationSlot? apres;
    if (suite && e.onze[depuis] == null && e.banc.length > 1) {
      for (var k = 1; k < e.places.length && apres == null; k++) {
        final i = (depuis + k) % e.places.length;
        if (e.onze[i] == null) apres = e.places[i];
      }
    }
    final slot = e.places[depuis];
    _va(e, () => e.surPlace!(j, slot), apres: apres);
  }

  /// La bulle des remplaçants est touchée : le joueur du terrain y va.
  void toucheBanc(EquipeNuit e) {
    if (!actif) return;
    final depuis = _indexTouche(e);
    final j = depuis == null ? null : e.onze[depuis];
    j == null ? annule() : auBanc(e, j);
  }

  void auBanc(EquipeNuit e, MatchCompositionEntry j) =>
      _va(e, () => e.surBanc!(j));

  /// Un joueur est lâché du doigt sur une place.
  void depose(
    EquipeNuit e,
    MatchCompositionEntry j,
    FootballFormationSlot slot,
  ) =>
      _va(e, () => e.surPlace!(j, slot));

  void _va(
    EquipeNuit e,
    FutureOr<void> Function() change, {
    FootballFormationSlot? apres,
  }) {
    _glisse = false;
    if (e.live == null) {
      bouge(change);
    } else {
      unawaited(bougeAuRetour(() async => change()));
    }
    _montre(place: apres);
  }

  /// Change la composition ; chacun va à sa nouvelle place en glissant.
  /// [pas] : l'un après l'autre.
  void bouge(VoidCallback change, {Duration pas = Duration.zero}) {
    _vols.note();
    change();
    WidgetsBinding.instance.addPostFrameCallback((_) => _vols.pars(pas));
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// La même chose, quand le changement passe par le serveur.
  Future<void> bougeAuRetour(Future<void> Function() change) async {
    _vols.note();
    final avant = _vols._avant;
    await change();
    _vols._avant = avant;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _vols.pars(Duration.zero))
      ..ensureVisualUpdate();
  }

  /// Le terrain à l'écran dès qu'on touche quelque chose : la page glisse
  /// juste ce qu'il faut. S'il est trop grand, on garde au moins la place
  /// touchée.
  Future<void> cadre() async {
    // Le bas de l'écran vient de grandir : on attend qu'il soit posé.
    final c = terrain.currentContext;
    if (c == null) return;
    await Future<void>.delayed(
      NuitMouvement.dureeDe(c) + const Duration(milliseconds: 20),
    );
    if (c.mounted) await _cadre(c, _place, NuitMouvement.calme(c));
  }

  /// Le terrain de [c] à l'écran, tout de suite.
  static void cadreSansAttendre(BuildContext c) =>
      unawaited(_cadre(c, null, true));

  static Future<void> _cadre(
    BuildContext c,
    FootballFormationSlot? p,
    bool calme,
  ) async {
    final page = Scrollable.maybeOf(c);
    final vue = page?.context.findRenderObject();
    final boite = c.findRenderObject();
    if (vue is! RenderBox || boite is! RenderBox || !boite.hasSize) return;
    final y = boite.localToGlobal(Offset.zero, ancestor: vue).dy;
    final z = boite.size.height;
    const h = 8.0;
    final b = vue.size.height - 10;
    var d = y > h
        ? math.max(0.0, math.min(y - h, y + z - b))
        : y + z < b
            ? math.max(y + z - b, y - h)
            : 0.0;
    if (p != null && z > b - h) {
      final m = y - d + p.position.dy * z;
      if (m - 36 < h) {
        d += m - 36 - h;
      } else if (m + 58 > b) {
        d += m + 58 - b;
      }
    }
    final position = page!.position;
    final cible = (position.pixels + d)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((cible - position.pixels).abs() < 4) return;
    if (calme) {
      position.jumpTo(cible);
    } else {
      await position.animateTo(
        cible,
        duration: NuitMouvement.duree,
        curve: NuitMouvement.doux,
      );
    }
  }

  @override
  void dispose() {
    _vols.dispose();
    super.dispose();
  }
}

/// Fait voler les joueurs d'un endroit à l'autre : on note où est chacun, on
/// change, on regarde où il est arrivé, puis il y va en glissant.
class _Vols extends ChangeNotifier {
  static const duree = Duration(milliseconds: 560);
  static const courbe = Cubic(.45, .05, .15, 1);

  final _cases = <String, _CaseVolanteState>{};
  final _enVol = <String, (OverlayEntry, AnimationController)>{};
  var _avant = <String, (String, Rect)>{};

  /// Choisi en bas de l'écran : c'est de là qu'il part.
  (String, Rect)? depart;

  bool enVol(String id) => _enVol.containsKey(id);

  void note() {
    _avant = {
      for (final MapEntry(:key, :value) in _cases.entries)
        if (value.place case final r?) key: (value.widget.lieu, r),
    };
    if (depart case (final id, final r)?) {
      _avant[id] = ('choix', r);
      depart = null;
    }
  }

  void pars(Duration pas) {
    final avant = _avant;
    _avant = {};
    var k = 0;
    for (final MapEntry(key: id, value: c) in [..._cases.entries]) {
      final a = avant[id];
      final r = c.place;
      if (a == null || r == null || NuitMouvement.calme(c.context)) continue;
      if (a.$1 != c.widget.lieu) {
        if (_vole(c, id, a.$2, r, pas * k)) k++;
      }
    }
  }

  bool _vole(
    _CaseVolanteState c,
    String id,
    Rect de,
    Rect vers,
    Duration attente,
  ) {
    final vue = Scrollable.maybeOf(c.context)?.context.findRenderObject();
    var depart = de.center;
    var arrivee = vers.center;
    var disparait = false;
    var apparait = false;
    if (vue is RenderBox) {
      // Un bout du chemin est hors de l'écran : il part du bord, ou il s'y
      // arrête.
      final r = vue.localToGlobal(Offset.zero) & vue.size;
      double bord(double y) => y.clamp(r.top - 10, r.bottom - 8);
      if (_cases[id]!.widget.lieu != 'choix' && depart.dy < r.top - 10) {
        apparait = true;
        depart = Offset(depart.dx, bord(depart.dy));
      }
      disparait = bord(arrivee.dy) != arrivee.dy;
      arrivee = Offset(arrivee.dx, bord(arrivee.dy));
      if (apparait && disparait) return false;
    }
    _pose(id);
    final total = attente + duree;
    final va = AnimationController(vsync: c, duration: total);
    final debut = attente.inMicroseconds / total.inMicroseconds;
    final entree = c.widget.entree;
    final taille = c.widget.taille;
    final gardien = c.widget.lieu == 'terrain'
        ? entree.wearsGoalkeeperKit
        : entree.isGoalkeeper;
    final echelle0 = de.width / vers.width;
    final kit = c._kit;
    final photo = PhotoNuit(entree: entree, taille: taille, gardien: gardien);
    final rang = c.widget.rang;
    final seul = c.widget.seul;
    final petit = c.widget.petit;
    final nom = DecoratedBox(
      decoration: BoxDecoration(
        color: rang ? NuitCouleurs.sol : NomSurPelouse.fond(petit),
        borderRadius: BorderRadius.circular(rang ? 13 : 9),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: rang ? 9 : 6),
        child: Text(
          entree.displayName.trim(),
          softWrap: false,
          style: rang ? NuitTexte.texte : NomSurPelouse.style(19, petit),
        ),
      ),
    );
    Widget joueur = rang
        ? Row(
            children: [
              SizedBox(width: 150 - taille / 2),
              photo,
              const SizedBox(width: 5),
              nom,
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!seul) ...[photo, const SizedBox(height: 3)],
              nom,
            ],
          );
    if (kit != null) joueur = CompositionKitScope(kit: kit, child: joueur);
    final vol = OverlayEntry(
      builder: (context) => AnimatedBuilder(
        animation: va,
        child: IgnorePointer(child: ExcludeSemantics(child: joueur)),
        builder: (context, child) {
          final brut = ((va.value - debut) / (1 - debut)).clamp(0.0, 1.0);
          final t = courbe.transform(brut);
          final o = Offset.lerp(depart, arrivee, t)!;
          return Positioned(
            left: o.dx - 150,
            top: o.dy - taille / 2,
            width: 300,
            child: Opacity(
              opacity: apparait
                  ? math.min(1, t * 2)
                  : disparait
                      ? math.min(1, (1 - t) * 2)
                      : 1,
              child: Transform.scale(
                alignment: Alignment.topCenter,
                scale:
                    echelle0 + (1 - echelle0) * t + .15 * math.sin(math.pi * t),
                child: child,
              ),
            ),
          );
        },
      ),
    );
    _enVol[id] = (vol, va);
    Overlay.of(c.context, rootOverlay: true).insert(vol);
    notifyListeners();
    va.forward().whenComplete(() => _pose(id));
    return true;
  }

  void _pose(String id) {
    final vol = _enVol.remove(id);
    if (vol == null) return;
    vol.$1
      ..remove()
      ..dispose();
    vol.$2.dispose();
    if (hasListeners) notifyListeners();
  }

  @override
  void dispose() {
    for (final (vol, va) in _enVol.values) {
      vol
        ..remove()
        ..dispose();
      va.dispose();
    }
    _enVol.clear();
    super.dispose();
  }
}

/// La case d'un joueur : le mouvement sait où elle est.
class _CaseVolante extends StatefulWidget {
  const _CaseVolante({
    required this.choix,
    required this.entree,
    required this.lieu,
    required this.taille,
    required this.child,
    this.rang = false,
    this.seul = false,
    this.petit = false,
    super.key,
  });

  /// Le prénom, sans photo.
  final bool seul;

  /// Il vit sur le petit terrain du Live.
  final bool petit;

  /// Une ligne : le prénom est à droite de la photo.
  final bool rang;
  final ChoixNuit? choix;
  final MatchCompositionEntry entree;
  final String lieu;
  final double taille;
  final Widget child;

  @override
  State<_CaseVolante> createState() => _CaseVolanteState();
}

class _CaseVolanteState extends State<_CaseVolante>
    with TickerProviderStateMixin {
  ClubKit? _kit;

  String get _id => widget.entree.participantId;

  /// Où est sa photo, à l'écran.
  Rect? get place {
    final b = mounted ? context.findRenderObject() : null;
    if (b is! RenderBox || !b.hasSize) return null;
    if (widget.rang) {
      return b.localToGlobal(Offset(6, (b.size.height - widget.taille) / 2)) &
          Size.square(widget.taille);
    }
    final haut = widget.lieu == 'banc' && !widget.seul
        ? 5.0
        : (b.size.height - widget.taille) / 2;
    return b.localToGlobal(
          Offset((b.size.width - widget.taille) / 2, haut),
        ) &
        Size.square(widget.taille);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _kit = CompositionKitScope.maybeOf(context);
    widget.choix?._vols._cases[_id] = this;
  }

  @override
  void didUpdateWidget(covariant _CaseVolante old) {
    super.didUpdateWidget(old);
    if (old.choix != widget.choix ||
        old.entree.participantId != widget.entree.participantId) {
      _quitte(old);
    }
    widget.choix?._vols._cases[_id] = this;
  }

  void _quitte(_CaseVolante w) {
    final vols = w.choix?._vols;
    final id = w.entree.participantId;
    if (vols != null && identical(vols._cases[id], this)) {
      vols._cases.remove(id);
      // Son vol est animé par cette case.
      scheduleMicrotask(() => vols._pose(id));
    }
  }

  @override
  void dispose() {
    final vols = widget.choix?._vols;
    if (vols != null && identical(vols._cases[_id], this)) {
      vols._cases.remove(_id);
      final vol = vols._enVol.remove(_id);
      if (vol != null) {
        vol.$2.dispose();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          vol.$1
            ..remove()
            ..dispose();
        });
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _CacheEnVol(choix: widget.choix, id: _id, child: widget.child);
}

/// Caché pendant que son double vole.
class _CacheEnVol extends StatelessWidget {
  const _CacheEnVol({
    required this.choix,
    required this.id,
    required this.child,
  });

  final ChoixNuit? choix;
  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final vols = choix?._vols;
    if (vols == null) return child;
    return ListenableBuilder(
      listenable: vols,
      child: child,
      builder: (context, child) =>
          Opacity(opacity: vols.enVol(id) ? 0 : 1, child: child),
    );
  }
}

/// Un appui long, et le joueur suit le doigt.
class _Deplacable extends StatelessWidget {
  const _Deplacable({
    required this.entree,
    required this.choix,
    required this.taille,
    required this.child,
    this.seul = false,
    this.petit = false,
  });

  /// Le prénom, sans photo.
  final bool seul;

  /// Il vit sur le petit terrain du Live.
  final bool petit;

  /// Rien : il ne bouge pas.
  final MatchCompositionEntry? entree;
  final ChoixNuit? choix;
  final double taille;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final e = entree;
    if (e == null) return child;
    final defile = DragAutoScroller(context);
    final kit = CompositionKitScope.maybeOf(context);
    Widget sousLeDoigt = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!seul) ...[
          PhotoNuit(
            entree: e,
            taille: taille,
            gardien: e.wearsGoalkeeperKit,
            tour: true,
          ),
          const SizedBox(height: 3),
        ],
        DecoratedBox(
          decoration: BoxDecoration(
            color: NuitCouleurs.rouge,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              e.displayName.trim(),
              softWrap: false,
              style: NomSurPelouse.style(19, petit),
            ),
          ),
        ),
      ],
    );
    if (kit != null) {
      sousLeDoigt = CompositionKitScope(kit: kit, child: sousLeDoigt);
    }
    return LongPressDraggable<MatchCompositionEntry>(
      data: e,
      delay: const Duration(milliseconds: 280),
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: FractionalTranslation(
        translation: const Offset(-.5, -.85),
        child: Transform.scale(scale: 1.2, child: sousLeDoigt),
      ),
      childWhenDragging: Opacity(opacity: .25, child: child),
      onDragStarted: () {
        choix
          ?.._glisse = true
          .._montre();
      },
      onDragUpdate: (d) => defile.update(d.globalPosition),
      onDragEnd: (_) {
        defile.stop();
        choix?.annule();
      },
      child: child,
    );
  }
}

/// Le choix, en bas de l'écran : les remplaçants montent sous le pouce, le
/// terrain reste devant les yeux.
class ChoixBasNuit extends StatelessWidget {
  const ChoixBasNuit({
    required this.choix,
    required this.equipe,
    this.kit,
    super.key,
  });

  final ChoixNuit choix;
  final EquipeNuit equipe;
  final ClubKit? kit;

  static String metier(String poste) => switch (poste) {
        'DG' => 'arrière gauche',
        'DD' => 'arrière droit',
        'MG' => 'milieu gauche',
        'MD' => 'milieu droit',
        final p when p.startsWith('GB') => 'gardien',
        final p when p.startsWith('D') => 'défenseur central',
        final p when p.startsWith('MD') => 'milieu défensif',
        final p when p.startsWith('MO') => 'milieu offensif',
        final p when p.startsWith('M') => 'milieu central',
        final p when p.startsWith('AG') => 'ailier gauche',
        final p when p.startsWith('AD') => 'ailier droit',
        _ => 'buteur',
      };

  @override
  Widget build(BuildContext context) {
    final place = choix.place;
    final joueur = choix.joueur;
    final nom = joueur?.displayName.trim();
    // La croix dépasse de quatre points à droite.
    final fermer = SizedBox(
      width: 40,
      height: 44,
      child: OverflowBox(
        maxWidth: 44,
        alignment: Alignment.centerLeft,
        child: NuitIcone(
          NuitIcones.close,
          nom: 'Fermer',
          onTap: choix.annule,
          taille: 24,
          cote: 44,
        ),
      ),
    );
    if (place == null) {
      return _tete(
        [
          Expanded(
            child: Text('Touche une place pour $nom.', style: NuitTexte.texte),
          ),
          fermer,
        ],
      );
    }
    final dessous = boutonsDessous(context);
    final retire = joueur == null
        ? null
        : NuitBouton.noir(
            equipe.retirer ? 'Retirer' : 'Sur le banc',
            haut: 44,
            large: dessous,
            onTap: () => choix.auBanc(equipe, joueur),
          );
    Widget contenu = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _tete([
          Expanded(
            child: joueur == null
                ? Text(
                    'Qui joue ${metier(place.label)}\u00A0?',
                    style: NuitTexte.texte,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nom!, style: NuitTexte.texte.enDemi),
                      Text(
                        'Touche celui qui prend sa place.',
                        style: NuitTexte.petit.enGris.copyWith(height: 18 / 15),
                      ),
                    ],
                  ),
          ),
          if (joueur != null && !dessous) retire!,
          fermer,
        ]),
        if (dessous && retire != null) retire,
        if (equipe.banc.isNotEmpty)
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .33,
            ),
            child: NuitDeborde(
              cote: 6,
              haut: 0,
              bas: 4,
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 8),
                child: GrilleNuit(
                  min: 68,
                  cases: [
                    for (final e in equipe.banc)
                      Builder(
                        key: ValueKey('choix-${e.participantId}'),
                        builder: (context) => JoueurBancNuit(
                          entree: e,
                          fois: equipe.fois[e.participantId] ?? 0,
                          dernier: equipe.derniers.contains(e.participantId),
                          onTap: () {
                            final b = context.findRenderObject()! as RenderBox;
                            choix._vols.depart = (
                              e.participantId,
                              b.localToGlobal(
                                      Offset(b.size.width / 2 - 22, 4)) &
                                  const Size.square(44),
                            );
                            choix.toucheRemplacant(equipe, e, suite: true);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          )
        else if (joueur == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
            child: Text(
              'Il ne reste personne sur le banc.',
              style: NuitTexte.texte.enGris,
            ),
          ),
      ],
    );
    if (kit != null) contenu = CompositionKitScope(kit: kit!, child: contenu);
    return contenu;
  }

  Widget _tete(List<Widget> enfants) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Row(spacing: 8, children: enfants),
        ),
      );
}
