import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';

/// Tous les choix d'un trait : un curseur pour ce qui se mesure, des ronds pour
/// une couleur, une petite image pour le reste.
class ChoixAvatar extends StatelessWidget {
  const ChoixAvatar({
    required this.trait,
    required this.avatar,
    required this.onChange,
    this.titre = false,
    super.key,
  });

  final TraitAvatar trait;
  final Avatar avatar;
  final ValueChanged<Avatar>? onChange;

  /// Le nom du trait au-dessus, quand il y en a plusieurs à la suite.
  final bool titre;

  /// L'image d'une valeur, faite par `docs/refonte/sources/avatars`.
  static String image(TraitAvatar trait, ValeurAvatar v) =>
      'assets/images/avatar/${trait.cle}-'
      '${v.dessin == '' ? 'sans' : v.dessin}.webp';

  static const _curseurs = {
    TraitAvatar.taille,
    TraitAvatar.corpulence,
    TraitAvatar.epaules,
    TraitAvatar.ecart,
  };

  static bool enCouleurs(TraitAvatar t) => t.valeurs.last.teinte != null;

  static bool enImages(TraitAvatar t) =>
      !_curseurs.contains(t) && !enCouleurs(t);

  void _prend(int rang) => onChange?.call(avatar.avec(trait, rang));

  @override
  Widget build(BuildContext context) {
    if (_curseurs.contains(trait)) return _curseur();
    final couleurs = enCouleurs(trait);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NuitMesures.espace,
        0,
        NuitMesures.espace,
        NuitMesures.espace,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (titre)
            Padding(
              padding: const EdgeInsets.fromLTRB(NuitMesures.marge, 4, 0, 8),
              child: Semantics(
                header: true,
                child: Text(trait.nom, style: NuitTexte.texte.enGris),
              ),
            ),
          LayoutBuilder(
            builder: (context, c) {
              const ecart = 8.0;
              // Une case garde la place de son mot, même en grand texte.
              final mini = 78 * MediaQuery.textScalerOf(context).scale(1);
              final n =
                  ((c.maxWidth + ecart) / (mini + ecart)).floor().clamp(2, 4);
              final cases = [
                for (final (i, v) in trait.valeurs.indexed)
                  _Case(
                    nom: v.nom,
                    // Une teinte de peau se voit, elle ne se nomme pas.
                    ecrit: trait != TraitAvatar.peau,
                    choisi: avatar[trait] == i,
                    onTap: onChange == null ? null : () => _prend(i),
                    child: couleurs
                        ? _Rond(_teinte(v))
                        : Image.asset(
                            image(trait, v),
                            height: 76,
                            gaplessPlayback: true,
                            excludeFromSemantics: true,
                          ),
                  ),
              ];
              return Column(
                children: [
                  for (var r = 0; r < cases.length; r += n) ...[
                    if (r > 0) const SizedBox(height: ecart),
                    // Un nom sur deux lignes agrandit toute sa rangée.
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var k = r; k < r + n; k++) ...[
                            if (k > r) const SizedBox(width: ecart),
                            Expanded(
                              child: k < cases.length
                                  ? cases[k]
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// « Comme les cheveux » montre la couleur des cheveux.
  Color? _teinte(ValeurAvatar v) =>
      v.teinte ??
      (trait == TraitAvatar.barbeCouleur
          ? avatar.valeur(TraitAvatar.cheveux).teinte
          : null);

  Widget _curseur() {
    final noms = [for (final v in trait.valeurs) v.nom];
    return NuitBulle(
      titre: trait.nom,
      droite: noms[avatar[trait]],
      child: Semantics(
        label: trait.nom,
        child: Slider(
          key: ValueKey(trait),
          value: avatar[trait].toDouble(),
          max: noms.length - 1.0,
          divisions: noms.length - 1,
          activeColor: NuitCouleurs.rouge,
          inactiveColor: NuitCouleurs.bord,
          semanticFormatterCallback: (v) => noms[v.round()],
          onChanged: onChange == null ? null : (v) => _prend(v.round()),
        ),
      ),
    );
  }
}

/// Sans couleur : on n'en met pas.
class _Rond extends StatelessWidget {
  const _Rond(this.teinte);

  final Color? teinte;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 64,
        child: Center(
          child: teinte == null
              ? const Icon(
                  NuitIcones.interdit,
                  size: 40,
                  color: NuitCouleurs.gris,
                )
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: teinte,
                    shape: BoxShape.circle,
                    border: Border.all(color: NuitCouleurs.trait, width: 1.5),
                  ),
                  child: const SizedBox.square(dimension: 44),
                ),
        ),
      );
}

class _Case extends StatelessWidget {
  const _Case({
    required this.nom,
    required this.choisi,
    required this.onTap,
    required this.child,
    this.ecrit = true,
  });

  final String nom;
  final bool ecrit;
  final bool choisi;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        selected: choisi,
        label: nom,
        child: NuitAppui(
          rayon: 18,
          onTap: onTap,
          child: ExcludeSemantics(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.fromLTRB(4, 4, 4, ecrit ? 7 : 4),
              decoration: BoxDecoration(
                color: choisi ? NuitCouleurs.rouge : NuitTeinte.ardoise.fond,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    alignment: Alignment.center,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: NuitTeinte.ardoise.fond,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: child,
                  ),
                  if (ecrit) ...[
                    const SizedBox(height: 4),
                    Text(
                      nom,
                      textAlign: TextAlign.center,
                      style: choisi
                          ? NuitTexte.petit.enDemi.copyWith(color: Colors.white)
                          : NuitTexte.petit,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
}
