import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/presentation/match_encounter_route.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/features/predictions/data/predictions_repository.dart';

/// « 9h45 » : une heure dans une phrase, sans zéro devant.
String _heure(DateTime d) {
  final h = nuitHeure(d);
  return h.startsWith('0') ? h.substring(1) : h;
}

/// Ton prono, dans le nouveau design : le score, les points à gagner, un seul
/// bouton. Le dessin seulement : la saisie et l'envoi restent dans la carte.
class PronoNuit extends StatelessWidget {
  const PronoNuit({
    required this.item,
    required this.nous,
    required this.eux,
    required this.etat,
    required this.touche,
    required this.change,
    required this.modifiable,
    required this.enregistre,
    required this.surScore,
    required this.surEnregistre,
    this.raison,
    super.key,
  });

  final MatchPredictionItem item;
  final int nous;
  final int eux;
  final String etat;

  /// Un score a été touché ici, même s'il est revenu au point de départ.
  final bool touche;

  /// Le score affiché n'est pas celui qui est enregistré.
  final bool change;
  final bool modifiable;
  final bool enregistre;

  /// Pourquoi on ne peut pas (ou plus) pronostiquer.
  final String? raison;
  final void Function({int? nous, int? eux}) surScore;
  final VoidCallback surEnregistre;

  static String score(MatchPredictionItem item, int nous, int eux) =>
      (item.isHome ? '$nous – $eux' : '$eux – $nous').replaceAll(' ', '\u00A0');

  bool get _montre => touche || item.isFilled;

  @override
  Widget build(BuildContext context) {
    final ok = etat == 'Enregistré';
    final club = _Equipe(
      ClubIdentity.name,
      nous,
      (v) => surScore(nous: v),
      const Key('prono-nous'),
    );
    final adversaire = _Equipe(
      item.opponentName,
      eux,
      (v) => surScore(eux: v),
      const Key('prono-eux'),
    );
    final (gauche, droite) =
        item.isHome ? (club, adversaire) : (adversaire, club);
    return NuitBulle(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: NuitTeinte.ardoise.bandeau,
            padding: const EdgeInsets.fromLTRB(14, 7, 14, 7),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text('Ton prono', style: NuitTexte.petit.enDemi),
                  ),
                ),
                NuitRoule(
                  texte: etat,
                  style: NuitTexte.petit.copyWith(
                    color: ok ? const Color(0xFF8FF0BF) : Colors.white,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: _nom(gauche.nom)),
                    const SizedBox(width: 20),
                    Expanded(child: _nom(droite.nom)),
                  ],
                ),
                Row(
                  children: [
                    Expanded(child: _compte(gauche)),
                    SizedBox(
                      width: 20,
                      child: Text(
                        '–',
                        textAlign: TextAlign.center,
                        style: NuitTexte.texte.enGris,
                      ),
                    ),
                    Expanded(child: _compte(droite)),
                  ],
                ),
              ],
            ),
          ),
          // Club sans cotes : chaque résultat vaut 1, inutile de l'afficher.
          if (!ClubRules.oddsDisabled) _points(),
          Padding(
            padding: EdgeInsets.fromLTRB(10, 12, 10, raison == null ? 8 : 10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 50),
              child: _pied(),
            ),
          ),
          if (raison == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Text(
                'Tu peux le changer jusqu’à ${_limite(item.closesAt.toClub())}.',
                textAlign: TextAlign.center,
                style: NuitTexte.petit.enGris,
              ),
            ),
        ],
      ),
    );
  }

  /// « 9h45, dimanche » ; la date entière quand c'est plus loin.
  static String _limite(DateTime d) {
    final loin = d.difference(ClubTime.now()).inDays > 6;
    final jour =
        loin ? nuitJourSemaine(d) : AppFormats.weekdayLong(d).toLowerCase();
    return '${_heure(d)}, $jour';
  }

  Widget _nom(String nom) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
        child: Text(
          nom,
          textAlign: TextAlign.center,
          style: NuitTexte.texte.enDemi.copyWith(height: 20 / 18),
        ),
      );

  Widget _compte(_Equipe e) => LayoutBuilder(
        key: e.cle,
        builder: (context, c) {
          // Petit téléphone : les boutons gardent au moins 44 points.
          final cote = ((c.maxWidth - 8 - 44) / 2).clamp(44.0, 52.0);
          Widget bouton(IconData icone, String mot, int? v) {
            final appui = v == null || !modifiable ? null : () => e.change(v);
            return Semantics(
              container: true,
              button: true,
              enabled: appui != null,
              label: mot,
              excludeSemantics: true,
              onTap: appui,
              child: NuitAppui(
                onTap: appui,
                echelle: .9,
                child: AnimatedOpacity(
                  opacity: appui == null ? .35 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    width: cote,
                    height: 52,
                    decoration: BoxDecoration(
                      color: NuitCouleurs.sol,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Icon(icone, size: 28),
                  ),
                ),
              ),
            );
          }

          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              bouton(
                NuitIcones.moins,
                'Retirer un but pour ${e.nom}',
                e.buts > 0 ? e.buts - 1 : null,
              ),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 28),
                    child: SizedBox(
                      width: 44,
                      height: 52,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: NuitRoule(
                          texte: '${e.buts}',
                          nombre: e.buts,
                          style: NuitTexte.score.enChiffres
                              .copyWith(height: 52 / 44),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              bouton(
                NuitIcones.plus,
                'Ajouter un but pour ${e.nom}',
                e.buts < 99 ? e.buts + 1 : null,
              ),
            ],
          );
        },
      );

  Widget _points() {
    final cases = [
      _Issue(
        'Victoire',
        item.oddsWin,
        _montre && nous > eux,
        NuitTeinte.vert.bandeau,
        NuitCouleurs.gagne,
      ),
      _Issue(
        'Match nul',
        item.oddsDraw,
        _montre && nous == eux,
        NuitTeinte.or.bandeau,
        NuitCouleurs.ambre,
      ),
      _Issue(
        'Défaite',
        item.oddsLoss,
        _montre && nous < eux,
        NuitTeinte.bordeaux.bandeau,
        NuitCouleurs.perdu,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 7),
          child: Text(
            'Points à gagner selon le résultat',
            style: NuitTexte.petit.enGris,
          ),
        ),
        NuitGrille(
          colonnes: 3,
          item.isHome ? cases : cases.reversed.toList(),
        ),
      ],
    );
  }

  Widget _pied() {
    final ligne =
        raison ?? (item.isFilled && !change ? 'Prono enregistré' : null);
    if (ligne == null) {
      return NuitBouton.rouge(
        enregistre
            ? 'Enregistrement…'
            : 'Enregistrer ${score(item, nous, eux)}',
        occupe: enregistre,
        onTap: surEnregistre,
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (raison == null) ...[
          const Icon(NuitIcones.check, size: 23, color: NuitCouleurs.gagne),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            ligne,
            textAlign: TextAlign.center,
            style: NuitTexte.texte,
          ),
        ),
      ],
    );
  }
}

