import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit_boutons.dart';
import 'package:petit_filet/core/nuit/nuit_icones.dart';
import 'package:petit_filet/core/nuit/nuit_messages.dart';
import 'package:petit_filet/core/nuit/nuit_place.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';
import 'package:petit_filet/core/nuit/passage_match_nuit.dart';

/// Une page : son titre, son contenu qui défile, et son bouton principal en
/// bas, sous le pouce.
class NuitPage extends StatefulWidget {
  const NuitPage({
    required this.titre,
    this.enfants = const [],
    this.corps,
    this.fixe,
    this.retour = true,
    this.surRetour,
    this.actions = const [],
    this.bas,
    this.centre = false,
    this.surTire,
    this.defilement,
    this.large = false,
    this.fondu = true,
    super.key,
  });

  final String titre;

  /// Le contenu, l'un sous l'autre. [corps] le remplace pour une longue liste.
  final List<Widget> enfants;
  final Widget? corps;

  /// Reste sous le titre pendant que le contenu défile.
  final Widget? fixe;

  /// La flèche : une page qu'on a ouverte. Sinon, l'accueil d'un onglet.
  final bool retour;
  final VoidCallback? surRetour;
  final List<Widget> actions;
  final Widget? bas;

  /// Au milieu, quand le contenu est plus court que l'écran.
  final bool centre;

  /// Tirer vers le bas pour relire.
  final RefreshCallback? surTire;
  final ScrollController? defilement;

  /// Prend toute la place d'un grand écran, au lieu d'une largeur de lecture.
  /// Une page avec des [ADroite] la prend toujours.
  final bool large;

  /// Ce qui défile s'efface sous le titre.
  final bool fondu;

  @override
  State<NuitPage> createState() => _NuitPageState();
}

class _NuitPageState extends State<NuitPage> {
  bool _defile = false;

  bool _surDefile(ScrollNotification n) {
    if (n.metrics.axis == Axis.vertical && n.depth == 0) {
      final d = n.metrics.pixels > 3;
      if (d != _defile) setState(() => _defile = d);
    }
    return false;
  }

  void _reviens() {
    if (widget.surRetour != null) return widget.surRetour!();
    final router = GoRouter.maybeOf(context);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).maybePop();
    } else {
      router?.go('/accueil');
    }
  }

  bool get _aDeuxColonnes => widget.enfants.any((w) => w is ADroite);

  /// Le bouton du bas passe sous la colonne de droite.
  bool _surDeux(BuildContext context) =>
      _aDeuxColonnes && NuitPlace.deuxPour(context);

  /// Une bulle qui a une clé garde ce qu'on y a commencé quand la fenêtre
  /// change de taille.
  final _cles = <Key, GlobalKey>{};

  Widget _garde(Widget w) => w.key == null
      ? w
      : KeyedSubtree(key: _cles.putIfAbsent(w.key!, GlobalKey.new), child: w);

  List<Widget> _contenu(bool deux) => !deux
      ? _aDeuxColonnes
          ? [for (final w in widget.enfants) _garde(w)]
          : widget.enfants
      : [
          NuitColonnes(
            gauche: [
              for (final w in widget.enfants)
                if (w is! ADroite) _garde(w),
            ],
            droite: [
              for (final w in widget.enfants)
                if (w is ADroite) _garde(w),
              if (widget.bas != null) NuitBas(child: widget.bas!),
            ],
          ),
        ];

  @override
  Widget build(BuildContext context) {
    final deux = _surDeux(context);
    final bas = deux ? null : widget.bas;
    Widget corps = widget.corps ??
        LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            controller: widget.defilement,
            physics: widget.surTire == null
                ? null
                : const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: Column(
                mainAxisAlignment: widget.centre
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _contenu(deux),
              ),
            ),
          ),
        );
    if (widget.surTire != null) {
      corps = RefreshIndicator(
        color: Colors.white,
        backgroundColor: NuitCouleurs.rouge,
        onRefresh: widget.surTire!,
        child: corps,
      );
    }
    return Scaffold(
      // Pendant le passage de l'accueil à la fiche, on voit l'accueil dessous.
      backgroundColor:
          PorteeNuit.enRouteDe(context) ? Colors.transparent : NuitCouleurs.sol,
      body: SafeArea(
        bottom: false,
        child: NuitAuMilieu(
          largeur: widget.large || _aDeuxColonnes
              ? NuitPlace.maximum(context)
              : NuitMesures.largeurMax,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Ni retour, ni titre, ni bouton : pas de bandeau vide.
              if (widget.retour ||
                  widget.titre.isNotEmpty ||
                  widget.actions.isNotEmpty)
                MorceauNuit(PieceNuit.entete, child: _entete()),
              if (widget.fixe != null) widget.fixe!,
              Expanded(
                child: MorceauNuit(
                  PieceNuit.corps,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      NotificationListener<ScrollNotification>(
                        onNotification: _surDefile,
                        child: corps,
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: 16,
                        child: IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: _defile && widget.fondu ? 1 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: const _Fondu(versLeBas: true),
                          ),
                        ),
                      ),
                      if (bas != null)
                        const Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: 18,
                          child: IgnorePointer(child: _Fondu(versLeBas: false)),
                        ),
                    ],
                  ),
                ),
              ),
              if (bas != null) NuitBas(child: bas),
            ],
          ),
        ),
      ),
    );
  }

  Widget _entete() => Padding(
        padding: const EdgeInsets.only(right: NuitMesures.espace + 4),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              if (widget.retour)
                Padding(
                  padding: const EdgeInsets.only(left: 11),
                  child: NuitIcone(
                    NuitIcones.retour,
                    nom: 'Retour',
                    onTap: _reviens,
                  ),
                )
              else
                const SizedBox(width: NuitMesures.espace + NuitMesures.marge),
              Expanded(
                child: Semantics(
                  header: true,
                  // Un mot seul rétrécit au lieu de se couper en deux.
                  child: widget.titre.contains(RegExp('[ -]'))
                      ? Text(widget.titre, style: NuitTexte.grand)
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(widget.titre, style: NuitTexte.grand),
                        ),
                ),
              ),
              for (final a in widget.actions) ...[const SizedBox(width: 4), a],
            ],
          ),
        ),
      );
}

/// Le bouton principal d'une page, qui reste en bas.
class NuitBas extends StatelessWidget {
  const NuitBas({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            NuitMesures.espace,
            0,
            NuitMesures.espace,
            NuitMesures.espace,
          ),
          child: SousLeMot(
            ecart: 6,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: NuitTeinte.ardoise.fond,
                borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
              ),
              child: child,
            ),
          ),
        ),
      );
}

class _Fondu extends StatelessWidget {
  const _Fondu({required this.versLeBas});

  final bool versLeBas;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: versLeBas ? Alignment.topCenter : Alignment.bottomCenter,
            end: versLeBas ? Alignment.bottomCenter : Alignment.topCenter,
            colors: [
              NuitCouleurs.sol,
              NuitCouleurs.sol.withValues(alpha: 0),
            ],
          ),
        ),
      );
}
