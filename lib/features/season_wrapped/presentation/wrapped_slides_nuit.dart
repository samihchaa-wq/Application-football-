part of 'wrapped_slides.dart';

/// Les écrans du récap, nouveau design : une couleur unie, un chiffre géant ou
/// de grandes photos au milieu, une phrase en bas.

const _tourNuit = [
  Color(0xFF1B479F),
  Color(0xFFA5301C),
  Color(0xFF13683D),
  Color(0xFF98205F),
  Color(0xFF835506),
];

/// Violet pour ouvrir et fermer, les autres couleurs à tour de rôle.
Color couleurRecapNuit(int i, int nombre) => i == 0 || i == nombre - 1
    ? const Color(0xFF54208F)
    : _tourNuit[(i - 1) % _tourNuit.length];

/// Une photo du récap : découpée, sans rond ni fond.
typedef _QuiNuit = ({String nom, String? photo, bool gardien});

final _geantNuit = NuitTexte.texte.enDemi.copyWith(
  color: Colors.white,
  fontSize: 44,
  height: 48 / 44,
);

class _CadreNuit extends StatelessWidget {
  const _CadreNuit({
    required this.milieu,
    required this.bas,
    this.fond,
    this.haut = 14,
  });

  /// Le même air que sous le milieu, pour qu'il tombe au centre.
  final double haut;
  final Widget milieu;
  final Widget bas;
  final IconData? fond;

  @override
  Widget build(BuildContext context) {
    final securite = MediaQuery.paddingOf(context).bottom;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (fond != null)
          Positioned(
            right: -46,
            bottom: 96 + securite,
            child: ExcludeSemantics(
              child: Transform.rotate(
                angle: -8 * 3.14159 / 180,
                child: Icon(
                  fond,
                  size: 290,
                  color: Colors.white.withValues(alpha: .09),
                ),
              ),
            ),
          ),
        CorpsNuit(
          marge: EdgeInsets.fromLTRB(24, 0, 24, 26 + securite),
          // Le milieu à égale distance du haut et de la phrase.
          pose: MainAxisAlignment.spaceBetween,
          enfants: [SizedBox(height: haut), milieu, bas],
        ),
      ],
    );
  }
}

/// La phrase du bas, sous le classement quand il y en a un.
class _BasNuit extends StatelessWidget {
  const _BasNuit(this.phrase, {this.rang, this.sur, this.skin, this.petit});

  final String phrase;
  final int? rang;
  final int? sur;
  final WrappedSkin? skin;
  final String? petit;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (rang != null) ...[
              WrappedRankBadge(
                rank: rang!,
                outOf: sur,
                skin: skin ?? WrappedSkin.night,
              ),
              const SizedBox(height: 12),
            ],
            Text(
              // Jamais un mot seul sur la dernière ligne.
              phrase.replaceFirst(RegExp(r' (?=\S+$)'), '\u00A0'),
              style: NuitTexte.texte.copyWith(
                color: Colors.white,
                fontSize: 24,
                height: 30 / 24,
              ),
            ),
            if (petit != null)
              Text(
                petit!,
                style: NuitTexte.petit
                    .copyWith(color: Colors.white, height: 20 / 15),
              ),
          ],
        ),
      );
}

/// Le chiffre géant : il arrive de bas en haut, un signe après l'autre. Il ne
/// grandit pas avec le réglage du téléphone, il remplit déjà l'écran.
class _ChiffreNuit extends StatelessWidget {
  const _ChiffreNuit(this.texte, {this.taille, this.ligne});

  final String texte;
  final double? taille;
  final double? ligne;

