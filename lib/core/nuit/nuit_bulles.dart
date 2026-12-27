import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:petit_filet/core/nuit/nuit_boutons.dart';
import 'package:petit_filet/core/nuit/nuit_equilibre.dart';
import 'package:petit_filet/core/nuit/nuit_icones.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';

/// Une bulle par sujet, avec un bandeau plus clair en haut.
class NuitBulle extends StatelessWidget {
  const NuitBulle({
    required this.child,
    this.titre,
    this.droite,
    this.teinte = NuitTeinte.ardoise,
    this.interieur = EdgeInsets.zero,
    this.dehors = const EdgeInsets.fromLTRB(
      NuitMesures.espace,
      0,
      NuitMesures.espace,
      NuitMesures.espace,
    ),
    super.key,
  });

  final String? titre;

  /// Un mot à droite du titre, dans le bandeau.
  final String? droite;
  final NuitTeinte teinte;
  final EdgeInsets interieur;
  final EdgeInsets dehors;
  final Widget child;

  /// La marge d'un texte ou d'un formulaire dans une bulle.
  static const dans = EdgeInsets.fromLTRB(
    NuitMesures.marge,
    12,
    NuitMesures.marge,
    14,
  );

  @override
  Widget build(BuildContext context) => Padding(
        padding: dehors,
        child: Material(
          color: teinte.fond,
          borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (titre != null)
                NuitBandeau(titre: titre!, droite: droite, teinte: teinte),
              Padding(padding: interieur, child: child),
            ],
          ),
        ),
      );
}

class NuitBandeau extends StatelessWidget {
  const NuitBandeau({
    required this.titre,
    this.droite,
    this.teinte = NuitTeinte.ardoise,
    super.key,
  });

  final String titre;
  final String? droite;
  final NuitTeinte teinte;

  @override
  Widget build(BuildContext context) => Container(
        color: teinte.bandeau,
        padding: const EdgeInsets.symmetric(
          horizontal: NuitMesures.marge,
          vertical: 7,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(titre, style: NuitTexte.petit.enDemi),
              ),
            ),
            if (droite != null) ...[
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .45,
                ),
                child: Text(
                  droite!,
                  textAlign: TextAlign.right,
                  style: NuitTexte.petit,
                ),
              ),
            ],
          ],
        ),
      );
}

/// Une bulle qu'on ouvre et qu'on referme en touchant son titre.
class NuitBullePliable extends StatefulWidget {
  const NuitBullePliable({
    required this.titre,
    required this.child,
    this.avant,
    this.droite,
    this.ouverte = false,
    this.teinte = NuitTeinte.ardoise,
    this.surOuverture,
    super.key,
  });

  final String titre;
  final Widget? avant;
  final String? droite;
  final bool ouverte;
  final NuitTeinte teinte;
  final ValueChanged<bool>? surOuverture;
  final Widget child;

  @override
  State<NuitBullePliable> createState() => _NuitBullePliableState();
}

class _NuitBullePliableState extends State<NuitBullePliable> {
  late bool _ouverte = widget.ouverte;

  void _bascule() {
    setState(() => _ouverte = !_ouverte);
    widget.surOuverture?.call(_ouverte);
  }

