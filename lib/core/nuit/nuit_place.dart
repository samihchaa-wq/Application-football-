import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';

/// La place disponible, et ce qu'on en fait. Un seul endroit décide, toujours
/// selon la fenêtre, jamais selon l'appareil : une fenêtre étroite sur un
/// ordinateur montre l'appli du téléphone.
abstract final class NuitPlace {
  /// En dessous, l'appli du téléphone, inchangée.
  static const largeurMin = 700.0;
  static const hauteurMin = 500.0;

  /// Le contenu d'un écran qui profite de la place.
  static const contenu = 1120.0;

  /// À partir de cette largeur, un écran se met sur deux colonnes.
  static const deuxColonnes = 840.0;

  /// La colonne des informations d'un match, à côté du terrain.
  static double colonneMatch(double largeur) => largeur >= 1060 ? 420 : 390;

  /// Assez de place pour le menu sur le côté et les fenêtres au milieu.
  static bool grande(Size fenetre) =>
      NouveauDesign.actif &&
      fenetre.width >= largeurMin &&
      fenetre.height >= hauteurMin;

  /// La même question depuis un écran : son [MediaQuery] ne donne que la place
  /// à côté du menu, on regarde donc toute la fenêtre.
  static bool grandeFenetre(BuildContext context) => grande(
        MediaQuery.sizeOf(Navigator.of(context, rootNavigator: true).context),
      );

  /// La largeur qu'un écran peut prendre. Un téléphone couché est assez large
  /// pour deux colonnes, mais trop bas : il garde sa page.
  static double maximum(BuildContext context) =>
      grandeFenetre(context) ? contenu : NuitMesures.largeurMax;

  /// L'écran a la place de se mettre sur deux colonnes.
  static bool deuxPour(BuildContext context) =>
      math.min(MediaQuery.sizeOf(context).width, maximum(context)) >=
      deuxColonnes;

  static double menu(double fenetre) => fenetre >= 1200 ? 220 : 88;
}

/// Ce qui passe dans la colonne de droite quand la page a la place d'en avoir
/// deux. Sinon, il reste à son rang.
class ADroite extends StatelessWidget {
  const ADroite({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Deux colonnes, avec le même espace entre elles qu'entre deux bulles.
class NuitColonnes extends StatelessWidget {
  const NuitColonnes({
    required this.gauche,
    required this.droite,
    super.key,
  });

  final List<Widget> gauche;
  final List<Widget> droite;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          // Chaque bulle porte sa marge : les deux du milieu se recouvrent.
          final colonne = (c.maxWidth + NuitMesures.espace) / 2;
          Widget cote(List<Widget> enfants) => SizedBox(
                width: colonne,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: enfants,
                ),
              );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.topLeft,
                widthFactor: (colonne - NuitMesures.espace) / colonne,
                heightFactor: 1,
                child: cote(gauche),
              ),
              cote(droite),
            ],
          );
        },
      );
}

/// Le contenu au milieu, pas plus large que [largeur]. La molette fait défiler
/// la page même pointée sur les côtés.
class NuitAuMilieu extends StatelessWidget {
  const NuitAuMilieu({required this.largeur, required this.child, super.key});

  final double largeur;
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerSignal: (e) => _molette(context, e),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: largeur),
            child: child,
          ),
        ),
      );

  void _molette(BuildContext context, PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    final boite = context.findRenderObject()! as RenderBox;
    final marge = (boite.size.width - largeur) / 2;
    final ici = boite.globalToLocal(e.position);
    if (marge <= 0 || (ici.dx >= marge && ici.dx <= marge + largeur)) return;
    // Rejoué au bord du contenu, à la même hauteur.
    final la = boite.localToGlobal(
      Offset(ici.dx < marge ? marge + 30 : marge + largeur - 30, ici.dy),
    );
    final touche = HitTestResult();
    WidgetsBinding.instance.hitTestInView(touche, la, e.viewId);
    WidgetsBinding.instance.dispatchEvent(e.copyWith(position: la), touche);
  }
}

