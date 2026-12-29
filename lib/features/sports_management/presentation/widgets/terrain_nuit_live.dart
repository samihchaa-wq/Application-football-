part of 'terrain_nuit.dart';

/// Ce qui s'ajoute autour des joueurs pendant un match.
class ReperesLive {
  const ReperesLive({
    this.passages = const {},
    this.attente = const {},
    this.couleurs = const {},
    this.minutes = const {},
    this.seuls = false,
    this.surAttente,
  });

  /// Le repère « passage.série » de chacun, et sa couleur.
  final Map<String, (String, Color)> passages;

  /// Ceux d'un changement pas encore validé.
  final Set<String> attente;

  /// Le prénom des prochains à sortir.
  final Map<String, Color> couleurs;

  /// Le temps passé sur le terrain.
  final Map<String, String> minutes;

  /// Les prénoms seuls, sans les photos.
  final bool seuls;

  /// Un joueur en attente est touché.
  final VoidCallback? surAttente;

  Iterable<String> _dit(MatchCompositionEntry e) sync* {
    final id = e.participantId;
    if (minutes[id] case final m?) yield '$m sur le terrain';
    if (passages[id] case final p?) yield 'repère ${p.$1}';
    if (attente.contains(id)) yield 'changement en attente';
  }
}

/// Le passage sur le banc : un chiffre blanc, cerné de la couleur de sa série.
class PassageNuit extends StatelessWidget {
  const PassageNuit(this.texte, this.couleur, {super.key});

  final String texte;
  final Color couleur;

  static Size taille(TextScaler echelle) {
    final k = math.max(1, echelle.scale(15) / 15);
    return Size(28.0 * k, 20.0 * k);
  }

  @override
  Widget build(BuildContext context) {
    final t = taille(MediaQuery.textScalerOf(context));
    return Container(
      constraints: BoxConstraints(minWidth: t.width, minHeight: t.height),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: NuitCouleurs.sol,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: couleur, width: 2),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          texte,
          softWrap: false,
          style:
              NuitTexte.petit.enDemi.copyWith(height: 1, color: Colors.white),
        ),
      ),
    );
  }
}

