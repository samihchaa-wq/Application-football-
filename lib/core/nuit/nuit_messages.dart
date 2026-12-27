import 'dart:math';

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/nuit/nuit_equilibre.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';

/// Les petits messages du bas, pour toute l'appli : ils se posent juste
/// au-dessus des boutons du bas, ceux d'une feuille ouverte ou ceux de la page,
/// à la taille de leur texte, et laissent passer les touches.
///
/// Rien ne change pour ceux qui les envoient, ni dans l'ancien design.
class MessagesNuit extends ScaffoldMessenger {
  const MessagesNuit({required super.child, super.key});

  @override
  ScaffoldMessengerState createState() => _MessagesNuitState();
}

class _MessagesNuitState extends ScaffoldMessengerState {
  static const _arrive = Duration(milliseconds: 450);
  static const _part = Duration(milliseconds: 150);

  /// Le premier est à l'écran, les autres attendent leur tour.
  final _file = <_Message>[];

  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    if (!NouveauDesign.actif) {
      return super.showSnackBar(
        snackBar,
        snackBarAnimationStyle: snackBarAnimationStyle,
      );
    }
    final message = _Message(snackBar);
    final suivi = super.showSnackBar(
      _Muet(message),
      snackBarAnimationStyle: const AnimationStyle(
        duration: _arrive,
        reverseDuration: _part,
      ),
    );
    setState(() => _file.add(message));
    suivi.closed.then((_) {
      if (mounted) setState(() => _file.remove(message));
    });
    return suivi;
  }

  @override
  void clearSnackBars() {
    // Ceux qui attendent sont oubliés sans être prévenus.
    if (_file.length > 1) setState(() => _file.removeRange(1, _file.length));
    super.clearSnackBars();
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          super.build(context),
          if (_file.firstOrNull case final message?)
            _Bulle(message, this, key: ObjectKey(message)),
        ],
      );
}

class _Message {
  _Message(this.barre);

  final SnackBar barre;

  /// De 0 à 1 en arrivant, de 1 à 0 en partant.
  late Animation<double> vie;

  /// Un temps choisi exprès reste ; sinon, le temps de lire le message.
  Duration get duree {
    final contenu = barre.content;
    final texte = contenu is Text ? contenu.data : null;
    final aLire = texte != null &&
        barre.action == null &&
        barre.duration == const Duration(seconds: 4);
    return (aLire ? NuitMouvement.lecture(texte) : barre.duration) -
        _MessagesNuitState._arrive;
  }
}

/// Ce que les pages reçoivent à la place du message : il compte son temps mais
/// ne dessine rien, [_Bulle] s'en charge par-dessus tout.
class _Muet extends SnackBar {
  _Muet(this.message)
      : super(
          content: message.barre.content,
          behavior: SnackBarBehavior.floating,
          persist: message.barre.persist,
          duration: message.duree,
        );

  final _Message message;

  @override
  SnackBar withAnimation(Animation<double> newAnimation, {Key? fallbackKey}) {
    message.vie = newAnimation;
    return this;
  }

  @override
  State<SnackBar> createState() => _MuetState();
}

class _MuetState extends State<SnackBar> {
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _Bulle extends StatefulWidget {
  const _Bulle(this.message, this.messager, {super.key});

  final _Message message;
  final ScaffoldMessengerState messager;

  @override
  State<_Bulle> createState() => _BulleState();
}

class _BulleState extends State<_Bulle> {
  /// Sa hauteur depuis le bas de l'écran. Nulle : pas encore mesurée.
  double? _bas;
  bool _touche = false;

  @override
  void initState() {
    super.initState();
    _suit();
  }

