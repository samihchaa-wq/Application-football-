part of 'accueil_nuit.dart';

final _blanc = NuitTexte.texte.copyWith(color: Colors.white);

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

  @override
  State<_Terrain> createState() => _TerrainState();
}

class _TerrainState extends State<_Terrain> {
  final _pelouse = PelouseControleur();
  final _lieu = GlobalKey();
  Rect _zone = Rect.zero;
  double _haut = 0;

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

  /// L'adresse se touche sur la hauteur d'un doigt, plus que sa ligne.
  bool _surLAdresse(Offset p) {
    final lieu = _lieu.currentContext?.findRenderObject();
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
              if (adresse.isNotEmpty) _Adresse(adresse, key: _lieu),
              if (quand != null)
                Padding(
                  padding: EdgeInsets.only(left: adresse.isEmpty ? 0 : 26),
                  child: MorceauNuit(
                    PieceNuit.adresse,
                    rang: 1,
                    child: Text(quand, style: _blanc),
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
                  } else if (!_pelouse.touche(d.localPosition)) {
                    widget.surTouche?.call();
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
    final style = petit ? NuitTexte.petit.enGris : _blanc;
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
                child: passe(PieceNuit.adresse, Text(adresse, style: style)),
              ),
            ],
          ),
        ),
      ),
    );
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

/// Les deux équipes, et ce qui les sépare. En grand sur une ligne si les noms
/// tiennent, sinon plus petit, sur plusieurs lignes, sans jamais couper un mot.
class _Equipes extends StatelessWidget {
  const _Equipes({
    required this.aGauche,
    required this.aDroite,
    required this.milieu,
    this.grand = false,
    this.ecussonAGauche,
    this.largeurMilieu = 14,
  });

  final String aGauche;
  final String aDroite;
  final Widget milieu;
  final double largeurMilieu;
  final bool grand;

  /// Où est notre club, pour poser son écusson. Null : sans écusson.
  final bool? ecussonAGauche;

