import 'package:flutter/material.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_nuit.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';

/// Les morceaux du compte rendu dans le nouveau design. Le score, le banc et le
/// terrain sont ceux du Live.

/// Le score à vérifier, puis le choix « Effectif » ou « Faits du match ».
class EnTeteRenduNuit extends StatelessWidget {
  const EnTeteRenduNuit({
    required this.titre,
    required this.conseil,
    required this.adversaire,
    required this.chezNous,
    required this.scoreNous,
    required this.scoreEux,
    required this.change,
    required this.onglet,
    required this.surOnglet,
    required this.sansButeur,
    super.key,
  });

  /// Dans l'onglet Live, la bulle dit ce que c'est ; dans sa propre page, le
  /// titre est déjà en haut.
  final bool titre;
  final bool conseil;
  final String adversaire;
  final bool chezNous;
  final int scoreNous;
  final int scoreEux;

  /// Rien : on ne peut pas corriger.
  final void Function({required bool nous, required int score})? change;
  final int onglet;
  final ValueChanged<int> surOnglet;

  /// Les buts qui attendent leur buteur.
  final int sansButeur;

  @override
  Widget build(BuildContext context) {
    final cotes = [chezNous, !chezNous];
    return NuitBulle(
      titre: titre ? 'Compte rendu du match' : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (conseil)
            Padding(
              key: const ValueKey('match-report-next-step'),
              padding: const EdgeInsets.fromLTRB(14, 9, 14, 2),
              child: Text(
                'Vérifie le score, l’effectif et les buteurs, puis touche '
                '«\u00A0Valider le compte rendu\u00A0» en bas de page.',
                style: NuitTexte.petit.enGris,
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(8, titre ? 8 : 15, 8, 6),
            child: DuelNuit(
              gauche: _nom(cotes[0]),
              droite: _nom(cotes[1]),
              scores: [for (final nous in cotes) _score(nous)],
              tiret: MediaQuery.sizeOf(context).width > 350,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                NuitOnglets<int>(
                  dedans: true,
                  nom: 'Compte rendu',
                  choix: const [(0, 'Effectif'), (1, 'Faits du match')],
                  valeur: onglet,
                  onChange: surOnglet,
                ),
                if (sansButeur > 0)
                  Positioned(
                    right: 6,
                    top: -5,
                    child: IgnorePointer(
                      child: Semantics(
                        label: sansButeur > 1
                            ? '$sansButeur buts sans buteur'
                            : '1 but sans buteur',
                        excludeSemantics: true,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 22,
                            minHeight: 20,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: NuitCouleurs.ambre,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            widthFactor: 1,
                            heightFactor: 1,
                            child: Text(
                              '$sansButeur',
                              textScaler: TextScaler.noScaling,
                              style: NuitTexte.petit.enFort.copyWith(
                                color: NuitCouleurs.sol,
                                height: 1,
                              ),
                            ),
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
  }

  String _nom(bool nous) => nous ? ClubIdentity.name : adversaire;

  Widget _score(bool nous) {
    final score = nous ? scoreNous : scoreEux;
    final change = this.change;
    return ScoreNuit(
      nom: _nom(nous),
      score: score,
      modifiable: true,
      plus: change == null || score >= 30
          ? null
          : () => change(nous: nous, score: score + 1),
      moins: change == null || score <= 0
          ? null
          : () => change(nous: nous, score: score - 1),
    );
  }
}

/// Le dispositif, puis ajouter ou retirer un joueur.
class ReglagesRenduNuit extends StatelessWidget {
  const ReglagesRenduNuit({
    required this.code,
    required this.modifiable,
    required this.surDispositif,
    required this.surAjout,
    required this.surRetrait,
    super.key,
  });

  final String code;
  final bool modifiable;
  final VoidCallback? surDispositif;
  final VoidCallback? surAjout;
  final VoidCallback? surRetrait;

  @override
  Widget build(BuildContext context) {
    final dispositif = CaseSystemeNuit(
      nom: 'Dispositif',
      code: code,
      onTap: surDispositif,
    );
    final ajoute = RondNuit(
      NuitIcones.ajoute,
      'Ajouter',
      lecture: 'Ajouter un joueur',
      onTap: surAjout,
    );
    final retire = RondNuit(
      NuitIcones.retire,
      'Retirer',
      lecture: 'Retirer un joueur',
      onTap: surRetrait,
    );
    return NuitBulle(
      interieur: const EdgeInsets.all(10),
      child: !modifiable
          ? dispositif
          : boutonsDessous(context)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    dispositif,
                    Row(
                      children: [
                        Expanded(child: ajoute),
                        Expanded(child: retire),
                      ],
                    ),
                  ],
                )
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      Expanded(child: dispositif),
                      SizedBox(width: 58, child: ajoute),
                      SizedBox(width: 58, child: retire),
                    ],
                  ),
                ),
    );
  }
}

/// En bas de l'écran : valider, ou pourquoi on ne peut pas encore.
class ValiderNuit extends StatelessWidget {
  const ValiderNuit({
    required this.correction,
    required this.occupe,
    required this.refus,
    required this.pasJoue,
    required this.onTap,
    super.key,
  });

  final bool correction;
  final bool occupe;

  /// Le dernier refus du serveur.
  final String? refus;
  final bool pasJoue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          if (refus != null)
            Semantics(
              liveRegion: true,
              child: _mot(
                NuitIcones.alerte,
                NuitCouleurs.non,
                'Validation refusée : $refus',
                const ValueKey('match-report-submit-error'),
              ),
            ),
          if (pasJoue)
            _mot(
              NuitIcones.hourglass,
              NuitCouleurs.gris,
              'Le match n’a pas encore eu lieu\u00A0: démarre-le puis '
              'termine-le dans le Live pour valider le compte rendu.',
              const ValueKey('match-report-not-played-yet'),
            ),
          NuitBouton.rouge(
            correction ? 'Corriger le compte rendu' : 'Valider le compte rendu',
            icone: NuitIcones.valide,
            occupe: occupe,
            onTap: onTap,
          ),
        ],
      );

