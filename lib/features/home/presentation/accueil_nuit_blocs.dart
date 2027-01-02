part of 'accueil_nuit.dart';

final _blanc = NuitTexte.texte.copyWith(color: Colors.white);

/// L'adresse du prochain match, et ce qui la suit.
final _lieu = _blanc.copyWith(height: 22 / 18);

/// Un écran du match, autour du cercle. Rouge : à faire maintenant.
class _Bouton {
  const _Bouton(
    this.icone,
    this.nom,
    this.surTouche, {
    this.rouge = false,
    this.bat = false,
  });

  final IconData icone;
  final String nom;
  final VoidCallback surTouche;
  final bool rouge;
  final bool bat;
}

/// Le bloc vert : le bandeau, les équipes, la pelouse et le bas. La pelouse est
/// dessinée derrière tout le bloc.
class _Terrain extends StatefulWidget {
  const _Terrain({
    required this.hauteur,
    required this.etat,
    this.dit = '',
    this.titre = '',
    this.droite = '',
    this.direct = false,
    this.equipes,
    this.boutons = const [],
    this.adresse = '',
    this.quand,
    this.bas = const [],
    this.surTouche,
    this.surJoueur,
    super.key,
  });

  final double hauteur;
  final PelouseEtat etat;
  final String dit;
  final String titre;
  final String droite;
  final bool direct;
  final Widget? equipes;
  final List<_Bouton> boutons;

  /// Où, et l'heure du rendez-vous juste dessous.
  final String adresse;
  final String? quand;
  final List<Widget> bas;
  final VoidCallback? surTouche;

  /// Deux touchers de suite sur un joueur : sa participation au match.
  final ValueChanged<String>? surJoueur;

  @override
  State<_Terrain> createState() => _TerrainState();
}

class _TerrainState extends State<_Terrain> {
  final _pelouse = PelouseControleur();
  final _cleAdresse = GlobalKey();
  Rect _zone = Rect.zero;
  double _haut = 0;

  /// Le dernier joueur touché, où et quand.
  (String, Offset, DateTime)? _vise;

  void _mesure(Rect zone, Size bloc) {
    if (!mounted || (zone == _zone && bloc.height == _haut)) return;
    setState(() {
      _zone = zone;
      _haut = bloc.height;
    });
  }

  @override
  void initState() {
    super.initState();
    DepartNuit.de(context)
      ?..motsPeints = _pelouse.date
      ..fige = _pelouse.fige;
  }

  /// Le milieu du cercle, à l'écran.
  Offset get milieu =>
      (context.findRenderObject()! as RenderBox).localToGlobal(_zone.center);

  /// Un toucher affiche le prénom tout de suite ; un deuxième, juste après et
  /// sur le même joueur, ouvre sa fiche même s'il a bougé. On tolère aussi
  /// le gazon à son ancienne place, sans confondre deux joueurs voisins.
  void _touche(Offset p) {
    final maintenant = DateTime.now();
    final qui = _pelouse.joueur(p);
    if (_vise case (final avant, final la, final quand)
        when maintenant.difference(quand) < const Duration(milliseconds: 550) &&
            (qui == avant || (qui == null && (p - la).distance < 40))) {
      _vise = null;
      widget.surJoueur?.call(avant);
      return;
    }
    _vise = qui == null ? null : (qui, p, maintenant);
    if (!_pelouse.touche(p)) widget.surTouche?.call();
  }

  /// L'adresse se touche sur la hauteur d'un doigt, plus que sa ligne.
  bool _surLAdresse(Offset p) {
    final lieu = _cleAdresse.currentContext?.findRenderObject();
    if (lieu is! RenderBox) return false;
    final y = lieu.globalToLocal(p).dy;
    return y > -_doigt && y < lieu.size.height + _doigt;
  }