  static const _ecart = 10.0;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: ClubRules.revision,
        builder: (context, _, __) => LayoutBuilder(builder: _pose),
      );

  Widget _pose(BuildContext context, BoxConstraints c) {
    final echelle = MediaQuery.textScalerOf(context);
    final style = NuitTexte.texte.enDemi.copyWith(color: Colors.white);
    double largeur(String t, double taille) =>
        (TextPainter(
          text: TextSpan(text: t, style: style.copyWith(fontSize: taille)),
          textDirection: TextDirection.ltr,
          textScaler: echelle,
          maxLines: 1,
        )..layout())
            .width +
        1;
    final ecusson = ecussonAGauche != null && ClubRules.showCrestInFixtures;
    final eg = ecusson && ecussonAGauche! ? 35.0 : 0.0;
    final ed = ecusson && !ecussonAGauche! ? 35.0 : 0.0;
    final libre = c.maxWidth - 2 * _ecart - echelle.scale(largeurMilieu);

    double? taille;
    for (final t in grand ? [24.0, 18.0] : [18.0]) {
      if (largeur(aGauche, t) + eg + largeur(aDroite, t) + ed <= libre) {
        taille = t;
        break;
      }
    }
    final uneLigne = taille != null;
    var gauche = libre / 2;
    var tient = uneLigne;
    if (!uneLigne) {
      // Le mot le plus long doit tenir ; deux noms longs se partagent la
      // place selon leur longueur.
      double mot(String n, double t) => n
          .split(RegExp(r'\s+'))
          .map((m) => largeur(m, t))
          .reduce((a, b) => a > b ? a : b);
      for (final t in [18.0, 15.0]) {
        taille = t;
        final a = largeur(aGauche, t) + eg;
        final b = largeur(aDroite, t) + ed;
        final ma = mot(aGauche, t) + eg;
        final mb = mot(aDroite, t) + ed;
        gauche = b <= libre / 2
            ? libre - b
            : a <= libre / 2
                ? a
                : libre * (a / (a + b)).clamp(.36, .64);
        if (ma + mb <= libre) {
          gauche = gauche.clamp(ma, libre - mb);
          tient = true;
          break;
        }
      }
    }
    final s = style.copyWith(fontSize: taille, height: 1.14);
    if (!tient) {
      // Texte très agrandi : l'une sous l'autre plutôt qu'un mot coupé.
      return Column(
        children: [
          Text(aGauche, textAlign: TextAlign.center, style: s),
          DefaultTextStyle.merge(style: s, child: milieu),
          Text(aDroite, textAlign: TextAlign.center, style: s),
        ],
      );
    }
    Widget equipe(String nom, {required bool droite, required bool notre}) {
      final lignes = uneLigne
          ? nom
          : CalendarTeamName.balancedLines(
              nom,
              (l) => largeur(l, taille!),
              (droite ? libre - gauche - ed : gauche - eg),
              lineLimit: 5,
            ).join('\n');
      final texte = Flexible(
        child: Text(
          lignes,
          textAlign: droite ? TextAlign.right : TextAlign.left,
          style: s,
        ),
      );
      final blason = ExcludeSemantics(
        child: Image(
          image: ClubIdentity.crestImage,
          width: 28,
          height: 28,
          fit: BoxFit.contain,
        ),
      );
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment:
            droite ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (notre && ecusson && !droite) ...[
            blason,
            const SizedBox(width: 7),
          ],
          texte,
          if (notre && ecusson && droite) ...[
            const SizedBox(width: 7),
            blason,
          ],
        ],
      );
    }

    final a = equipe(aGauche, droite: false, notre: ecussonAGauche == true);
    final b = equipe(aDroite, droite: true, notre: ecussonAGauche == false);
    final entre = DefaultTextStyle.merge(style: s, child: milieu);
    // Le milieu est au centre dès que c'est possible.
    final auCentre = uneLigne &&
        largeur(aGauche, taille!) + eg <= libre / 2 &&
        largeur(aDroite, taille) + ed <= libre / 2;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (auCentre)
          Expanded(child: a)
        else if (uneLigne)
          a
        else
          SizedBox(width: gauche, child: a),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _ecart),
          child: entre,
        ),
        if (auCentre || !uneLigne) Expanded(child: b) else b,
      ],
    );
  }
}

/// Le dernier match, en bleu marine.
class _Dernier extends ConsumerWidget {
  const _Dernier({required this.match, required this.passe});

  final MatchModel match;
  final bool passe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nous = match.ownScore;
    final eux = match.opponentScore;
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
    final texteScore = MorceauNuit(
      PieceNuit.score,
      child: Text(
        score,
        style: NuitTexte.grand.enFort.copyWith(color: couleur),
      ),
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NuitMesures.espace,
        0,
        NuitMesures.espace,
        NuitMesures.espace,
      ),
      child: MorceauNuit(
        PieceNuit.dernier,
        child: Material(
          color: NuitTeinte.marine.fond,
          borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: ouvre,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  color: NuitTeinte.marine.bandeau,
                  padding: const EdgeInsets.symmetric(
                    horizontal: NuitMesures.marge,
                    vertical: 7,
                  ),
                  child: _TeteDernier(
                    date: jour == 'Aujourd’hui'
                        ? jour
                        : '$jour ${nuitJourEnMots(match.kickoffAt.toClub())}',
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
                      ] else
                        _Equipes(
                          aGauche: match.isHome ? ClubIdentity.name : autre,
                          aDroite: match.isHome ? autre : ClubIdentity.name,
                          largeurMilieu: 56,
                          milieu: texteScore,
                        ),
                      if (adresse.isNotEmpty)
                        _ToucheLarge(child: _Adresse(adresse, petit: true)),
                      if (peutVoter)
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 6),
                          child: NuitBouton.rouge(
                            'Voter pour l’HDM',
                            onTap: () => showMotmVoteSheet(context, match.id),
                          ),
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
        double l(String t) => (TextPainter(
              text: TextSpan(text: t, style: NuitTexte.petit.enDemi),
              textDirection: TextDirection.ltr,
              textScaler: MediaQuery.textScalerOf(context),
            )..layout())
                .width;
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