  static Widget _mot(IconData icone, Color couleur, String texte, Key key) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          spacing: 10,
          children: [
            Icon(icone, size: 23, color: couleur),
            Expanded(
              child: Text(
                texte,
                key: key,
                style: NuitTexte.texte.copyWith(height: 20 / 18),
              ),
            ),
          ],
        ),
      );
}

/// Ce qu'on s'apprête à valider. Vrai : valider ; faux : annuler ou compléter.
class ConfirmeRenduNuit extends StatelessWidget {
  const ConfirmeRenduNuit({
    required this.correction,
    required this.adversaire,
    required this.chezNous,
    required this.scoreNous,
    required this.scoreEux,
    required this.titulaires,
    required this.remplacants,
    required this.sansButeur,
    super.key,
  });

  final bool correction;
  final String adversaire;
  final bool chezNous;
  final int scoreNous;
  final int scoreEux;
  final int titulaires;
  final int remplacants;
  final int sansButeur;

  @override
  Widget build(BuildContext context) {
    final cotes = [
      (ClubIdentity.name, scoreNous),
      (adversaire, scoreEux),
    ];
    final (gauche, droite) =
        chezNous ? (cotes[0], cotes[1]) : (cotes[1], cotes[0]);
    final manque = sansButeur > 0;
    final equipe = NuitTexte.texte.copyWith(height: 20 / 18);
    final score = Text(
      '${gauche.$2}\u00A0–\u00A0${droite.$2}',
      style: NuitTexte.grand,
    );
    return NuitBoite(
      titre: correction
          ? 'Corriger le compte rendu\u00A0?'
          : 'Valider le compte rendu\u00A0?',
      contenu: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (boutonsDessous(context))
            // Texte très agrandi : l'un sous l'autre, aucun nom coupé.
            Column(
              children: [
                Text(gauche.$1, textAlign: TextAlign.center, style: equipe),
                score,
                Text(droite.$1, textAlign: TextAlign.center, style: equipe),
              ],
            )
          else
            Row(
              spacing: 10,
              children: [
                Expanded(child: Text(gauche.$1, style: equipe)),
                score,
                Expanded(
                  child: Text(
                    droite.$1,
                    textAlign: TextAlign.right,
                    style: equipe,
                  ),
                ),
              ],
            ),
          Text(
            '${AppFormats.counted(titulaires, 'titulaire')} · '
            '${AppFormats.counted(remplacants, 'remplaçant')}.',
            style: NuitTexte.texte.enGris,
          ),
          if (manque)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: NuitTeinte.or.fond,
                borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
              ),
              child: Row(
                spacing: 10,
                children: [
                  const Icon(
                    NuitIcones.alerte,
                    size: 23,
                    color: NuitCouleurs.ambre,
                  ),
                  Expanded(
                    child: Text(
                      sansButeur == 1
                          ? 'Un but reste sans buteur attribué.'
                          : '$sansButeur buts restent sans buteur attribué.',
                      key: const ValueKey('report-unattributed-warning'),
                      style: NuitTexte.texte,
                    ),
                  ),
                ],
              ),
            ),
          Text(
            'Les buts, passes décisives, présences et clean sheets sont '
            'recalculés à partir de ce compte rendu.',
            style: NuitTexte.texte.enGris,
          ),
        ],
      ),
      bas: NuitDuo(
        NuitBouton.noir(
          manque ? 'Compléter' : 'Annuler',
          onTap: () => Navigator.pop(context, false),
        ),
        NuitBouton.rouge(
          manque
              ? 'Valider quand même'
              : correction
                  ? 'Corriger'
                  : 'Valider',
          onTap: () => Navigator.pop(context, true),
        ),
      ),
    );
  }
}