  /// Après chaque image : si les boutons du bas montent, il monte avec eux.
  void _suit() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final bas = SousLeMot._basDuMot(widget.messager.context);
        if (bas > (_bas ?? 0)) setState(() => _bas = bas);
        _suit();
      });

  void _agit(SnackBarAction action) {
    if (_touche) return;
    _touche = true;
    action.onPressed();
    widget.messager.hideCurrentSnackBar(reason: SnackBarClosedReason.action);
  }

  @override
  Widget build(BuildContext context) {
    final bas = _bas;
    if (bas == null) return const SizedBox.shrink();
    final vie = widget.message.vie;
    return Positioned(
      left: 20,
      right: 20,
      bottom: bas,
      child: Center(
        heightFactor: 1,
        child: AnimatedBuilder(
          animation: vie,
          builder: (context, child) {
            final part = vie.status == AnimationStatus.reverse;
            if (NuitMouvement.calme(context)) {
              return Opacity(opacity: part ? 0 : 1, child: child);
            }
            // La place prend 450 millièmes de seconde, l'apparition 150.
            final (place, vue) = part
                ? ((1 - vie.value) / 3, vie.value)
                : (vie.value, min(1.0, vie.value * 3));
            final reste = part
                ? NuitMouvement.ressort.transform(place)
                : 1 - NuitMouvement.ressort.transform(place);
            return Transform.translate(
              offset: Offset(0, 24 * reste),
              child: Opacity(opacity: Curves.ease.transform(vue), child: child),
            );
          },
          child: _dessin(),
        ),
      ),
    );
  }

  Widget _dessin() {
    final barre = widget.message.barre;
    final action = barre.action;
    final contenu = barre.content;
    final seFerme = barre.showCloseIcon ?? false;
    void ferme() => widget.messager
        .removeCurrentSnackBar(reason: SnackBarClosedReason.dismiss);
    final style = NuitTexte.texte.enDemi.copyWith(color: NuitCouleurs.sol);
    final texte = contenu is Text ? NuitEquilibre(child: contenu) : contenu;
    return Semantics(
      container: true,
      liveRegion: true,
      onDismiss: ferme,
      child: IgnorePointer(
        ignoring: action == null && !seFerme,
        child: GestureDetector(
          onTap: seFerme ? widget.messager.hideCurrentSnackBar : null,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: NuitCouleurs.encre,
              borderRadius: BorderRadius.circular(12),
            ),
            child: DefaultTextStyle(
              style: style,
              textAlign: action == null ? TextAlign.center : TextAlign.start,
              child: action == null
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                      child: texte,
                    )
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(18, 2, 6, 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 14,
                        children: [
                          Flexible(child: texte),
                          _bouton(action, style),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bouton(SnackBarAction action, TextStyle style) => Material(
        type: MaterialType.transparency,
        child: Semantics(
          container: true,
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _agit(action),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    action.label,
                    style: style.copyWith(
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Ce que le petit message ne recouvre jamais : le menu, le bouton du bas d'une
/// page, ceux d'une feuille ouverte.
class SousLeMot extends StatefulWidget {
  const SousLeMot({
    required this.child,
    required this.ecart,
    this.aCote,
    super.key,
  });

  final Widget child;

  /// L'espace entre le message et lui.
  final double ecart;

  /// Une question au milieu de l'écran : le message va au bas de l'écran, plus
  /// haut que ses boutons et que cette marge, pour ne pas cacher son texte.
  final double? aCote;

  static final _presents = <_SousLeMotState>{};

  /// À quelle distance du bas de l'écran poser le message.
  static double _basDuMot(BuildContext ecran) {
    final zone = ecran.findRenderObject()! as RenderBox;
    final media = MediaQuery.of(ecran);
    return [
      max(media.viewPadding.bottom, media.viewInsets.bottom) + 16,
      for (final p in _presents)
        if (p._visible) p._bas(zone),
    ].reduce(max);
  }

  @override
  State<SousLeMot> createState() => _SousLeMotState();
}

class _SousLeMotState extends State<SousLeMot> {
  @override
  void initState() {
    super.initState();
    SousLeMot._presents.add(this);
  }

  @override
  void dispose() {
    SousLeMot._presents.remove(this);
    super.dispose();
  }

  /// Ni dans un onglet caché, ni sous une autre page, ni sous une feuille.
  bool get _visible {
    if (!TickerMode.valuesOf(context).enabled) return false;
    var route = ModalRoute.of(context);
    while (route != null) {
      final navigateur = route.isCurrent ? route.navigator : null;
      if (navigateur == null) return false;
      route = ModalRoute.of(navigateur.context);
    }
    return true;
  }

  double _bas(RenderBox zone) {
    final moi = context.findRenderObject()! as RenderBox;
    final marge = widget.aCote;
    return widget.ecart +
        (marge != null
            ? moi.size.height + marge
            : zone.size.height -
                moi.localToGlobal(Offset.zero, ancestor: zone).dy);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