  @override
  Widget build(BuildContext context) {
    final long = texte.length > 3;
    final t = taille ?? (long ? 140 : 220);
    final signes = texte.characters.toList();
    final fin = 610 + (signes.length - 1) * 70;
    final style = NuitTexte.texte.enDemi.copyWith(
      color: Colors.white,
      fontSize: t,
      height: (ligne ?? (long ? 144 : 200)) / t,
    );
    return Semantics(
      label: texte,
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: TweenAnimationBuilder<double>(
            tween: Tween(
              begin: NuitMouvement.calme(context) ? fin.toDouble() : 0,
              end: fin.toDouble(),
            ),
            duration: NuitMouvement.dureeDe(
              context,
              Duration(milliseconds: fin),
            ),
            builder: (context, ms, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, s) in signes.indexed)
                  ClipRect(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: t * .01),
                      child: FractionalTranslation(
                        translation: Offset(
                          0,
                          1.05 *
                              (1 -
                                  NuitMouvement.doux.transform(
                                    ((ms - 90 - i * 70) / 520).clamp(0.0, 1.0),
                                  )),
                        ),
                        child: Text(
                          s,
                          textScaler: TextScaler.noScaling,
                          style: style,
                        ),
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

/// Quand il n'y a pas de chiffre à montrer : quelques mots, en grand.
class _MotNuit extends StatelessWidget {
  const _MotNuit(this.texte, {this.centre = false});

  final String texte;
  final bool centre;

  @override
  Widget build(BuildContext context) => TexteEquilibreNuit(
        texte,
        align: centre ? TextAlign.center : null,
        style: _geantNuit,
      );
}

/// Une, deux ou plusieurs photos, aussi grandes que la place le permet.
class _PhotosNuit extends StatelessWidget {
  const _PhotosNuit(this.gens, {this.seule = 240});

  final List<_QuiNuit> gens;
  final double seule;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final l = c.maxWidth;
          final t = switch (gens.length) {
            1 => math.min(seule, l),
            2 => math.min(l / 2, 176.0),
            _ => math.min(l / 3, 130.0),
          }
              .floorToDouble();
          return Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (final g in gens)
                PlayerAvatar(
                  photoUrl: g.photo,
                  name: g.nom,
                  isGoalkeeper: g.gardien,
                  size: t,
                ),
            ],
          );
        },
      );
}

extension _OuvertureNuit on _OpeningSlide {
  Widget _nuit() {
    final nom = (playerName ?? '').trim();
    final photo = WrappedPhoto.shows(nom);
    return _CadreNuit(
      milieu: Column(
        children: [
          if (photo)
            _PhotosNuit(
              [(nom: nom, photo: playerPhoto, gardien: wrapped.playsInGoal)],
              seule: 190,
            ),
          _ChiffreNuit(
            wrapped.seasonName,
            taille: photo ? 170 : null,
            ligne: photo ? 160 : null,
          ),
        ],
      ),
      bas: _BasNuit(_phrase),
    );
  }
}

extension _ChiffreSeulNuit on _FigureSlide {
  Widget _nuit() => _CadreNuit(
        fond: switch (kind) {
          WrappedSlideKind.matches => NuitIcones.rcFeuille,
          WrappedSlideKind.results => NuitIcones.rcCoupe,
          WrappedSlideKind.goals => NuitIcones.rcBallon,
          WrappedSlideKind.assists => NuitIcones.rcPasse,
          WrappedSlideKind.motm => NuitIcones.rcEtoile,
          WrappedSlideKind.cleanSheets => NuitIcones.rcBouclier,
          WrappedSlideKind.streak => NuitIcones.rcFeu,
          WrappedSlideKind.predictions => NuitIcones.rcTete,
          _ => null,
        },
        milieu: _ChiffreNuit('$value'),
        bas: _BasNuit(caption, rang: rank, skin: skin),
      );
}

extension _PourcentageNuit on _WinRateSlide {
  Widget _nuit() {
    final p = wrapped.winPct;
    return _CadreNuit(
      fond: NuitIcones.rcCourbe,
      milieu: p == null
          ? const _MotNuit(_aucunMatch)
          : _ChiffreNuit('${p.round()}\u00A0%'),
      bas: _BasNuit(
        _phrase,
        rang: p == null ? null : wrapped.winPctRank,
        sur: wrapped.winPctPool,
        skin: skin,
      ),
    );
  }
}

