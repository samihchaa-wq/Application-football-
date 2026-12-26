import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/players/presentation/dessins_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';

/// Ce qu'un joueur a fait dans un match terminé, autour de sa photo : ses
/// buts, ses passes décisives, et la couronne de l'Homme du match.
abstract final class ReperesNuit {
  static const noir = Color(0xFF0B1210);

  /// La place d'un repère, avec son nombre au-delà de un. Rien à montrer :
  /// null.
  static double? largeur(double dessin, int nombre) =>
      nombre == 0 ? null : dessin + (nombre > 1 ? 9 : 0);

  /// Les mots que lit un lecteur d'écran.
  static List<String> dit(MatchCompositionEntry e) => [
        if (e.goals > 0) '${e.goals} but${e.goals > 1 ? 's' : ''}',
        if (e.assists > 0)
          '${e.assists} passe${e.assists > 1 ? 's' : ''} '
              'décisive${e.assists > 1 ? 's' : ''}',
        if (e.isMotm) 'Homme du match',
      ];

  /// À poser dans une pile, autour de la photo dont voici le [centre] et la
  /// [taille].
  static List<Widget> autour(
    MatchCompositionEntry e,
    Offset centre,
    double taille, {
    bool aDroite = false,
    bool banc = false,
  }) {
    final haut = centre.dy - taille / 2;
    final ecart = e.isMotm ? 14.0 : 11.0;

    Widget repere(double top, double ecart, int nombre, {required bool but}) {
      final repere = _Repere(nombre: nombre, but: but, aDroite: aDroite);
      return Positioned(
        key: ValueKey('${but ? 'buts' : 'passes'}-${e.participantId}'),
        top: top,
        left: aDroite ? centre.dx + ecart : centre.dx - ecart - 60,
        width: 60,
        height: 20.5,
        child: IgnorePointer(
          child: Align(
            alignment: aDroite ? Alignment.centerLeft : Alignment.centerRight,
            child: OverflowBox(
              maxWidth: double.infinity,
              alignment: aDroite ? Alignment.centerLeft : Alignment.centerRight,
              child: repere,
            ),
          ),
        ),
      );
    }

    return [
      if (e.goals > 0)
        repere(
          haut - (e.isMotm && !banc ? 2 : 5),
          ecart,
          e.goals,
          but: true,
        ),
      if (e.assists > 0)
        repere(
          haut + taille - (banc ? 19 : 18),
          banc && e.assists > 1 ? 7 : ecart,
          e.assists,
          but: false,
        ),
      if (e.isMotm)
        Positioned(
          key: ValueKey('couronne-${e.participantId}'),
          left: centre.dx - taille * .375,
          top: haut - taille * .4,
          child: IgnorePointer(child: CouronneNuit(hauteur: taille * .6)),
        ),
    ];
  }
}

/// Le ballon ou la chaussure. À partir de deux, le nombre est écrit du côté
/// libre, blanc cerné de noir.
class _Repere extends StatelessWidget {
  const _Repere({
    required this.nombre,
    required this.but,
    required this.aDroite,
  });

  final int nombre;
  final bool but;
  final bool aDroite;

  @override
  Widget build(BuildContext context) {
    final dessin = but
        ? const DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: ReperesNuit.noir, spreadRadius: 1)],
            ),
            child: DessinNuit.ballon(hauteur: 20),
          )
        : const DessinNuit.chaussure(hauteur: 20.5);
    if (nombre < 2) return ExcludeSemantics(child: dessin);
    // Un dessin, pas un texte à lire : il garde la taille des deux autres.
    Widget chiffre(TextStyle style) => Text(
          '$nombre',
          textScaler: TextScaler.noScaling,
          style: style,
        );
    final style = NuitTexte.texte.enFort.copyWith(height: 20 / 18);
    final compte = Stack(
      children: [
        chiffre(
          style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4
              ..strokeJoin = StrokeJoin.round
              ..color = ReperesNuit.noir,
          ),
        ),
        chiffre(style.copyWith(color: Colors.white)),
      ],
    );
    // À droite, la chaussure a sa pointe du côté libre : le nombre monte.
    final pose = aDroite && !but
        ? Transform.translate(offset: const Offset(-10, -13), child: compte)
        : compte;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: aDroite ? [dessin, pose] : [pose, dessin],
      ),
    );
  }
}

/// La couronne de l'Homme du match. Elle se pose en dernier, une fois la page
/// ouverte.
class CouronneNuit extends StatelessWidget {
  const CouronneNuit({required this.hauteur, super.key});

  final double hauteur;

  static final _chute = TweenSequence<double>([
    TweenSequenceItem(tween: _va(-40, 0), weight: 35),
    TweenSequenceItem(tween: _va(0, -9), weight: 20),
    TweenSequenceItem(tween: _va(-9, 0), weight: 23),
    TweenSequenceItem(tween: ConstantTween(0), weight: 22),
  ]);
  static final _penche = TweenSequence<double>([
    TweenSequenceItem(tween: _va(-14, 5), weight: 35),
    TweenSequenceItem(tween: _va(5, -3), weight: 20),
    TweenSequenceItem(tween: _va(-3, 1), weight: 23),
    TweenSequenceItem(tween: _va(1, 0), weight: 22),
  ]);

  static Animatable<double> _va(double de, double a) =>
      Tween(begin: de, end: a).chain(CurveTween(curve: Curves.easeInOut));

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: NuitMouvement.dureeDe(
          context,
          const Duration(milliseconds: 820),
        ),
        child: DessinNuit.couronne(hauteur: hauteur),
        builder: (context, t, child) => Opacity(
          opacity: math.min(1, t / .35),
          child: Transform.translate(
            offset: Offset(0, _chute.transform(t)),
            child: Transform.rotate(
              angle: _penche.transform(t) * math.pi / 180,
              child: child,
            ),
          ),
        ),
      );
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
              boxShadow: [BoxShadow(color: ReperesNuit.noir, spreadRadius: 2)],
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