/// Un écran sur deux colonnes : [gauche], puis à droite ce que l'écran range
/// dans un [PanDroit], sur toute la hauteur. Chacune défile de son côté.
class DeuxPansNuit extends StatefulWidget {
  const DeuxPansNuit({required this.deux, required this.child, super.key});

  /// Faux : une seule colonne, rien ne change.
  final bool deux;
  final Widget child;

  @override
  State<DeuxPansNuit> createState() => _DeuxPansNuitState();
}

class _DeuxPansNuitState extends State<DeuxPansNuit> {
  /// La colonne garde ce qu'on y a commencé quand la fenêtre rétrécit.
  final _colonne = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final enfant = KeyedSubtree(key: _colonne, child: widget.child);
    if (!widget.deux) return enfant;
    return LayoutBuilder(
      builder: (context, c) {
        final gauche = NuitPlace.colonneMatch(c.maxWidth);
        return _Pans(
          gauche: gauche,
          child: Overlay.wrap(
            clipBehavior: Clip.none,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: gauche,
                child: _taille(
                  context,
                  Size(gauche, c.maxHeight),
                  enfant,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

Widget _taille(BuildContext context, Size taille, Widget child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(size: taille),
      child: child,
    );

class _Pans extends InheritedWidget {
  const _Pans({required this.gauche, required super.child});

  /// Rien : on est déjà à droite.
  final double? gauche;

  @override
  bool updateShouldNotify(_Pans old) => old.gauche != gauche;
}

/// Va dans la colonne de droite quand l'écran en a deux ; sinon, reste à sa
/// place.
class PanDroit extends StatefulWidget {
  const PanDroit({required this.child, this.reserve = 0, super.key});

  final Widget child;

  /// Ce qui accompagne le terrain, et qu'on veut voir avec lui.
  final double reserve;

  /// Vrai dans la colonne de gauche d'un écran qui en a deux.
  static bool aDeux(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Pans>()?.gauche != null;

  /// La hauteur que peut prendre un terrain pour tenir en entier. Rien : il
  /// prend la largeur, et la page défile.
  static double? hauteur(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Hauteur>()?.hauteur;

  @override
  State<PanDroit> createState() => _PanDroitState();
}

class _Hauteur extends InheritedWidget {
  const _Hauteur({required this.hauteur, required super.child});

  final double hauteur;

  @override
  bool updateShouldNotify(_Hauteur old) => old.hauteur != hauteur;
}

class _PanDroitState extends State<PanDroit> {
  final _contenu = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final gauche = context.dependOnInheritedWidgetOfExactType<_Pans>()?.gauche;
    final contenu = KeyedSubtree(key: _contenu, child: widget.child);
    if (gauche == null || !Visibility.of(context)) return contenu;
    return _AuDessus(
      contenu: (context) => Positioned(
        // Les marges des deux bulles du milieu se recouvrent.
        left: gauche - NuitMesures.espace,
        top: 0,
        right: 0,
        bottom: 0,
        child: LayoutBuilder(
          builder: (context, c) => _Pans(
            gauche: null,
            child: _Hauteur(
              hauteur: (c.maxHeight - NuitMesures.espace - widget.reserve)
                  .clamp(480, double.infinity),
              child: _taille(
                context,
                c.biggest,
                SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: contenu,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [contenu], posé par-dessus les deux colonnes ; rien à sa place d'origine.
class _AuDessus extends StatefulWidget {
  const _AuDessus({required this.contenu});

  final WidgetBuilder contenu;

  @override
  State<_AuDessus> createState() => _AuDessusState();
}

class _AuDessusState extends State<_AuDessus> {
  final _portail = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) => OverlayPortal(
        controller: _portail,
        overlayChildBuilder: widget.contenu,
        child: const SizedBox(width: double.infinity),
      );
}