extension _DelaiNuit on _ResponsivenessSlide {
  Widget _nuit() {
    final h = wrapped.avgResponseHours;
    return _CadreNuit(
      milieu: h == null
          ? const _MotNuit(_aucuneReponse)
          : _ChiffreNuit(WrappedDelay.fromHours(h).text),
      bas: _BasNuit(
        _phrase,
        rang: h == null ? null : wrapped.avgResponseRank,
        sur: wrapped.avgResponsePool,
        skin: skin,
      ),
    );
  }
}

extension _PersonneNuit on _PersonSlide {
  Widget _nuit(List<String> noms, List<String?> photos) => _CadreNuit(
        milieu: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PhotosNuit([
              if (WrappedPhoto.shows(mine))
                (nom: mine!, photo: mePhoto, gardien: meInGoal),
              for (final (i, n) in noms.indexed)
                (
                  nom: n,
                  photo: i < photos.length ? photos[i] : null,
                  gardien: false
                ),
            ]),
            const SizedBox(height: 8),
            _MotNuit(name, centre: true),
          ],
        ),
        bas: _BasNuit(caption),
      );
}

/// Où poser chaque poste sur le terrain, assez loin les uns des autres pour
/// que deux pourcentages ne se touchent jamais.
const _placesNuit = <String, Offset>{
  'Attaquant': Offset(.50, .09),
  'Ailier': Offset(.14, .20),
  'Milieu offensif': Offset(.50, .265),
  'Milieu': Offset(.50, .42),
  'Milieu défensif': Offset(.50, .575),
  'Arrière latéral': Offset(.14, .69),
  'Défenseur central': Offset(.50, .74),
  'Gardien': Offset(.50, .905),
};

extension _PosteNuit on _PositionSlide {
  Widget _nuit() {
    final postes = wrapped.positionShares;
    if (postes.isEmpty) {
      return _CadreNuit(
        milieu: const _MotNuit(_jamaisAligne),
        bas: _BasNuit(_phrase),
      );
    }
    return _CadreNuit(
      haut: 0,
      milieu: Center(
        child: SizedBox(
          width: 250,
          height: 333,
          child: CustomPaint(
            painter: const _TerrainNuit(),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final p in postes)
                  if (_placesNuit[p.position] case final o?)
                    _part(p, Offset(o.dx * 250, o.dy * 333)),
              ],
            ),
          ),
        ),
      ),
      bas: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Text(
            'Le plus souvent',
            style: NuitTexte.texte.copyWith(
              color: Colors.white,
              height: 22 / 18,
            ),
          ),
          _MotNuit(wrapped.topPosition ?? ''),
          _BasNuit(_phrase, rang: wrapped.versatilityRank, skin: skin),
        ],
      ),
    );
  }

  Widget _part(SeasonWrappedPosition p, Offset o) {
    final grand = p.share > 50;
    final d = grand ? 54.0 : 46.0;
    return Positioned(
      left: o.dx - d / 2,
      top: o.dy - d / 2,
      child: Semantics(
        label: '${p.position} : ${p.share}\u00A0%',
        excludeSemantics: true,
        child: Container(
          width: d,
          height: d,
          padding: const EdgeInsets.all(3),
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${p.share}\u00A0%',
              style: (grand ? NuitTexte.texte : NuitTexte.petit)
                  .enDemi
                  .copyWith(color: NuitCouleurs.sol),
            ),
          ),
        ),
      ),
    );
  }
}

/// Les lignes d'un terrain, étirées à la place donnée.
class _TerrainNuit extends CustomPainter {
  const _TerrainNuit();

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 250, y = size.height / 333;
    final trait = Paint()
      ..style = PaintingStyle.stroke
      // Le trait grossit avec le terrain.
      ..strokeWidth = 1.5 * (x + y) / 2
      ..color = Colors.white.withValues(alpha: .42);
    Rect r(double g, double h, double d, double b) =>
        Rect.fromLTRB(g * x, h * y, d * x, b * y);
    canvas
      ..drawRect(r(1, 1, 249, 332), trait)
      ..drawLine(Offset(x, 166.5 * y), Offset(249 * x, 166.5 * y), trait)
      ..drawRect(r(53, 1, 197, 53), trait)
      ..drawRect(r(53, 280, 197, 332), trait)
      ..drawOval(r(92, 133.5, 158, 199.5), trait);
  }

  @override
  bool shouldRepaint(_TerrainNuit old) => false;
}

