import 'package:flutter/material.dart';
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
    super.key,
  });

  /// -1 : aucun onglet allumé.
  final int choisi;
  final bool stats;

  /// D'autres onglets que ceux de l'équipe : le poste de contrôle.
  final List<(IconData, String)>? rubriques;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final onglets = rubriques ??
        [
          (NuitIcones.home, 'Accueil'),
          (NuitIcones.calendarMonth, 'Calendrier'),
          if (stats) (NuitIcones.barChart, 'Stats'),
        ];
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