class _Equipe {
  const _Equipe(this.nom, this.buts, this.change, this.cle);

  final String nom;
  final int buts;
  final ValueChanged<int> change;
  final Key cle;
}

class _Issue extends StatelessWidget {
  const _Issue(this.nom, this.cote, this.ici, this.fond, this.tour);

  final String nom;
  final double? cote;
  final bool ici;
  final Color fond;
  final Color tour;

  @override
  Widget build(BuildContext context) {
    final couleur = ici ? Colors.white : NuitCouleurs.encre;
    return Semantics(
      container: true,
      selected: ici,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: ici ? fond : NuitCouleurs.sol,
          borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
          border: ici
              ? Border.all(color: tour, width: 3)
              : Border.all(color: Colors.transparent, width: 3),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              nom,
              textAlign: TextAlign.center,
              style: NuitTexte.petit.copyWith(color: couleur),
            ),
            Text(
              '${AppFormats.odds(cote)} points',
              textAlign: TextAlign.center,
              style: NuitTexte.texte.enDemi
                  .copyWith(color: couleur, height: 22 / 18),
            ),
          ],
        ),
      ),
    );
  }
}

/// Les derniers matchs contre cette équipe : une case par match.
class RencontresNuit extends StatelessWidget {
  const RencontresNuit(this.matchs, {super.key});

  /// `null` : pas pu être lu.
  final List<HeadToHeadMatch>? matchs;

  @override
  Widget build(BuildContext context) {
    final l = matchs?.take(5).toList();
    return NuitBulle(
      titre: 'Dernières rencontres',
      teinte: NuitTeinte.marine,
      child: l == null || l.isEmpty
          ? Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Text(
                l == null
                    ? 'Historique des confrontations indisponible pour le '
                        'moment.'
                    : 'Aucune confrontation précédente.',
                style: NuitTexte.texte.enGris,
              ),
            )
          : NuitGrille(
              colonnes: 3,
              dehors: const EdgeInsets.all(10),
              [for (final m in l) _case(context, m)],
            ),
    );
  }

  Widget _case(BuildContext context, HeadToHeadMatch m) {
    final nous = m.scoreOwn ?? 0, eux = m.scoreOpponent ?? 0;
    final (mot, couleur) = nous > eux
        ? ('Victoire', NuitCouleurs.gagne)
        : nous == eux
            ? ('Nul', NuitCouleurs.nul)
            : ('Défaite', NuitCouleurs.perdu);
    final route = matchEncounterRoute(
      encounterId: m.id,
      isHistorical: m.isHistorical,
    );
    final ouvre = route == null ? null : () => context.push(route);
    final jour = nuitJourEnMots(m.date.toClub(), annee: true);
    final s = m.ownIsHome == false ? '$eux – $nous' : '$nous – $eux';
    return Semantics(
      container: true,
      button: ouvre != null,
      label: '$jour, $s, $mot',
      excludeSemantics: true,
      onTap: ouvre,
      child: NuitAppui(
        onTap: ouvre,
        echelle: .95,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 9),
          decoration: BoxDecoration(
            color: NuitCouleurs.sol,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                jour,
                textAlign: TextAlign.center,
                style: NuitTexte.petit.copyWith(height: 18 / 15),
              ),
              Text(
                s,
                style: NuitTexte.grand.enFort
                    .copyWith(color: couleur, height: 29 / 24),
              ),
              Text(
                mot,
                style:
                    NuitTexte.petit.copyWith(color: couleur, height: 18 / 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