extension on TerrainNuit {
  /// Un joueur sans sa photo : son nom, posé sur son poste.
  Widget _nomSeul(
    BuildContext context,
    int i,
    NomTerrain n,
    bool choisi,
    bool vise,
    Duration duree,
  ) {
    final e = equipe.onze[i]!;
    final poste = equipe.places[i].label;
    // Assez grand pour le doigt, sans changer le dessin.
    final zone = Rect.fromCenter(
      center: n.place.center,
      width: math.max(n.place.width, 44),
      height: math.max(n.place.height, 44),
    );
    return AnimatedPositioned(
      key: ValueKey('joueur-${e.participantId}'),
      duration: duree,
      curve: _Vols.courbe,
      left: zone.left,
      top: zone.top,
      width: zone.width,
      height: zone.height,
      child: _cible(
        context,
        equipe.places[i],
        _CaseVolante(
          choix: choix,
          entree: e,
          lieu: 'terrain',
          taille: 24,
          seul: true,
          petit: petit,
          child: _Deplacable(
            entree: equipe.modifiable && !equipe._attend(e) ? e : null,
            choix: choix,
            taille: 24,
            seul: true,
            petit: petit,
            child: Semantics(
              container: true,
              button: _toucher(i) != null,
              selected: choisi,
              label: [
                e.displayName.trim(),
                if (poste.isNotEmpty) poste,
                ...?equipe.live?._dit(e),
              ].join(', '),
              onTap: _toucher(i),
              child: ExcludeSemantics(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toucher(i),
                  child: Center(
                    child: SizedBox(
                      width: n.place.width,
                      height: n.place.height,
                      child: _TourDuNom(
                        plein: vise && !choisi && !equipe._attend(e),
                        attente: equipe._attend(e),
                        child: NomSurPelouse(
                          e.displayName.trim(),
                          deux: n.surDeuxLignes,
                          choisi: choisi,
                          seul: true,
                          petit: petit,
                          minutes: equipe.live?.minutes[e.participantId],
                          couleur: equipe.live?.couleurs[e.participantId],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Le tour blanc d'un nom sans photo : plein quand on peut y aller, en
/// pointillés tant que le changement n'est pas validé.
class _TourDuNom extends StatelessWidget {
  const _TourDuNom({
    required this.plein,
    required this.attente,
    required this.child,
    this.rayon = 10,
    this.dehors = 2,
  });

  final double rayon;
  final double dehors;
  final bool plein;
  final bool attente;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: plein || attente
            ? _TourPeint(pointille: attente, rayon: rayon, dehors: dehors)
            : null,
        child: child,
      );
}

class _TourPeint extends CustomPainter {
  const _TourPeint({
    required this.pointille,
    required this.rayon,
    required this.dehors,
  });

  final double rayon;
  final double dehors;
  final bool pointille;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final r = RRect.fromRectAndRadius(
      (Offset.zero & size).inflate(pointille ? dehors : 1),
      Radius.circular(rayon),
    );
    if (!pointille) return canvas.drawRRect(r, p);
    for (final m in (Path()..addRRect(r)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_TourPeint old) => old.pointille != pointille;
}

/// Assez large pour le mot le plus long du banc : aucun prénom n'est coupé.
double largeurBancNuit(
  BuildContext context,
  Iterable<MatchCompositionEntry> joueurs,
) {
  var large = 0.0;
  for (final e in joueurs) {
    for (final mot in e.displayName.trim().split(RegExp(r'(?<=[\s-])'))) {
      final p = TextPainter(
        text: TextSpan(text: mot.trim(), style: NuitTexte.texte),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      large = math.max(large, p.width);
      p.dispose();
    }
  }
  return (large.ceilToDouble() + 22).clamp(88, 116);
}

/// Le banc à gauche, le terrain à droite. Le terrain reste à l'écran quand on
/// fait défiler un banc plus long que lui.
class JeuNuit extends StatelessWidget {
  const JeuNuit({
    required this.equipe,
    this.choix,
    this.pied,
    this.sansBanc = false,
    this.dehors = const EdgeInsets.fromLTRB(
      NuitMesures.espace,
      0,
      NuitMesures.espace,
      NuitMesures.espace,
    ),
    super.key,
  });

  final EquipeNuit equipe;
  final ChoixNuit? choix;

  /// Les boutons au bas du banc.
  final List<Widget>? pied;

  /// Aucun remplaçant : le terrain garde sa taille, seul au milieu.
  final bool sansBanc;
  final EdgeInsets dehors;

  static const _ecart = 8.0;

  @override
  Widget build(BuildContext context) {
    return PanDroit(child: Builder(builder: _jeu));
  }

  Widget _jeu(BuildContext context) {
    final terrain = TerrainNuit(equipe: equipe, choix: choix, petit: true);
    if (boutonsDessous(context)) {
      // Texte très agrandi : le banc passe sous le terrain.
      return Padding(
        padding: dehors,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: _ecart,
          children: [
            terrain,
            if (!sansBanc)
              _BancGauche(
                equipe: equipe,
                choix: choix,
                pied: pied,
                large: true,
              ),
          ],
        ),
      );
    }
    final place = PanDroit.hauteur(context);
    final gauche = largeurBancNuit(
      context,
      [...equipe.onze.values, ...equipe.banc],
    );
    return Padding(
      padding: dehors,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: place == null
                ? 620
                : gauche + _ecart + place * TerrainNuit.forme,
          ),
          child: LayoutBuilder(
            builder: (context, c) {
              final largeur = c.maxWidth - gauche - _ecart;
              if (sansBanc) return SizedBox(width: largeur, child: terrain);
              final haut = largeur / TerrainNuit.forme;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Padding(
                    padding: EdgeInsets.only(right: c.maxWidth - gauche),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: haut),
                      child: _BancGauche(
                        equipe: equipe,
                        choix: choix,
                        pied: pied,
                        haut: haut,
                      ),
                    ),
                  ),
                  Positioned(
                    left: gauche + _ecart,
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: _ResteALEcran(haut: haut, child: terrain),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Descend avec l'écran, sans jamais dépasser le bas de sa place.
class _ResteALEcran extends StatelessWidget {
  const _ResteALEcran({required this.haut, required this.child});

  final double haut;
  final Widget child;

  @override
  Widget build(BuildContext context) => Flow(
        clipBehavior: Clip.none,
        delegate: _Colle(context, Scrollable.maybeOf(context), haut),
        children: [child],
      );
}

class _Colle extends FlowDelegate {
  _Colle(this.contexte, this.page, this.haut) : super(repaint: page?.position);

  final BuildContext contexte;
  final ScrollableState? page;
  final double haut;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints c) =>
      BoxConstraints.tightFor(width: c.maxWidth, height: haut);

  @override
  void paintChildren(FlowPaintingContext context) {
    var y = 0.0;
    final libre = context.size.height - haut;
    final vue = page?.context.findRenderObject();
    final moi = contexte.findRenderObject();
    if (libre > 1 && vue is RenderBox && moi is RenderBox && moi.attached) {
      y = (-moi.localToGlobal(Offset.zero, ancestor: vue).dy).clamp(0.0, libre);
    }
    context.paintChild(0, transform: Matrix4.translationValues(0, y, 0));
  }

  @override
  bool shouldRepaint(_Colle old) => old.haut != haut || old.page != page;

  @override
  bool shouldRelayout(_Colle old) => old.haut != haut;
}

class _BancGauche extends StatelessWidget {
  const _BancGauche({
    required this.equipe,
    required this.choix,
    required this.pied,
    this.haut = 0,
    this.large = false,
  });

  final EquipeNuit equipe;
  final ChoixNuit? choix;
  final List<Widget>? pied;
  final double haut;

  /// Sous le terrain, sur toute la largeur.
  final bool large;

  @override
  Widget build(BuildContext context) => choix == null
      ? _bulle(context)
      : ListenableBuilder(
          listenable: choix!,
          builder: (context, _) => _bulle(context),
        );

  Widget _bulle(BuildContext context) {
    final choix = this.choix;
    final duTerrain = choix?.joueur != null &&
        equipe.placeDe(choix!.joueur!.participantId) != null;
    final seuls = equipe.live?.seuls ?? false;
    final cases = [for (final e in equipe.banc) _case(context, e, duTerrain)];
    final joueurs = cases.isEmpty
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Personne',
              textAlign: TextAlign.center,
              style: NuitTexte.texte.enGris,
            ),
          )
        : Padding(
            padding: EdgeInsets.fromLTRB(5, seuls ? 6 : 5, 5, 6),
            child: large
                ? GrilleNuit(
                    colonnes: 4,
                    min: 68,
                    ecart: seuls ? 5 : 0,
                    cases: cases,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: seuls ? 5 : 0,
                    children: cases,
                  ),
          );
    final boutons = pied == null
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            child: large
                ? Row(
                    spacing: 8,
                    children: [for (final b in pied!) Expanded(child: b)],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 6,
                    children: pied!,
                  ),
          );
    final bulle = AnimatedContainer(
      duration: NuitMouvement.dureeDe(
        context,
        const Duration(milliseconds: 200),
      ),
      constraints: BoxConstraints(minHeight: haut),
      decoration: BoxDecoration(
        color: NuitTeinte.ardoise.fond,
        borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
        boxShadow: [
          BoxShadow(
            color: Colors.white.withValues(alpha: duTerrain ? 1 : 0),
            spreadRadius: duTerrain ? 3 : 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: NuitTeinte.ardoise.bandeau,
                  constraints: const BoxConstraints(minHeight: 36),
                  alignment: Alignment.center,
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Banc ${equipe.banc.length}',
                      textAlign: TextAlign.center,
                      style: NuitTexte.texte.enDemi,
                    ),
                  ),
                ),
                joueurs,
              ],
            ),
            if (boutons != null) boutons,
          ],
        ),
      ),
    );
    if (!equipe.modifiable) return bulle;
    void vide() =>
        equipe.surBanc == null ? choix!.annule() : choix!.toucheBanc(equipe);
    return DragTarget<MatchCompositionEntry>(
      onWillAcceptWithDetails: (d) =>
          equipe.surBanc != null &&
          equipe.placeDe(d.data.participantId) != null,
      onAcceptWithDetails: (d) => choix!.auBanc(equipe, d.data),
      builder: (context, _, __) => GestureDetector(
        excludeFromSemantics: true,
        onTap: vide,
        child: bulle,
      ),
    );
  }

  Widget _case(BuildContext context, MatchCompositionEntry e, bool vise) {
    final live = equipe.live;
    final id = e.participantId;
    final seul = live?.seuls ?? false;
    final attend = equipe._attend(e);
    final choisi = choix?.place == null && choix?.joueur?.participantId == id;
    final nom = e.displayName.trim();
    final passage = live?.passages[id];
    final Widget dessin;
    if (seul) {
      dessin = _TourDuNom(
        plein: false,
        attente: attend,
        rayon: 14,
        dehors: -1,
        child: AnimatedContainer(
          duration: NuitMouvement.dureeDe(
            context,
            const Duration(milliseconds: 150),
          ),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: BoxDecoration(
            color: choisi
                ? NuitCouleurs.rouge
                : equipe.modifiable || passage == null
                    ? NuitCouleurs.sol
                    : null,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [
              Text(
                nom,
                textAlign: TextAlign.center,
                style: NuitTexte.texte.copyWith(height: 19 / 18),
              ),
              if (passage != null) PassageNuit(passage.$1, passage.$2),
            ],
          ),
        ),
      );
    } else {
      dessin = AnimatedContainer(
        duration: NuitMouvement.dureeDe(
          context,
          const Duration(milliseconds: 150),
        ),
        // La couronne de l'Homme du match dépasse au-dessus de sa photo.
        padding: EdgeInsets.only(top: e.isMotm ? 15 : 7, bottom: 4),
        decoration: BoxDecoration(
          color: choisi ? NuitCouleurs.rouge : NuitCouleurs.rouge.withAlpha(0),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          spacing: 3,
          children: [
            SizedBox(
              width: double.infinity,
              height: 40,
              child: LayoutBuilder(
                builder: (context, c) {
                  final milieu = c.maxWidth / 2;
                  return Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      PhotoNuit(
                        entree: e,
                        taille: 40,
                        gardien: e.isGoalkeeper,
                        petite: .86,
                        tour: choisi || (vise && !attend),
                        attente: attend,
                      ),
                      ...ReperesNuit.autour(
                        e,
                        Offset(milieu, 20),
                        40,
                        tour: equipe._tour(e),
                      ),
                      if (passage != null)
                        Positioned(
                          left: milieu + 5,
                          top: -6,
                          child: PassageNuit(passage.$1, passage.$2),
                        ),
                    ],
                  );
                },
              ),
            ),
            Text(
              nom,
              textAlign: TextAlign.center,
              style: NuitTexte.texte.copyWith(height: 19 / 18),
            ),
          ],
        ),
      );
    }
    final touche = equipe.modifiable
        ? () => choix!.toucheRemplacant(equipe, e)
        : equipe.surJoueur == null
            ? null
            : () => equipe.surJoueur!(e);
    final caseDuJoueur = _CaseVolante(
      key: ValueKey('banc-$id'),
      choix: choix,
      entree: e,
      lieu: 'banc',
      taille: seul ? 24 : 40,
      seul: seul,
      petit: true,
      child: _Deplacable(
        entree: equipe.modifiable && !attend ? e : null,
        choix: choix,
        taille: seul ? 24 : 40,
        seul: seul,
        petit: true,
        child: Semantics(
          container: true,
          button: touche != null,
          selected: choisi,
          label: [
            nom,
            'banc',
            ...ReperesNuit.dit(e),
            ...?live?._dit(e),
          ].join(', '),
          child: touche == null
              ? ExcludeSemantics(child: dessin)
              : NuitAppui(
                  onTap: touche,
                  child: ExcludeSemantics(child: dessin),
                ),
        ),
      ),
    );
    if (!equipe.modifiable) return caseDuJoueur;
    // Un joueur du terrain lâché sur un remplaçant : ils échangent.
    return DragTarget<MatchCompositionEntry>(
      key: ValueKey('sur-banc-$id'),
      onWillAcceptWithDetails: (d) =>
          !attend && equipe.placeDe(d.data.participantId) != null,
      onAcceptWithDetails: (d) => choix!.depose(
        equipe,
        e,
        equipe.places[equipe.placeDe(d.data.participantId)!],
      ),
      builder: (context, dessus, _) => AnimatedScale(
        scale: dessus.isEmpty ? 1 : 1.08,
        duration: const Duration(milliseconds: 150),
        child: caseDuJoueur,
      ),
    );
  }
}
