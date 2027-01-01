import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/couronne.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/players/presentation/dessins_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';

/// Ce qu'un joueur a fait dans un match terminé, autour de sa photo : ses
/// buts, ses passes décisives, et la couronne de l'Homme du match.
abstract final class ReperesNuit {
  /// La case d'un dessin.
  static const large = 17.0;
  static const haut = 15.0;
  static const _pas = haut + 2;

  /// À quelle hauteur de la photo passe le trait imaginaire entre le ballon,
  /// au-dessus, et la chaussure, au-dessous : le milieu du joueur, sans le
  /// vide laissé au-dessus de sa tête.
  static const milieu = .56;

  /// Du milieu d'une photo de cette taille au bord de la case : les dessins
  /// s'écartent quand la tête grandit.
  static double ecart(double taille) => math.max(16, taille * .4);

  /// Du milieu de la photo au haut de la case du ballon, puis de la chaussure.
  /// Seul, un dessin est en plein milieu.
  static (double, double) hauteurs(
    double taille, {
    required bool buts,
    required bool passes,
  }) {
    final trait = taille * (milieu - .5);
    final ballon = trait - (buts && passes ? _pas - .5 : haut / 2);
    return (ballon, buts && passes ? ballon + _pas : ballon);
  }

  /// La place d'un dessin et de son nombre, écrit en petit en haut à droite,
  /// comme une puissance, à partir de deux. Rien à montrer : null.
  static double? largeur(int nombre) => switch (nombre) {
        0 => null,
        1 => large,
        < 10 => large + 5,
        _ => large + 10,
      };

  /// Les mots que lit un lecteur d'écran.
  static List<String> dit(MatchCompositionEntry e) => [
        if (e.goals > 0) '${e.goals} but${e.goals > 1 ? 's' : ''}',
        if (e.assists > 0)
          '${e.assists} passe${e.assists > 1 ? 's' : ''} '
              'décisive${e.assists > 1 ? 's' : ''}',
        if (e.isMotm) 'Homme du match',
      ];

  /// À poser dans une pile, autour de la photo dont voici le [centre] et la
  /// [taille]. Après le vol du score, son premier repère tombe à son [tour].
  static List<Widget> autour(
    MatchCompositionEntry e,
    Offset centre,
    double taille, {
    int tour = 1,
    bool aDroite = false,
    double baisse = 0,
  }) {
    final couronne = Couronne.surPhoto(taille);
    final ecart = ReperesNuit.ecart(taille);
    final (ballon, chaussure) =
        hauteurs(taille, buts: e.goals > 0, passes: e.assists > 0);

    Widget repere(double top, int nombre, {required bool but}) => Positioned(
          key: ValueKey('${but ? 'buts' : 'passes'}-${e.participantId}'),
          top: centre.dy + top,
          left: aDroite ? centre.dx + ecart : centre.dx - ecart - large,
          width: large,
          height: haut,
          child: IgnorePointer(
            child: _Rebond(
              nombre: nombre,
              tour: but || e.goals == 0 ? tour : tour + 1,
              child: _Repere(nombre: nombre, but: but),
            ),
          ),
        );

    return [
      repere(ballon, e.goals, but: true),
      repere(chaussure, e.assists, but: false),
      if (e.isMotm)
        Positioned(
          key: ValueKey('couronne-${e.participantId}'),
          left: centre.dx - taille / 2 + couronne.left,
          top: centre.dy - taille / 2 + baisse + couronne.top,
          child: IgnorePointer(child: CouronneNuit(hauteur: couronne.height)),
        ),
    ];
  }
}

/// Ce qui tombe à côté d'un joueur et s'y pose, étape par étape comme dans la
/// maquette : le tout part et finit en douceur.
class _Chute {
  _Chute(
    this._poids, {
    required List<double> haut,
    List<double>? large,
    List<double>? epais,
    List<double>? penche,
  })  : _haut = _etapes(_poids, haut),
        _large = _etapes(_poids, large),
        _epais = _etapes(_poids, epais),
        _penche = _etapes(_poids, penche);

  /// La part de chaque étape, sur cent.
  final List<double> _poids;
  final Animatable<double>? _haut;
  final Animatable<double>? _large;
  final Animatable<double>? _epais;
  final Animatable<double>? _penche;

  static Animatable<double>? _etapes(List<double> poids, List<double>? v) =>
      v == null
          ? null
          : TweenSequence([
              for (final (i, p) in poids.indexed)
                TweenSequenceItem(
                  tween: Tween(begin: v[i], end: v[i + 1]),
                  weight: p,
                ),
            ]);

  /// Il se voit une fois l'herbe touchée.
  Widget pose(double avance, Widget child) {
    final t = Curves.easeInOut.transform(avance);
    return Opacity(
      opacity: math.min(1, t * 100 / _poids.first),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.translationValues(0, _haut!.transform(t), 0)
          ..rotateZ((_penche?.transform(t) ?? 0) * math.pi / 180)
          ..scaleByDouble(
            _large?.transform(t) ?? 1,
            _epais?.transform(t) ?? 1,
            1,
            1,
          ),
        child: child,
      ),
    );
  }
}

/// Un ballon ou une chaussure tombe et rebondit : au but ou à la passe qui
/// vient de s'ajouter, ou, une fois le score parti, chacun à son [tour]. Ce
/// qui était là à l'ouverture ne bouge pas.
class _Rebond extends StatefulWidget {
  const _Rebond({
    required this.nombre,
    required this.tour,
    required this.child,
  });