  @override
  Widget build(BuildContext context) {
    final adresse = widget.adresse;
    final quand = widget.quand;
    final bas = [
      if (adresse.isNotEmpty || quand != null)
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (adresse.isNotEmpty) _Adresse(adresse, key: _cleAdresse),
              if (quand != null)
                Padding(
                  padding: EdgeInsets.only(left: adresse.isEmpty ? 0 : 26),
                  child: MorceauNuit(
                    PieceNuit.adresse,
                    rang: 1,
                    child: Text(quand, style: _lieu),
                  ),
                ),
            ],
          ),
        ),
      ...widget.bas,
    ];
    final bloc = Etire(
      etire: 2,
      minEtire: 150,
      surZone: _mesure,
      children: [
        if (widget.titre.isEmpty)
          const SizedBox.shrink()
        else
          AnimatedContainer(
            duration: NuitMouvement.dureeDe(
              context,
              const Duration(milliseconds: 300),
            ),
            color: widget.direct ? NuitCouleurs.rouge : const Color(0xFF0F4526),
            padding: const EdgeInsets.symmetric(
              horizontal: NuitMesures.marge,
              vertical: 7,
            ),
            child: MorceauNuit(
              PieceNuit.reste,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      widget.titre,
                      style:
                          NuitTexte.petit.enDemi.copyWith(color: Colors.white),
                    ),
                  ),
                  if (widget.droite.isNotEmpty)
                    Text(
                      widget.droite,
                      style: NuitTexte.petit.copyWith(color: Colors.white),
                    ),
                ],
              ),
            ),
          ),
        if (widget.equipes == null)
          const SizedBox.shrink()
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(
              NuitMesures.marge,
              9,
              NuitMesures.marge,
              0,
            ),
            child: MorceauNuit(PieceNuit.reste, child: widget.equipes!),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Semantics(
            label: widget.dit,
            child: MorceauNuit(
              PieceNuit.reste,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (final (i, b) in widget.boutons.indexed)
                    Align(
                      key: ValueKey(b.nom),
                      alignment: const [
                        Alignment.topLeft,
                        Alignment.topRight,
                        Alignment.bottomLeft,
                        Alignment.bottomRight,
                      ][i],
                      child: _BoutonRond(b),
                    ),
                ],
              ),
            ),
          ),
        ),
        NuitHauteur(
          child: bas.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(
                    NuitMesures.marge,
                    0,
                    NuitMesures.marge,
                    NuitMesures.marge,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: bas,
                  ),
                ),
        ),
      ],
    );

    return MorceauNuit(
      PieceNuit.bulle,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
        child: ColoredBox(
          color: const Color(0xFF277539),
          child: Stack(
            // Le bloc prend toute la hauteur offerte.
            fit: StackFit.passthrough,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: _haut > widget.hauteur ? _haut : widget.hauteur,
                child: ExcludeSemantics(
                  child: Pelouse(
                    etat: widget.etat,
                    zone: _zone,
                    hauteur: _haut > widget.hauteur ? _haut : widget.hauteur,
                    controleur: _pelouse,
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) {
                  if (_surLAdresse(d.globalPosition)) {
                    showMatchAddressSheet(context, adresse);
                  } else {
                    _touche(d.localPosition);
                  }
                },
                excludeFromSemantics: true,
                child: bloc,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoutonRond extends StatefulWidget {
  const _BoutonRond(this.bouton);

  final _Bouton bouton;

  @override
  State<_BoutonRond> createState() => _BoutonRondState();
}

class _BoutonRondState extends State<_BoutonRond>
    with SingleTickerProviderStateMixin {
  late final _onde = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _regle();
  }

  @override
  void didUpdateWidget(_BoutonRond old) {
    super.didUpdateWidget(old);
    _regle();
  }

  void _regle() {
    final bat = widget.bouton.bat && !NuitMouvement.calme(context);
    if (bat && !_onde.isAnimating) {
      _onde.repeat();
    } else if (!bat && _onde.isAnimating) {
      _onde.reset();
    }
  }

  @override
  void dispose() {
    _onde.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bouton;
    return Semantics(
      container: true,
      button: true,
      label: b.nom,
      child: NuitAppui(
        onTap: b.surTouche,
        echelle: .9,
        child: ExcludeSemantics(
          child: SizedBox(
            width: 72,
            height: 64,
            child: Column(
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.none,
                    children: [
                      if (b.bat)
                        AnimatedBuilder(
                          animation: _onde,
                          builder: (context, _) {
                            final v = const Cubic(.2, .6, .3, 1)
                                .transform(_onde.value);
                            return Transform.scale(
                              scale: 1 + .45 * v,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(
                                      alpha:
                                          _onde.isAnimating ? .9 * (1 - v) : 0,
                                    ),
                                    width: 3,
                                    strokeAlign: BorderSide.strokeAlignOutside,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          color:
                              b.rouge ? NuitCouleurs.rouge : NuitCouleurs.sol,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(b.icone, size: 25, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 1),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      b.nom,
                      maxLines: 1,
                      style:
                          NuitTexte.petit.enDemi.copyWith(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Un message n'est pas un bouton : il est dans le vert.
class _Creux extends StatelessWidget {
  const _Creux({
    required this.icone,
    required this.texte,
    this.petit = false,
    this.reponse = false,
    super.key,
  });

  final IconData icone;
  final String texte;
  final bool petit;

  /// À la place de Présent et Absent : il est aussi en bas de la fiche.
  final bool reponse;

  @override
  Widget build(BuildContext context) {
    final creux = Container(
      constraints: BoxConstraints(minHeight: petit ? 0 : 48),
      padding: petit
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
          : const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
      decoration: BoxDecoration(
        color: NuitCouleurs.creux,
        borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
      ),
      child: Row(
        children: [
          Icon(
            icone,
            size: 24,
            color: petit ? NuitCouleurs.ambre : Colors.white,
          ),
          SizedBox(width: petit ? 7 : 9),
          Expanded(
            child: Text(
              texte,
              style: petit
                  ? NuitTexte.petit.copyWith(color: Colors.white)
                  : _blanc,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: reponse
          ? MorceauNuit(
              PieceNuit.reponse,
              rang: 2,
              couleur: NuitCouleurs.creux,
              child: creux,
            )
          : creux,
    );
  }
}

/// Ce qui se touche en plus au-dessus et en dessous d'une ligne fine.
const _doigt = 12.0;

class _Adresse extends StatelessWidget {
  const _Adresse(this.adresse, {this.petit = false, super.key});

  final String adresse;
  final bool petit;

  @override
  Widget build(BuildContext context) {
    final style = petit ? NuitTexte.petit.enGris : _lieu;
    // Celle du prochain match est aussi dans la fenêtre de sa fiche.
    Widget passe(PieceNuit piece, Widget child) =>
        petit ? child : MorceauNuit(piece, child: child);
    return Semantics(
      button: true,
      hint: 'Ouvrir l’itinéraire',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showMatchAddressSheet(context, adresse),
        child: Padding(
          padding: petit
              ? const EdgeInsets.only(top: 4, bottom: 3)
              : EdgeInsets.zero,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              passe(
                PieceNuit.epingle,
                Icon(
                  NuitIcones.locationOn,
                  size: petit ? 17 : 21,
                  color: style.color,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final (texte, s) = _tenir(context, c.maxWidth, style);
                    return passe(
                      PieceNuit.adresse,
                      Text(texte, semanticsLabel: adresse, style: s),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Trois lignes au plus : trop longue, elle se resserre un peu, puis finit par
  /// « … » entre deux mots. La toucher la montre entière.
  (String, TextStyle) _tenir(BuildContext context, double place, TextStyle s) {
    // Texte agrandi : toutes ses lignes.
    if (MediaQuery.textScalerOf(context).scale(1) > 1) return (adresse, s);
    bool tient(String texte, TextStyle style) {
      final p = TextPainter(
        text: TextSpan(text: texte, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 3,
      )..layout(maxWidth: place);
      final oui = !p.didExceedMaxLines;
      p.dispose();
      return oui;
    }

    if (tient(adresse, s)) return (adresse, s);
    final serre = s.copyWith(
      fontSize: 15,
      height: s.fontSize! * s.height! / 15,
    );
    if (tient(adresse, serre)) return (adresse, serre);
    final mots = adresse.split(' ');
    var court = adresse;
    while (mots.length > 1 && !tient(court, serre)) {
      mots.removeLast();
      court = '${mots.join(' ').replaceFirst(RegExp(r'[\s,;–-]+$'), '')}…';
    }
    return (court, serre);
  }
}

/// Sa ligne se touche sur la hauteur d'un doigt, sans prendre plus de place.
class _ToucheLarge extends SingleChildRenderObjectWidget {
  const _ToucheLarge({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderToucheLarge();
}

class _RenderToucheLarge extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final y = position.dy;
    if (y <= -_doigt || y >= size.height + _doigt) return false;
    return super.hitTest(
      result,
      position: Offset(position.dx, y.clamp(0, size.height - 1)),
    );
  }
}

/// La largeur d'un texte écrit sur une ligne.
double _largeur(BuildContext context, String texte, TextStyle style) {
  final p = TextPainter(
    text: TextSpan(text: texte, style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final l = p.width;
  p.dispose();
  return l;
}

/// Les deux équipes côte à côte, et ce qui les sépare. En grand sur une ligne si
/// les noms tiennent, sinon à la taille du texte, sur trois lignes au plus, sans
/// jamais couper un mot.
class _Equipes extends StatelessWidget {
  const _Equipes({
    required this.aGauche,
    required this.aDroite,
    required this.milieu,
    required this.largeurMilieu,
    this.grand = false,
    this.ecussonAGauche,
  });

  final String aGauche;
  final String aDroite;
  final Widget milieu;
  final double largeurMilieu;
  final bool grand;

  /// Où est notre club, pour poser son écusson. Null : sans écusson.
  final bool? ecussonAGauche;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: ClubRules.revision,
        builder: (context, _, __) => LayoutBuilder(builder: _pose),
      );

  Widget _pose(BuildContext context, BoxConstraints c) {
    final (ecart, ligne) = grand ? (10.0, 1.14) : (12.0, 1.17);
    final style =
        NuitTexte.texte.enDemi.copyWith(color: Colors.white, height: ligne);
    final mesures = <(String, double), double>{};
    double largeur(String t, double taille) => mesures[(t, taille)] ??=
        _largeur(context, t, style.copyWith(fontSize: taille)) + 1;
    final ecusson = ecussonAGauche != null && ClubRules.showCrestInFixtures;
    final eg = ecusson && ecussonAGauche! ? 35.0 : 0.0;
    final ed = ecusson && !ecussonAGauche! ? 35.0 : 0.0;
    final libre = c.maxWidth - 2 * ecart - largeurMilieu;

    Widget equipe(String lignes, double taille, {required bool droite}) => Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment:
              droite ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: [
            if (ecusson && ecussonAGauche != droite) ...[
              ExcludeSemantics(
                child: Image(
                  image: ClubIdentity.crestImage,
                  width: 28,
                  height: 28,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: Text(
                lignes,
                semanticsLabel: droite ? aDroite : aGauche,
                textAlign: droite ? TextAlign.right : TextAlign.left,
                style: style.copyWith(fontSize: taille),
              ),
            ),
          ],
        );
    // [gauche] : la largeur de la première équipe ; null, chacune la sienne.
    Widget rangee(double taille, String a, String b, [double? gauche]) {
      final premiere = equipe(a, taille, droite: false);
      final seconde = equipe(b, taille, droite: true);
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (gauche == null)
            premiere
          else
            SizedBox(width: gauche, child: premiere),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: ecart),
            child: DefaultTextStyle.merge(
              style: style.copyWith(fontSize: taille),
              child: milieu,
            ),
          ),
          if (gauche == null) seconde else Expanded(child: seconde),
        ],
      );
    }

    // Un nom court garde sa largeur ; deux noms longs se partagent la place
    // selon leur longueur.
    double part(double taille) {
      final a = largeur(aGauche, taille);
      final b = largeur(aDroite, taille);
      return b + ed <= libre / 2
          ? libre - b - ed
          : a + eg <= libre / 2
              ? a + eg
              : eg + (libre - eg - ed) * (a / (a + b)).clamp(.36, .64);
    }

    for (final (lignes, tailles) in [
      (1, [if (grand) 24.0, 18.0]),
      (2, [18.0]),
      (3, [18.0, 15.0]),
    ]) {
      for (final t in tailles) {
        if (lignes == 1) {
          final a = largeur(aGauche, t) + eg;
          final b = largeur(aDroite, t) + ed;
          if (a + b > libre) continue;
          final auCentre = a <= libre / 2 && b <= libre / 2;
          return rangee(t, aGauche, aDroite, auCentre ? libre / 2 : null);
        }
        // Ce qui les sépare reste au milieu tant que c'est possible.
        for (final gauche in [libre / 2, part(t)]) {
          double l(String texte) => largeur(texte, t);
          final a = _plie(aGauche, gauche - eg, lignes, l);
          final b = _plie(aDroite, libre - gauche - ed, lignes, l);
          if (a != null && b != null) return rangee(t, a, b, gauche);
        }
      }
    }
    // Trois petites lignes ne suffisent pas.
    if (MediaQuery.textScalerOf(context).scale(1) > 1) {
      // Texte agrandi : l'une sous l'autre plutôt qu'un nom coupé.
      final s = style.copyWith(fontSize: 15);
      return Column(
        children: [
          Text(aGauche, textAlign: TextAlign.center, style: s),
          DefaultTextStyle.merge(style: s, child: milieu),
          Text(aDroite, textAlign: TextAlign.center, style: s),
        ],
      );
    }
    final gauche = part(15);
    double l(String texte) => largeur(texte, 15);
    return rangee(
      15,
      _abrege(aGauche, gauche - eg, l),
      _abrege(aDroite, libre - gauche - ed, l),
      gauche,
    );
  }

  /// Une ligne se coupe après une espace ou un trait d'union.
  static List<String> _morceaux(String nom) => [
        for (final m in RegExp(r'[\s-]*[^\s-]+[\s-]*').allMatches(nom)) m[0]!,
      ];

  /// [nom] plié dans [place], en lignes de longueur proche. Null s'il en faut
  /// plus de [lignes], ou si un mot ne tient pas.
  static String? _plie(
    String nom,
    double place,
    int lignes,
    double Function(String) largeur,
  ) {
    final morceaux = _morceaux(nom);
    List<String>? remplit(double place) {
      final faites = <String>[];
      var ligne = '';
      for (final m in morceaux) {
        if (ligne.isNotEmpty && largeur((ligne + m).trimRight()) > place) {
          faites.add(ligne.trimRight());
          ligne = '';
        }
        ligne += m;
      }
      faites.add(ligne.trimRight());
      return faites.any((l) => largeur(l) > place) ? null : faites;
    }

    final large = remplit(place);
    if (large == null || large.length > lignes) return null;
    // La place la plus étroite qui ne demande pas une ligne de plus.
    var pli = large;
    var (petite, grande) = (0.0, place);
    while (grande - petite > .1) {
      final essai = (petite + grande) / 2;
      final l = remplit(essai);
      if (l == null || l.length > large.length) {
        petite = essai;
      } else {
        grande = essai;
        pli = l;
      }
    }
    return pli.join('\n');
  }

  /// En dernier recours, les derniers mots deviennent « … ».
  static String _abrege(
    String nom,
    double place,
    double Function(String) largeur,
  ) {
    final entier = _plie(nom, place, 3, largeur);
    if (entier != null) return entier;
    final mots = _morceaux(nom);
    while (mots.length > 1) {
      mots.removeLast();
      final debut = mots.join().replaceFirst(RegExp(r'[\s-]+$'), '');
      final court = _plie('$debut…', place, 3, largeur);
      if (court != null) return court;
    }
    return nom;
  }
}

/// Le dernier match, en bleu marine.
class _Dernier extends ConsumerWidget {
  const _Dernier({required this.match, required this.passe, this.chute});

  final MatchModel match;
  final bool passe;

  /// D'où tombe son score, s'il vient de quitter la pelouse.
  final Offset? chute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Sans compte rendu, le score du direct terminé.
    final (nous, eux) = match.ownScore == null && match.isLiveSessionFinished
        ? (match.liveOwnScore, match.liveOpponentScore)
        : (match.ownScore, match.opponentScore);
    final connu = nous != null && eux != null;
    final score = !connu
        ? '– –'
        : match.isHome
            ? '$nous – $eux'
            : '$eux – $nous';
    final couleur = !connu
        ? NuitCouleurs.gris
        : match.isInternal
            ? NuitCouleurs.encre
            : nous > eux
                ? NuitCouleurs.gagne
                : nous < eux
                    ? NuitCouleurs.perdu
                    : NuitCouleurs.nul;
    // Vote coupé par le club : le serveur refuserait la voix. Un match passé
    // ajouté par le club n'a pas de vote.
    final vote =
        !passe && ref.watch(clubModuleEnabledProvider(ClubModule.manOfTheMatch))
            ? ref.watch(sportMotmVoteProvider(match.id)).valueOrNull
            : null;
    final peutVoter = vote != null &&
        vote.state == SportMotmVoteState.open &&
        vote.canVote &&
        !vote.hasVoted;
    final adresse = match.address?.trim() ?? '';
    final jour = _jour(match.kickoffAt);
    final autre = match.opponentName ?? 'Adversaire';
    final styleScore = NuitTexte.grand.enFort.copyWith(color: couleur);
    final texteScore = _Chute(
      key: ValueKey(match.id),
      depuis: connu ? chute : null,
      score: score,
      style: styleScore,
    );

    // Sa fiche se prépare pendant qu'on regarde l'accueil : au toucher, la bulle
    // peut monter et devenir sa fenêtre tout de suite.
    final donnees = <ProviderListenable<AsyncValue<Object?>>>[
      if (passe)
        historicalMatchDetailProvider(match.id)
      else ...[
        matchDetailsProvider(match.id),
        if (ref.watch(sportsManagementEnabledProvider)) ...[
          publishedMatchCompositionProvider(match.id),
          matchGoalActionsProvider(match.id),
        ],
      ],
    ];
    for (final d in donnees) {
      ref.listen(d, (_, __) {});
    }
    void ouvre() {
      final prete = donnees.every((d) => ref.read(d).hasValue);
      context.push(
        passe ? '/matches/history/${match.id}' : '/matches/${match.id}',
        extra: prete && !NuitMouvement.calme(context)
            ? DepartNuit.de(context)
            : null,
      );
    }

    final bords = BorderRadius.circular(NuitMesures.rayonBulle);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NuitMesures.espace,
        0,
        NuitMesures.espace,
        NuitMesures.espace,
      ),
      child: MorceauNuit(
        PieceNuit.dernier,
        // Rien n'est coupé à ses bords : le score tombe d'au-dessus.
        child: Material(
          color: NuitTeinte.marine.fond,
          borderRadius: bords,
          child: InkWell(
            borderRadius: bords,
            onTap: ouvre,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: NuitTeinte.marine.bandeau,
                    borderRadius: BorderRadius.only(
                      topLeft: bords.topLeft,
                      topRight: bords.topRight,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: NuitMesures.marge,
                    vertical: 7,
                  ),
                  child: _TeteDernier(
                    date: jour == 'Aujourd’hui'
                        ? jour
                        : '$jour ${nuitJourDeMatch(match.kickoffAt.toClub())}',
                    competition: match.matchType.isEmpty || match.isInternal
                        ? ''
                        : match.calendarTypeLabel,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    NuitMesures.marge,
                    9,
                    NuitMesures.marge,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (match.isInternal) ...[
                        Text(
                          'Match entre nous',
                          textAlign: TextAlign.center,
                          style: NuitTexte.texte.enDemi,
                        ),
                        if (connu) Center(child: texteScore),
                      ] else ...[
                        _Equipes(
                          aGauche: match.isHome ? ClubIdentity.name : autre,
                          aDroite: match.isHome ? autre : ClubIdentity.name,
                          largeurMilieu: _largeur(context, score, styleScore),
                          milieu: texteScore,
                        ),
                        if (!connu)
                          Text(
                            'Résultat en attente',
                            textAlign: TextAlign.center,
                            style: NuitTexte.petit.enGris,
                          ),
                      ],
                      if (adresse.isNotEmpty)
                        _ToucheLarge(child: _Adresse(adresse, petit: true)),
                      NuitHauteur(
                        child: peutVoter
                            ? Padding(
                                padding:
                                    const EdgeInsets.only(top: 8, bottom: 6),
                                child: NuitBouton.rouge(
                                  'Voter pour l’HDM',
                                  onTap: () =>
                                      showMotmVoteSheet(context, match.id),
                                ),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Le score du dernier match. Il tombe de la pelouse, grand et blanc, si son
/// match vient de finir.
class _Chute extends StatelessWidget {
  const _Chute({
    required this.depuis,
    required this.score,
    required this.style,
    super.key,
  });

  final Offset? depuis;
  final String score;
  final TextStyle style;

  /// Au tiers du temps, il lui reste [_large] du chemin.
  static const _tiers = .34;
  static const _large = .62;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: depuis == null ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 950),
        curve: const Cubic(.45, 0, .2, 1),
        builder: (context, v, _) {
          final debut = v < _tiers;
          final part = debut ? v / _tiers : (v - _tiers) / (1 - _tiers);
          return _Tombe(
            depuis: depuis ?? Offset.zero,
            reste: debut ? 1 - (1 - _large) * part : _large * (1 - part),
            echelle: debut ? 3 - .7 * part : 2.3 - 1.3 * part,
            child: MorceauNuit(
              PieceNuit.score,
              child: Text(
                score,
                style: style.copyWith(
                  color: Color.lerp(
                    Colors.white,
                    style.color,
                    ((v - _tiers) / .12).clamp(0, 1),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

/// Peint son enfant sur le chemin de [depuis], un point de l'écran, à sa place.
class _Tombe extends SingleChildRenderObjectWidget {
  const _Tombe({
    required this.depuis,
    required this.reste,
    required this.echelle,
    required super.child,
  });

  final Offset depuis;

  /// La part du chemin qui reste.
  final double reste;
  final double echelle;

  @override
  _RenderTombe createRenderObject(BuildContext context) => _RenderTombe(this);

  @override
  void updateRenderObject(BuildContext context, _RenderTombe renderObject) =>
      renderObject.ou = this;
}

class _RenderTombe extends RenderProxyBox {
  _RenderTombe(this._ou);

  _Tombe _ou;
  set ou(_Tombe v) {
    _ou = v;
    markNeedsPaint();
  }

  AspectNuit get _aspect => _ou.reste == 0
      ? AspectNuit.repos
      : AspectNuit(
          ecart: (_ou.depuis - localToGlobal(size.center(Offset.zero))) *
              _ou.reste,
          echelle: _ou.echelle,
        );

  Matrix4 get _trajet => _aspect.autour(size.center(Offset.zero));

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_ou.reste == 0) return super.paint(context, offset);
    context.pushTransform(needsCompositing, offset, _trajet, super.paint);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_trajet);
}

/// « Dernier match », la date au milieu, la compétition. S'il manque de la
/// place, la date passe dessous.
class _TeteDernier extends StatelessWidget {
  const _TeteDernier({required this.date, required this.competition});

  final String date;
  final String competition;

  @override
  Widget build(BuildContext context) {
    final titre = Text('Dernier match', style: NuitTexte.petit.enDemi);
    final quand = Text(date, style: NuitTexte.petit.enGris);
    final type = Text(
      competition,
      style: NuitTexte.petit,
      textAlign: TextAlign.right,
    );
    return LayoutBuilder(
      builder: (context, c) {
        double l(String t) => _largeur(context, t, NuitTexte.petit.enDemi);
        final cote = [l('Dernier match'), l(competition)]
            .reduce((a, b) => a > b ? a : b);
        if (2 * cote + l(date) + 8 <= c.maxWidth) {
          return Row(
            children: [
              Expanded(child: titre),
              quand,
              Expanded(child: type),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              children: [titre, if (competition.isNotEmpty) type],
            ),
            Text(
              date,
              textAlign: TextAlign.center,
              style: NuitTexte.petit.enGris,
            ),
          ],
        );
      },
    );
  }
}
