import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit_icones.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';

/// Une seule façon de montrer ce qui est choisi : le rouge plein.
/// [dedans] : le même choix, à l'intérieur d'une bulle.
class NuitOnglets<T> extends StatelessWidget {
  const NuitOnglets({
    required List<(T, String)> choix,
    required this.valeur,
    required this.onChange,
    this.dedans = false,
    this.nom,
    super.key,
  })  : textes = choix,
        contenus = null;

  /// Le même choix, avec un contenu fait ailleurs (un texte et son nombre…).
  const NuitOnglets.libre({
    required List<(T, Widget)> choix,
    required this.valeur,
    required this.onChange,
    this.dedans = false,
    this.nom,
    super.key,
  })  : contenus = choix,
        textes = null;

  final List<(T, String)>? textes;
  final List<(T, Widget)>? contenus;
  final T? valeur;
  final ValueChanged<T>? onChange;
  final bool dedans;
  final String? nom;

  @override
  Widget build(BuildContext context) {
    final choix = contenus ??
        [
          for (final (k, t) in textes!)
            (k, Text(t, textAlign: TextAlign.center))
        ];
    final n = choix.length;
    final i = choix.indexWhere((c) => c.$1 == valeur);
    final h = Container(
      padding: EdgeInsets.symmetric(horizontal: dedans ? 4 : 5),
      decoration: BoxDecoration(
        color: dedans ? NuitCouleurs.sol : NuitTeinte.ardoise.fond,
        borderRadius: BorderRadius.circular(dedans ? 26 : 25),
      ),
      child: Stack(
        children: [
          if (i >= 0)
            Positioned.fill(
              child: AnimatedAlign(
                alignment: Alignment(n == 1 ? 0 : -1 + 2 * i / (n - 1), 0),
                duration: NuitMouvement.dureeDe(context),
                curve: NuitMouvement.ressort,
                child: FractionallySizedBox(
                  widthFactor: 1 / n,
                  heightFactor: 1,
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: dedans ? 4 : 5),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: NuitCouleurs.rouge,
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (k, t) in choix)
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: true,
                      inMutuallyExclusiveGroup: true,
                      selected: k == valeur,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(25),
                        highlightColor: Colors.transparent,
                        onTap: onChange == null ? null : () => onChange!(k),
                        child: Container(
                          constraints: BoxConstraints(
                            minHeight: dedans ? 52 : 50,
                          ),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: DefaultTextStyle(
                            textAlign: TextAlign.center,
                            style: k == valeur
                                ? NuitTexte.texte.enDemi
                                    .copyWith(color: Colors.white)
                                : NuitTexte.texte.enGris,
                            child: t,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    final o = Semantics(container: true, label: nom, child: h);
    return dedans
        ? o
        : Padding(
            padding: const EdgeInsets.fromLTRB(
              NuitMesures.espace,
              0,
              NuitMesures.espace,
              NuitMesures.espace,
            ),
            child: o,
          );
  }
}

/// Un bouton noir qui passe au rouge quand il est choisi.
class NuitTuile extends StatelessWidget {
  const NuitTuile({
    required this.choisi,
    required this.onTap,
    this.texte,
    this.child,
    super.key,
  });

  final bool choisi;
  final VoidCallback? onTap;
  final String? texte;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        selected: choisi,
        child: Opacity(
          opacity: onTap == null ? .42 : 1,
          child: Material(
            color: choisi ? NuitCouleurs.rouge : NuitCouleurs.sol,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 50),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                alignment: Alignment.center,
                child: child ??
                    Text(
                      texte ?? '',
                      textAlign: TextAlign.center,
                      style: NuitTexte.texte,
                    ),
              ),
            ),
          ),
        ),
      );
}

/// Une case à cocher (ou ronde, s'il n'y a qu'une réponse) : toute la ligne se
/// touche.
class NuitCoche extends StatelessWidget {
  const NuitCoche({
    required this.texte,
    required this.valeur,
    required this.onChange,
    this.ronde = false,
    this.dit,
    this.marge = 0,
    this.avant,
    super.key,
  });

  final String texte;

  /// De chaque côté : `NuitMesures.marge` quand la ligne touche les bords de
  /// sa bulle, dans [NuitLignes].
  final double marge;

  /// Une photo, avant le texte.
  final Widget? avant;
  final String? dit;
  final bool valeur;
  final bool ronde;
  final ValueChanged<bool>? onChange;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          checked: valeur,
          inMutuallyExclusiveGroup: ronde,
          enabled: onChange != null,
          child: InkWell(
            onTap: onChange == null ? null : () => onChange!(!valeur),
            child: Opacity(
              opacity: onChange == null ? .42 : 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 50),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 6, horizontal: marge),
                  child: Row(
                    children: [
                      if (avant != null) ...[
                        avant!,
                        const SizedBox(width: 12),
                      ],
                      Expanded(child: _Mots(texte, dit)),
                      const SizedBox(width: 12),
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: valeur ? NuitCouleurs.rouge : null,
                          border: valeur
                              ? null
                              : Border.all(color: NuitCouleurs.bord, width: 2),
                          borderRadius: BorderRadius.circular(ronde ? 13 : 8),
                        ),
                        child: AnimatedScale(
                          scale: valeur ? 1 : 0,
                          duration: NuitMouvement.dureeDe(context),
                          curve: NuitMouvement.ressort,
                          child: const Icon(
                            NuitIcones.check,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Un interrupteur : toute la ligne se touche.
class NuitInterrupteur extends StatelessWidget {
  const NuitInterrupteur({
    required this.texte,
    required this.valeur,
    required this.onChange,
    this.dit,
    this.marge = 0,
    this.aide,
    super.key,
  });

  final String texte;

  /// De chaque côté : `NuitMesures.marge` quand la ligne touche les bords de
  /// sa bulle, dans [NuitLignes].
  final double marge;
  final String? dit;

  /// Une aide faite ailleurs, sous le texte.
  final Widget? aide;
  final bool valeur;
  final ValueChanged<bool>? onChange;

  @override
  Widget build(BuildContext context) {
    final duree = NuitMouvement.dureeDe(context);
    return MergeSemantics(
      child: Semantics(
        toggled: valeur,
        enabled: onChange != null,
        child: InkWell(
          onTap: onChange == null ? null : () => onChange!(!valeur),
          child: Opacity(
            opacity: onChange == null ? .42 : 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 50),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 6, horizontal: marge),
                child: Row(
                  children: [
                    Expanded(child: _Mots(texte, dit, aide)),
                    const SizedBox(width: 12),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 48,
                      height: 28,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: valeur ? NuitCouleurs.rouge : NuitCouleurs.sol,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: AnimatedAlign(
                        duration: duree,
                        curve: NuitMouvement.ressort,
                        alignment: valeur
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: valeur ? Colors.white : NuitCouleurs.gris,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Mots extends StatelessWidget {
  const _Mots(this.texte, this.dit, [this.aide]);

  final String texte;
  final String? dit;
  final Widget? aide;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(texte, style: NuitTexte.texte),
          if (dit != null) Text(dit!, style: NuitTexte.petit.enGris),
          if (aide != null) aide!,
        ],
      );
}