  @override
  Widget build(BuildContext context) {
    final duree =
        NuitMouvement.dureeDe(context, const Duration(milliseconds: 350));
    final style =
        NuitCadreMatch.present(context) ? NuitTexte.petit : NuitTexte.texte;
    return NuitBulle(
      teinte: widget.teinte,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            button: true,
            header: true,
            expanded: _ouverte,
            child: InkWell(
              onTap: _bascule,
              child: Container(
                color: widget.teinte.bandeau,
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.fromLTRB(14, 4, 10, 4),
                child: Row(
                  children: [
                    if (widget.avant != null) ...[
                      widget.avant!,
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(widget.titre, style: style.enDemi),
                    ),
                    if (widget.droite != null)
                      Text(widget.droite!, style: style),
                    const SizedBox(width: 6),
                    AnimatedRotation(
                      turns: _ouverte ? .5 : 0,
                      duration: duree,
                      curve: NuitMouvement.doux,
                      child: const Icon(NuitIcones.bas, size: 24),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ClipRect(
            child: AnimatedAlign(
              alignment: Alignment.topCenter,
              heightFactor: _ouverte ? 1 : 0,
              duration: duree,
              curve: NuitMouvement.doux,
              child: Visibility(
                visible: _ouverte,
                maintainState: true,
                maintainAnimation: true,
                maintainSize: true,
                child: SizedBox(width: double.infinity, child: widget.child),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Des lignes séparées par un trait fin.
class NuitLignes extends StatelessWidget {
  const NuitLignes(this.lignes, {super.key});

  final List<Widget> lignes;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, l) in lignes.indexed) ...[
            if (i > 0) const Divider(height: 1),
            l,
          ],
        ],
      );
}

/// Les mêmes lignes dans une feuille : elles vont presque jusqu'au bord.
class NuitLignesFeuille extends StatelessWidget {
  const NuitLignesFeuille(this.lignes, {super.key});

  final List<Widget> lignes;

  @override
  Widget build(BuildContext context) => _Deborde(
        marge: NuitMesures.marge,
        child: NuitLignes(lignes),
      );
}

/// Déborde de [marge] de chaque côté de sa place.
class _Deborde extends SingleChildRenderObjectWidget {
  const _Deborde({required this.marge, required super.child});

  final double marge;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenduDeborde(marge);

  @override
  void updateRenderObject(BuildContext context, _RenduDeborde renderObject) {
    renderObject.marge = marge;
  }
}

class _RenduDeborde extends RenderShiftedBox {
  _RenduDeborde(this._marge) : super(null);

  double _marge;
  set marge(double v) {
    if (v == _marge) return;
    _marge = v;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final l = constraints.maxWidth;
    child!.layout(
      BoxConstraints.tightFor(width: l + 2 * _marge),
      parentUsesSize: true,
    );
    (child!.parentData! as BoxParentData).offset = Offset(-_marge, 0);
    size = constraints.constrain(Size(l, child!.size.height));
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      child!.getMinIntrinsicHeight(width + 2 * _marge);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      child!.getMaxIntrinsicHeight(width + 2 * _marge);

  // Le doigt compte aussi dans la partie qui déborde.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      hitTestChildren(result, position: position);
}

/// Une ligne : son icône, son nom, une précision dessous, son état à droite.
/// Le chevron veut dire « ça ouvre quelque chose ».
class NuitLigne extends StatelessWidget {
  const NuitLigne({
    required this.nom,
    this.icone,
    this.avant,
    this.dit,
    this.etat,
    this.apres,
    this.onTap,
    this.chevron,
    this.iconeFin = NuitIcones.suiv,
    this.occupe = false,
    this.couleurEtat = NuitCouleurs.gris,
    this.etatFort = false,
    super.key,
  });

  final IconData? icone;

  /// À la place de l'icône : une photo, un écusson.
  final Widget? avant;
  final String nom;
  final String? dit;
  final String? etat;
  final Color couleurEtat;

  /// Un prix, un total : en gras.
  final bool etatFort;

  /// À la fin de la ligne, à la place du chevron.
  final Widget? apres;
  final VoidCallback? onTap;

  /// Par défaut : une ligne qui se touche en porte un.
  final bool? chevron;
  final IconData iconeFin;
  final bool occupe;

  @override
  Widget build(BuildContext context) {
    final montre = apres == null && (chevron ?? onTap != null);
    final h = Container(
      constraints: const BoxConstraints(minHeight: 54),
      padding: EdgeInsets.fromLTRB(
        NuitMesures.marge,
        8,
        montre ? 9 : NuitMesures.marge,
        8,
      ),
      child: Row(
        children: [
          if (avant != null) avant! else if (icone != null) Icon(icone),
          if (avant != null || icone != null) const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nom, style: NuitTexte.texte),
                if (dit != null) Text(dit!, style: NuitTexte.petit.enGris),
              ],
            ),
          ),
          if (etat != null) ...[
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .4,
              ),
              child: Text(
                etat!,
                textAlign: TextAlign.right,
                style: (etatFort ? NuitTexte.texte.enFort : NuitTexte.texte)
                    .copyWith(color: couleurEtat),
              ),
            ),
          ],
          if (apres != null) ...[const SizedBox(width: 12), apres!],
          if (montre) ...[
            const SizedBox(width: 12),
            if (occupe)
              const NuitAttend()
            // Le chevron est discret ; une autre icône dit ce qui se passe.
            else if (iconeFin == NuitIcones.suiv)
              Icon(iconeFin, size: 22, color: NuitCouleurs.gris)
            else
              Icon(iconeFin, size: 24, color: NuitCouleurs.encre),
          ],
        ],
      ),
    );
    if (onTap == null) {
      return apres == null ? MergeSemantics(child: h) : h;
    }
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(onTap: occupe ? null : onTap, child: h),
      ),
    );
  }
}

