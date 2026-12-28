import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit_boutons.dart';
import 'package:petit_filet/core/nuit/nuit_icones.dart';
import 'package:petit_filet/core/nuit/nuit_messages.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';

/// Le menu du bas : la pastille rouge glisse sous l'onglet ouvert.
class NuitMenu extends StatelessWidget {
  const NuitMenu({
    required this.choisi,
    required this.onChange,
    this.stats = true,
    this.rubriques,
    this.cote,
    super.key,
  });

  /// -1 : aucun onglet allumé.
  final int choisi;
  final bool stats;

  /// D'autres onglets que ceux de l'équipe : le poste de contrôle.
  final List<(IconData, String)>? rubriques;
  final ValueChanged<int> onChange;

  /// Sa largeur quand il est sur le côté. Sinon, il est en bas.
  final double? cote;

  @override
  Widget build(BuildContext context) {
    final onglets = rubriques ??
        [
          (NuitIcones.home, 'Accueil'),
          (NuitIcones.calendarMonth, 'Calendrier'),
          if (stats) (NuitIcones.barChart, 'Stats'),
        ];
    if (cote != null) {
      return _MenuCote(
        onglets: onglets,
        choisi: choisi,
        onChange: onChange,
        largeur: cote!,
      );
    }
    final n = onglets.length;
    final allume = choisi >= 0 && choisi < n;
    return SousLeMot(
      ecart: 16,
      child: Material(
        color: NuitTeinte.ardoise.fond,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Stack(
              children: [
                if (allume)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 7,
                    height: 32,
                    child: AnimatedAlign(
                      alignment: Alignment(-1 + 2 * choisi / (n - 1), 0),
                      duration: NuitMouvement.dureeDe(context),
                      curve: NuitMouvement.ressort,
                      child: FractionallySizedBox(
                        widthFactor: 1 / n,
                        child: Center(
                          child: Container(
                            width: 60,
                            height: 32,
                            decoration: BoxDecoration(
                              color: NuitCouleurs.rouge,
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    for (final (i, (icone, nom)) in onglets.indexed)
                      Expanded(
                        child: Semantics(
                          container: true,
                          button: true,
                          selected: i == choisi,
                          child: InkWell(
                            highlightColor: Colors.transparent,
                            onTap: () => onChange(i),
                            child: Padding(
                              padding: const EdgeInsets.only(top: 7, bottom: 5),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    height: 32,
                                    child: Icon(
                                      icone,
                                      size: 25,
                                      color: i == choisi
                                          ? Colors.white
                                          : NuitCouleurs.gris,
                                    ),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 3),
                                        child: Text(
                                          nom,
                                          maxLines: 1,
                                          style: i == choisi
                                              ? NuitTexte.petit.enDemi
                                                  .copyWith(color: Colors.white)
                                              : NuitTexte.petit.enGris,
                                        )),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Le menu sur le côté : l'icône et le mot sur une ligne, ou l'un sous l'autre
/// quand il est étroit.
class _MenuCote extends StatelessWidget {
  const _MenuCote({
    required this.onglets,
    required this.choisi,
    required this.onChange,
    required this.largeur,
  });

  final List<(IconData, String)> onglets;
  final int choisi;
  final ValueChanged<int> onChange;
  final double largeur;

  @override
  Widget build(BuildContext context) {
    final etroit = largeur < 160;
    return Material(
      color: NuitTeinte.ardoise.fond,
      child: SizedBox(
        width: largeur,
        height: double.infinity,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: etroit ? 14 : 18),
                child: Image.asset(
                  'assets/images/petit_filet_logo.webp',
                  height: etroit ? 38 : 48,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
              for (final (i, (icone, nom)) in onglets.indexed)
                Semantics(
                  container: true,
                  button: true,
                  selected: i == choisi,
                  child: etroit
                      ? _Etroit(icone, nom, i == choisi, () => onChange(i))
                      : _Large(icone, nom, i == choisi, () => onChange(i)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Large extends StatelessWidget {
  const _Large(this.icone, this.nom, this.choisi, this.onTap);

  final IconData icone;
  final String nom;
  final bool choisi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
        child: NuitAppui(
          onTap: onTap,
          rayon: 25,
          child: AnimatedContainer(
            duration: NuitMouvement.dureeDe(
              context,
              const Duration(milliseconds: 180),
            ),
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: choisi
                  ? NuitCouleurs.rouge
                  : NuitCouleurs.rouge.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(25),
            ),
            child: Row(
              children: [
                Icon(
                  icone,
                  size: 25,
                  color: choisi ? Colors.white : NuitCouleurs.gris,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    nom,
                    style: choisi
                        ? NuitTexte.texte.copyWith(color: Colors.white)
                        : NuitTexte.texte.enGris,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _Etroit extends StatelessWidget {
  const _Etroit(this.icone, this.nom, this.choisi, this.onTap);

  final IconData icone;
  final String nom;
  final bool choisi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => NuitAppui(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 7, 4, 7),
          child: Column(
            children: [
              AnimatedContainer(
                duration: NuitMouvement.dureeDe(
                  context,
                  const Duration(milliseconds: 180),
                ),
                width: 60,
                height: 32,
                decoration: BoxDecoration(
                  color: choisi
                      ? NuitCouleurs.rouge
                      : NuitCouleurs.rouge.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  icone,
                  size: 25,
                  color: choisi ? Colors.white : NuitCouleurs.gris,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  nom,
                  maxLines: 1,
                  style: choisi
                      ? NuitTexte.petit.enDemi.copyWith(color: Colors.white)
                      : NuitTexte.petit.enGris,
                ),
              ),
            ],
          ),
        ),
      );
}