  final int nombre;
  final int tour;
  final Widget child;

  @override
  State<_Rebond> createState() => _RebondState();
}

class _RebondState extends State<_Rebond> with TickerProviderStateMixin {
  static const _duree = 900;
  static final _chute = _Chute(
    const [30, 20, 20, 14, 16],
    haut: const [-46, 0, -13, 0, -4, 0],
    large: const [1.5, 1.15, 1, 1.08, 1, 1],
    epais: const [1.5, .85, 1, .92, 1, 1],
  );

  /// Rien tant qu'il n'a jamais bougé.
  AnimationController? _temps;

  /// Ce qu'il attend, en millisecondes, avant de tomber.
  int _retard = 0;
  EnvolNuit? _envol;

  @override
  void initState() {
    super.initState();
    final envol = EnvolNuit.de(context);
    if (widget.nombre == 0 || envol == null || envol.avance.isCompleted) return;
    _retard = 160 * widget.tour + 380;
    _prepare();
    _envol = envol..avance.addStatusListener(_part);
    _part(envol.avance.status);
  }

  void _prepare() => _temps = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: _retard + _duree),
      );

  /// Le score s'envole ; ou il n'aura pas à le faire.
  void _part(AnimationStatus statut) {
    if (statut.isDismissed || _temps!.isAnimating) return;
    _lache();
    statut.isCompleted ? _temps!.value = 1 : unawaited(_temps!.forward());
  }

  void _lache() {
    _envol?.avance.removeStatusListener(_part);
    _envol = null;
  }

  @override
  void didUpdateWidget(_Rebond old) {
    super.didUpdateWidget(old);
    if (widget.nombre == old.nombre || widget.nombre == 0) return;
    if (NuitMouvement.calme(context)) return;
    _lache();
    _temps?.dispose();
    _retard = 0;
    _prepare();
    unawaited(_temps!.forward());
  }

  @override
  void dispose() {
    _lache();
    _temps?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.nombre == 0) return const SizedBox.shrink();
    final temps = _temps;
    if (temps == null) return widget.child;
    return AnimatedBuilder(
      animation: temps,
      child: widget.child,
      builder: (context, child) => _chute.pose(
        math.max(0, (temps.value * (_retard + _duree) - _retard) / _duree),
        child!,
      ),
    );
  }
}

/// Le ballon ou la chaussure, et leur nombre à partir de deux.
class _Repere extends StatelessWidget {
  const _Repere({required this.nombre, required this.but});

  final int nombre;
  final bool but;

  /// L'épaisseur du contour, autour du dessin et du nombre.
  static const _tour = 1.0;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (but)
              const DessinNuit.ballon(hauteur: 14, contour: _tour)
            else
              const DessinNuit.chaussure(hauteur: 12, contour: _tour),
            if (nombre > 1)
              Positioned(
                left: ReperesNuit.large - 1,
                top: -3,
                // Un dessin, pas un texte à lire : il garde sa taille. Son
                // contour : le même chiffre, décalé tout autour.
                child: Text(
                  '$nombre',
                  textScaler: TextScaler.noScaling,
                  softWrap: false,
                  style: NuitTexte.petit.enFort.copyWith(
                    fontSize: 12,
                    height: 1,
                    color: Colors.white,
                    shadows: [
                      for (var i = 0; i < 8; i++)
                        Shadow(
                          color: NuitCouleurs.sol,
                          offset: Offset.fromDirection(i * math.pi / 4, _tour),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
}

/// La couronne de l'Homme du match. Elle tombe une seule fois, à l'ouverture
/// de la page, dès que celle-ci est posée.
class CouronneNuit extends StatefulWidget {
  const CouronneNuit({required this.hauteur, super.key});

  final double hauteur;

  @override
  State<CouronneNuit> createState() => _CouronneNuitState();
}

class _CouronneNuitState extends State<CouronneNuit>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  static final _chute = _Chute(
    const [35, 20, 23, 22],
    haut: const [-40, 0, -9, 0, 0],
    penche: const [-14, 5, -3, 1, 0],
  );

  late final _temps = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 820),
  );

  /// Plus bas dans la page, le terrain est gardé : elle ne retombe pas quand on
  /// remonte.
  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (NuitMouvement.calme(context)) {
      _temps.value = 1;
    } else if (_temps.isDismissed && !PorteeNuit.enRouteDe(context)) {
      unawaited(_temps.forward());
    }
  }

  @override
  void dispose() {
    _temps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AnimatedBuilder(
      animation: _temps,
      child: Couronne(hauteur: widget.hauteur),
      builder: (context, child) => _chute.pose(_temps.value, child!),
    );
  }
}

/// Une place dont la feuille de match n'a pas gardé le nom.
class NomPerdu extends StatelessWidget {
  const NomPerdu({required this.taille, super.key});

  final double taille;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Poste sans joueur connu',
        child: Center(
          child: Container(
            width: taille,
            height: taille,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF5D6772),
              boxShadow: [BoxShadow(color: NuitCouleurs.sol, spreadRadius: 2)],
            ),
            child: ExcludeSemantics(
              child: Text(
                '—',
                textScaler: TextScaler.noScaling,
                style: NuitTexte.texte.copyWith(color: Colors.white),
              ),
            ),
          ),
        ),
      );
}