/// Un message : quelque chose à faire (or), ou une simple information
/// (ardoise).
class NuitAvis extends StatelessWidget {
  const NuitAvis({
    required this.texte,
    this.titre,
    this.icone = NuitIcones.alerte,
    this.bouton,
    this.dessous,
    this.or = true,
    this.dehors = const EdgeInsets.fromLTRB(
      NuitMesures.espace,
      0,
      NuitMesures.espace,
      NuitMesures.espace,
    ),
    super.key,
  });

  final String? titre;
  final String texte;
  final IconData icone;

  /// À droite du texte.
  final Widget? bouton;

  /// Sous le texte.
  final Widget? dessous;
  final bool or;
  final EdgeInsets dehors;

  @override
  Widget build(BuildContext context) => NuitBulle(
        teinte: or ? NuitTeinte.or : NuitTeinte.ardoise,
        dehors: dehors,
        interieur: EdgeInsets.fromLTRB(14, 10, bouton == null ? 14 : 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  icone,
                  size: 23,
                  color: or ? NuitCouleurs.ambre : NuitCouleurs.gris,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (titre != null)
                        Text(titre!, style: NuitTexte.texte.enDemi),
                      // Sous un titre, le texte est une précision.
                      Text(
                        texte,
                        style: titre == null
                            ? NuitTexte.texte
                            : NuitTexte.petit.enGris,
                      ),
                    ],
                  ),
                ),
                if (bouton != null) ...[const SizedBox(width: 10), bouton!],
              ],
            ),
            if (dessous != null) ...[const SizedBox(height: 10), dessous!],
          ],
        ),
      );
}

/// Comment la maquette d'un écran écrit sa bulle seule.
enum NuitTon {
  /// Un grand titre, puis une phrase grise.
  gris,

  /// Un grand titre, puis une phrase claire.
  clair,

  /// Un titre à la taille de la phrase, claire, juste dessous.
  petit,
}

/// Rien à montrer, une panne : une phrase, ce qu'on peut faire, un bouton.
class NuitSeule extends StatelessWidget {
  const NuitSeule({
    required this.titre,
    this.icone,
    this.texte,
    this.bouton,
    this.ton = NuitTon.gris,
    this.ecart = 14,
    super.key,
  });

  const NuitSeule.attend({this.titre = 'Un instant…', super.key})
      : icone = null,
        texte = null,
        bouton = null,
        ton = NuitTon.gris,
        ecart = 14;

  final IconData? icone;
  final String titre;
  final String? texte;
  final Widget? bouton;
  final NuitTon ton;

  /// Entre la phrase et le bouton.
  final double ecart;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: NuitBulle(
          interieur: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
          child: Column(
            children: [
              if (icone == null)
                const NuitAttend(taille: 30)
              else
                Icon(icone, size: 30),
              const SizedBox(height: 8),
              Text(
                titre,
                style: ton == NuitTon.petit
                    ? NuitTexte.texte.enDemi
                    : NuitTexte.grand,
                textAlign: TextAlign.center,
              ),
              if (texte != null) ...[
                if (ton != NuitTon.petit) const SizedBox(height: 6),
                NuitEquilibre(
                  child: Text(
                    texte!,
                    style: ton == NuitTon.gris
                        ? NuitTexte.texte.enGris
                        : NuitTexte.texte,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              if (bouton != null) ...[
                SizedBox(height: ecart),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 200),
                  child: IntrinsicWidth(child: bouton),
                ),
              ],
            ],
          ),
        ),
      );
}
