import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/presentation/match_encounter_route.dart';

/// Les derniers matchs contre cet adversaire, toujours sur une seule ligne :
/// la date et le score, dont la couleur dit qui a gagné.
class LigneDeRencontres extends StatelessWidget {
  const LigneDeRencontres(this.rencontres, {super.key});

  final List<MatchEncounter> rencontres;

  static const _entre = 6.0;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(10),
        child: LayoutBuilder(
          builder: (context, c) {
            final n = rencontres.length;
            final large = (c.maxWidth - _entre * (n - 1)) / n;
            return MediaQuery.withClampedTextScaling(
              // Un texte agrandi grandit tant que « 1 – 10 » tient dans sa case.
              maxScaleFactor: math.max(1, large / 52),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: _entre,
                  children: [
                    for (final r in rencontres)
                      Expanded(child: _case(context, r)),
                  ],
                ),
              ),
            );
          },
        ),
      );

  Widget _case(BuildContext context, MatchEncounter r) {
    final ecart = r.ownScore - r.opponentScore;
    final (couleur, mot) = ecart > 0
        ? (NuitCouleurs.gagne, 'Victoire')
        : ecart == 0
            ? (NuitCouleurs.nul, 'Nul')
            : (NuitCouleurs.perdu, 'Défaite');
    final route = matchEncounterRoute(
      encounterId: r.id,
      isHistorical: r.isHistorical,
    );
    final ouvre = route == null ? null : () => context.push(route);
    final date = r.date;
    final score = r.scoreLabel.replaceAll('–', ' – ');
    return Semantics(
      container: true,
      button: ouvre != null,
      // Le résultat n'est plus écrit : il reste dit à qui n'en voit pas la
      // couleur.
      label: [
        if (date != null) nuitJourEnMots(date.toClub(), annee: true),
        score,
        mot,
      ].join(', '),
      hint: ouvre == null ? null : 'Ouvrir ce match',
      excludeSemantics: true,
      onTap: ouvre,
      child: NuitAppui(
        onTap: ouvre,
        echelle: .95,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: NuitCouleurs.sol,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (date != null)
                Text(
                  AppFormats.date(date),
                  style: NuitTexte.petit.copyWith(height: 18 / 15),
                ),
              // « 10 – 10 » sur un tout petit téléphone : il se serre un peu.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  score,
                  style: NuitTexte.grand.enFort
                      .copyWith(color: couleur, height: 29 / 24),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