/// Le score baisse : on choisit quel but part, jamais au hasard.
Future<Set<String>?> quelsButsNuit(
  BuildContext context,
  List<MatchGoalAction> buts,
  int combien,
  String Function(MatchGoalAction) libelle,
) {
  final choisis = <String>{};
  return showDialog<Set<String>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, surChoix) => NuitBoite(
        titre: combien == 1
            ? 'Quel but veux-tu supprimer\u00A0?'
            : 'Quels $combien buts veux-tu supprimer\u00A0?',
        contenu: Column(
          children: [
            for (final but in buts)
              NuitCoche(
                texte: libelle(but).replaceAll("'", '’'),
                ronde: combien == 1,
                valeur: choisis.contains(but.localKey),
                onChange: (oui) => surChoix(() {
                  if (combien == 1) choisis.clear();
                  if (!oui) {
                    choisis.remove(but.localKey);
                  } else if (choisis.length < combien) {
                    choisis.add(but.localKey);
                  }
                }),
              ),
          ],
        ),
        bas: NuitDuo(
          NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
          NuitBouton.rouge(
            'Supprimer',
            onTap: choisis.length == combien
                ? () => Navigator.pop(context, choisis)
                : null,
          ),
        ),
      ),
    ),
  );
}

/// Première validation uniquement. L'animation ne retarde ni le retour à
/// la fiche ni le chargement du résultat. Aucune seconde écriture.
void envoleScoreNuit(
  BuildContext context, {
  required GlobalKey source,
  required Rect? cible,
  required int gauche,
  required int droite,
}) {
  if (NuitMouvement.calme(context)) return;
  final zone = source.currentContext?.findRenderObject();
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null ||
      zone is! RenderBox ||
      !zone.attached ||
      !zone.hasSize) {
    return;
  }
  final ecran = MediaQuery.of(context);
  final centre = ecran.size.width / 2;
  final haut =
      (ecran.padding.top + 106).clamp(0.0, ecran.size.height).toDouble();
  final depart = zone.localToGlobal(zone.size.center(Offset.zero));
  if (!depart.isFinite) return;
  final de = depart.dy.clamp(haut, ecran.size.height + 80).toDouble();
  final vers = cible == null || cible.center.dy < ecran.padding.top
      ? haut
      : cible.center.dy;
  late final OverlayEntry entree;
  entree = OverlayEntry(
    builder: (context) => Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 760),
            onEnd: () {
              entree.remove();
              entree.dispose();
            },
            builder: (context, t, enfant) {
              final a = NuitMouvement.doux.transform(t);
              final y = de + (vers - de) * a;
              return Transform.translate(
                offset: Offset(
                  (depart.dx - centre) * (1 - a),
                  y - ecran.size.height / 2,
                ),
                child: Center(
                  child: Opacity(
                    opacity: 1 - const Interval(.67, 1).transform(t),
                    child: Transform.scale(
                      scale: 1.12 - .27 * a,
                      child: enfant,
                    ),
                  ),
                ),
              );
            },
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: NuitTeinte.marine.fond,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Text('$gauche – $droite', style: NuitTexte.score),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entree);
}