extension _BadgesNuit on _BadgesSlide {
  Widget _nuit(
    int total,
    List<ArmoireBadge> gagnes,
    List<SeasonWrappedBadge> sansImage,
  ) {
    if (total == 0) {
      return _CadreNuit(
        milieu: const _MotNuit(_aucunBadge),
        bas: _BasNuit(_phrase(0)),
      );
    }
    var haut = 0.0;
    for (final b in gagnes) {
      haut = math.max(haut, _hauteurEmbleme(b));
    }
    return _CadreNuit(
      milieu: Column(
        children: [
          _ChiffreNuit('$total'),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, c) {
              final l = ((c.maxWidth - 30) / 4).floorToDouble();
              final e = math.min(l, 84.0);
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  for (final b in gagnes)
                    _tuile(
                      l,
                      Container(
                        height: haut * e,
                        alignment: Alignment.bottomCenter,
                        child: EmblemeNuit(
                          b.def,
                          largeur: e,
                          // Le palier atteint, pas le total du jour.
                          valeur: b.def.threshold,
                          annee: b.wonYear,
                          etoiles: b.stars,
                        ),
                      ),
                      b.def.name,
                    ),
                  // Un badge retiré du club depuis : son nom reste.
                  for (final b in sansImage)
                    _tuile(
                      l,
                      const Icon(NuitIcones.rcEtoile, size: 40),
                      b.name,
                    ),
                ],
              );
            },
          ),
        ],
      ),
      bas: _BasNuit(_phrase(total)),
    );
  }

  Widget _tuile(double largeur, Widget image, String nom) => SizedBox(
        width: largeur,
        child: Column(
          children: [
            image,
            const SizedBox(height: 6),
            WordSafeText(
              nom,
              textAlign: TextAlign.center,
              minScale: .4,
              style: NuitTexte.petit
                  .copyWith(color: Colors.white, height: 18 / 15),
            ),
          ],
        ),
      );
}

extension _OnzeNuit on _XiSlide {
  Widget _nuit(BuildContext context, List<List<WrappedXiPlayer>> lignes) =>
      LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: CustomPaint(
                        painter: const _TerrainNuit(),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              for (final (i, l) in lignes.indexed)
                                Padding(
                                  padding: EdgeInsets.only(top: i > 0 ? 4 : 0),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (final p in l)
                                        Expanded(child: _joueur(p)),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      0,
                      24,
                      26 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: const _BasNuit(
                      'L’équipe de l’année',
                      petit: 'Basée sur les taux de victoire',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _joueur(WrappedXiPlayer p) {
    final style =
        NuitTexte.petit.copyWith(color: Colors.white, height: 18 / 15);
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 52,
            height: 52,
            child: PlayerAvatar(
              photoUrl: p.photo,
              name: p.name,
              isGoalkeeper: p.family == 'Gardien',
              size: 52,
            ),
          ),
          // Un prénom très long rétrécit : quatre joueurs tiennent par ligne.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(p.name, maxLines: 1, style: style),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: p.isMe ? Colors.white : null,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${p.winPct.round()}\u00A0%',
              style: style.enDemi.copyWith(
                color: p.isMe ? NuitCouleurs.sol : null,
                height: 20 / 15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension _ClotureNuit on _ClosingSlide {
  Widget _nuit() => CorpsNuit(
        marge: const EdgeInsets.symmetric(horizontal: 10),
        pose: MainAxisAlignment.center,
        enfants: [
          FicheAnneeNuit(
            wrapped: wrapped,
            playerName: playerName,
            statsMask: statsMask,
          ),
        ],
      );
}
