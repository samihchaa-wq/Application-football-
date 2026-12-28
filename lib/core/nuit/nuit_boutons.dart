import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';

/// Rétrécit un peu sous le doigt, puis revient avec un ressort.
class NuitAppui extends StatefulWidget {
  const NuitAppui({
    required this.child,
    required this.onTap,
    this.echelle = .96,
    this.rayon = NuitMesures.rayonBouton,
    this.surPosition,
    this.onLongPress,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double echelle;
  final double rayon;

  /// Où le doigt s'est posé, dans le bouton.
  final ValueChanged<Offset>? surPosition;

  @override
  State<NuitAppui> createState() => _NuitAppuiState();
}

class _NuitAppuiState extends State<NuitAppui> {
  bool _appuye = false;
  bool _survole = false;

  @override
  Widget build(BuildContext context) {
    final calme = NuitMouvement.calme(context);
    return AnimatedScale(
      scale: _appuye && !calme ? widget.echelle : 1,
      duration: Duration(milliseconds: _appuye ? 80 : 420),
      curve: _appuye ? Curves.easeOut : NuitMouvement.ressort,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(widget.rayon),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onTapDown: widget.surPosition == null
              ? null
              : (d) => widget.surPosition!(d.localPosition),
          onHighlightChanged: (v) => setState(() => _appuye = v),
          onHover: (v) => setState(() => _survole = v),
          // Sous la souris, il s'éclaircit : la couleur de l'encre serait
          // cachée par le fond du bouton.
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: _survole && widget.onTap != null
                ? BoxDecoration(
                    color: Colors.white.withValues(alpha: .09),
                    borderRadius: BorderRadius.circular(widget.rayon),
                  )
                : const BoxDecoration(),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Un travail en cours, dans un bouton ou à la place d'une icône.
class NuitAttend extends StatelessWidget {
  const NuitAttend({this.taille = 18, super.key});

  final double taille;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: taille,
        child: CircularProgressIndicator(
          strokeWidth: taille > 24 ? 3 : 2,
          color: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: .35),
        ),
      );
}

/// Rouge : l'action de la page, une seule à la fois. Noir : les autres.
class NuitBouton extends StatelessWidget {
  const NuitBouton.rouge(
    this.texte, {
    required this.onTap,
    this.icone,
    this.occupe = false,
    this.large = true,
    this.haut = 50,
    this.marge = 14,
    this.fin,
    this.lecture,
    super.key,
  }) : rouge = true;

  const NuitBouton.noir(
    this.texte, {
    required this.onTap,
    this.icone,
    this.occupe = false,
    this.large = true,
    this.haut = 50,
    this.marge = 14,
    this.fin,
    this.lecture,
    super.key,
  }) : rouge = false;

  final String texte;
  final VoidCallback? onTap;
  final IconData? icone;
  final bool rouge;

  /// Le travail est en cours : le bouton ne répond plus, sans s'éteindre.
  final bool occupe;

  /// Prend toute la largeur ; sinon, celle de son texte.
  final bool large;

  /// Sa hauteur, tant que son texte tient sur une ligne.
  final double haut;

  /// De chaque côté du texte, sauf si [fin] en veut une autre à droite.
  final double marge;
  final double? fin;

  /// Ce que dit le lecteur d'écran, si le texte ne suffit pas.
  final String? lecture;

  @override
  Widget build(BuildContext context) {
    final actif = onTap != null && !occupe;
    return Semantics(
      container: true,
      button: true,
      enabled: actif,
      label: lecture ?? texte,
      child: Opacity(
        opacity: onTap == null && !occupe ? .42 : 1,
        child: NuitAppui(
          onTap: actif ? onTap : null,
          child: ExcludeSemantics(
            child: Container(
              width: large ? double.infinity : null,
              constraints: BoxConstraints(minHeight: haut),
              padding: EdgeInsets.fromLTRB(marge, 6, fin ?? marge, 6),
              decoration: BoxDecoration(
                color: rouge ? NuitCouleurs.rouge : NuitCouleurs.sol,
                borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (occupe)
                    const NuitAttend()
                  else if (icone != null)
                    Icon(
                      icone,
                      size: 24,
                      color: rouge ? Colors.white : NuitCouleurs.encre,
                    ),
                  if (occupe || icone != null) const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      texte,
                      textAlign: TextAlign.center,
                      style: (rouge
                              ? NuitTexte.texte.enFort
                                  .copyWith(color: Colors.white)
                              : NuitTexte.texte)
                          .copyWith(height: 20 / 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Deux boutons côte à côte : noir à gauche pour renoncer, rouge à droite.
class NuitDuo extends StatelessWidget {
  const NuitDuo(this.gauche, this.droite, {this.ecart = 10, super.key});

  final Widget gauche;
  final Widget droite;
  final double ecart;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Texte très agrandi sur un petit écran : l'un sous l'autre, aucun mot
    // coupé en deux.
    if (media.textScaler.scale(1) > 1.35 && media.size.width < 500) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [gauche, SizedBox(height: ecart), droite],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: gauche),
          SizedBox(width: ecart),
          Expanded(child: droite),
        ],
      ),
    );
  }
}

/// Une icône seule, en haut d'une page. Son nom est dit au lecteur d'écran.
class NuitIcone extends StatelessWidget {
  const NuitIcone(
    this.icone, {
    required this.nom,
    required this.onTap,
    this.nombre = 0,
    this.taille = 27,
    this.cote = 46,
    this.couleur = NuitCouleurs.encre,
    super.key,
  });

  final IconData icone;
  final String nom;
  final VoidCallback? onTap;
  final int nombre;
  final double taille;

  /// Le carré qui se touche, autour du dessin.
  final double cote;
  final Color couleur;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: nom,
        excludeFromSemantics: true,
        child: Semantics(
          container: true,
          button: true,
          enabled: onTap != null,
          label: nombre > 0 ? '$nom, $nombre' : nom,
          child: NuitAppui(
            onTap: onTap,
            echelle: .9,
            child: SizedBox.square(
              dimension: cote,
              child: ExcludeSemantics(
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    Icon(icone, size: taille, color: couleur),
                    if (nombre > 0)
                      Positioned(top: 3, left: 24, child: _Nombre(nombre)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _Nombre extends StatelessWidget {
  const _Nombre(this.nombre);

  final int nombre;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 23, minHeight: 18),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: NuitCouleurs.rouge,
          borderRadius: BorderRadius.circular(9),
          boxShadow: const [
            BoxShadow(color: NuitCouleurs.sol, spreadRadius: 2),
          ],
        ),
        child: Text(
          nombre > 9 ? '9+' : '$nombre',
          textScaler: TextScaler.noScaling,
          style: NuitTexte.petit.enFort
              .copyWith(color: Colors.white, height: 18 / 15),
        ),
      );
}

/// Présent, Absent : le mot en couleur sur du noir. Choisi, la couleur remplit
/// le bouton depuis le doigt et le mot devient noir.
class NuitReponse extends StatefulWidget {
  const NuitReponse({
    required this.texte,
    required this.icone,
    required this.couleur,
    required this.choisi,
    required this.onTap,
    super.key,
  });

  final String texte;
  final IconData icone;
  final Color couleur;
  final bool choisi;
  final VoidCallback? onTap;

  @override
  State<NuitReponse> createState() => _NuitReponseState();
}

class _NuitReponseState extends State<NuitReponse> {
  Offset? _doigt;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        enabled: widget.onTap != null,
        selected: widget.choisi,
        label: widget.texte,
        child: NuitAppui(
          onTap: widget.onTap,
          surPosition: (p) => _doigt = p,
          child: ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: widget.choisi ? 1 : 0),
                duration: NuitMouvement.dureeDe(
                  context,
                  Duration(milliseconds: widget.choisi ? 450 : 150),
                ),
                curve: const Cubic(.2, .7, .2, 1),
                builder: (context, v, _) {
                  final c = Color.lerp(widget.couleur, Colors.black,
                      widget.choisi ? (v * 3).clamp(0, 1).toDouble() : v)!;
                  return CustomPaint(
                    painter: _Remplit(v, widget.couleur, _doigt),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 54),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(widget.icone, size: 24, color: c),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              widget.texte,
                              textAlign: TextAlign.center,
                              style: NuitTexte.texte.enFort.copyWith(color: c),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
}

class _Remplit extends CustomPainter {
  const _Remplit(this.v, this.couleur, this.doigt);

  final double v;
  final Color couleur;
  final Offset? doigt;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = NuitCouleurs.sol);
    if (v <= 0) return;
    final d = doigt ?? size.center(Offset.zero);
    canvas.drawCircle(
      d,
      v * (size.width + size.height),
      Paint()..color = couleur,
    );
  }

  @override
  bool shouldRepaint(_Remplit o) =>
      o.v != v || o.couleur != couleur || o.doigt != doigt;
}
