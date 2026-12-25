import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/players/presentation/dessins_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/compo_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/reperes_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';

/// La page d'un match terminé, dans le nouveau design : les remplaçants à
/// gauche du terrain, ce que veulent dire les petits dessins, puis trois
/// blocs qui se déplient (faits du match, votes, pronos).

/// Le banc, le terrain, et leur légende.
class CompoTermineeNuit extends StatelessWidget {
  const CompoTermineeNuit({
    required this.onze,
    required this.banc,
    this.surJoueur,
    super.key,
  });

  /// Déjà calés sur leur poste.
  final List<MatchCompositionEntry> onze;
  final List<MatchCompositionEntry> banc;
  final ValueChanged<MatchCompositionEntry>? surJoueur;

  static const _ecart = 8.0;

  @override
  Widget build(BuildContext context) {
    final equipe = EquipeNuit.lecture(onze, banc: banc, surJoueur: surJoueur);
    final tous = [...onze, ...banc];
    final Widget jeu;
    if (banc.isEmpty) {
      jeu = Padding(
        padding: const EdgeInsets.only(bottom: NuitMesures.espace),
        child: TerrainNuit(equipe: equipe),
      );
    } else if (compoDessous(context)) {
      // Texte très agrandi : le banc passe sous le terrain.
      jeu = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TerrainNuit(equipe: equipe),
          const SizedBox(height: 8),
          _banc(double.infinity, 0),
          const SizedBox(height: NuitMesures.espace),
        ],
      );
    } else {
      jeu = Padding(
        padding: const EdgeInsets.only(bottom: NuitMesures.espace),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LayoutBuilder(
              builder: (context, c) {
                final gauche = _largeurBanc(context);
                final terrain = c.maxWidth - gauche - _ecart;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: _ecart,
                  children: [
                    _banc(gauche, terrain / TerrainNuit.forme),
                    Expanded(child: TerrainNuit(equipe: equipe)),
                  ],
                );
              },
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        jeu,
        _Legende(
          buts: tous.any((e) => e.goals > 0),
          passes: tous.any((e) => e.assists > 0),
          couronne: tous.any((e) => e.isMotm),
        ),
        if (onze.any((e) => e.isVacant))
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, NuitMesures.espace),
            child: Text(
              'Les emplacements grisés sont des postes dont la feuille '
              'de match n’a pas gardé le nom du joueur.',
              textAlign: TextAlign.center,
              style: NuitTexte.petit.enGris,
            ),
          ),
      ],
    );
  }

  /// Assez large pour le mot le plus long du banc.
  double _largeurBanc(BuildContext context) {
    var large = 0.0;
    for (final e in banc) {
      for (final mot in e.displayName.trim().split(RegExp(r'(?<=[\s-])'))) {
        final p = TextPainter(
          text: TextSpan(text: mot.trim(), style: NuitTexte.texte),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        large = math.max(large, p.width);
        p.dispose();
      }
    }
    return (large.ceilToDouble() + 22).clamp(88, 116);
  }

  Widget _banc(double largeur, double haut) => Container(
        width: largeur,
        constraints: BoxConstraints(minHeight: haut),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: NuitTeinte.ardoise.fond,
          borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              color: NuitTeinte.ardoise.bandeau,
              constraints: const BoxConstraints(minHeight: 36),
              alignment: Alignment.center,
              child: Semantics(
                header: true,
                child: Text(
                  'Banc ${banc.length}',
                  textAlign: TextAlign.center,
                  style: NuitTexte.texte,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(5, 5, 5, 6),
              child: haut == 0
                  ? GrilleNuit(
                      colonnes: 4,
                      min: 68,
                      cases: [for (final e in banc) _joueur(e)],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [for (final e in banc) _joueur(e)],
                    ),
            ),
          ],
        ),
      );

  Widget _joueur(MatchCompositionEntry e) {
    const taille = 40.0;
    final nom = e.displayName.trim();
    final contenu = ExcludeSemantics(
      child: Padding(
        padding: EdgeInsets.only(top: e.isMotm ? 17 : 7, bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 3,
          children: [
            SizedBox(
              height: taille,
              child: LayoutBuilder(
                builder: (context, c) => Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    PhotoNuit(
                      entree: e,
                      taille: taille,
                      gardien: e.isGoalkeeper,
                      petite: .86,
                    ),
                    ...ReperesNuit.autour(
                      e,
                      Offset(c.maxWidth / 2, taille / 2),
                      taille,
                      banc: true,
                    ),
                  ],
                ),
              ),
            ),
            Text(
              nom,
              textAlign: TextAlign.center,
              style: NuitTexte.texte.copyWith(height: 19 / 18),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      container: true,
      button: surJoueur != null,
      label: [nom, 'banc', ...ReperesNuit.dit(e)].join(', '),
      child: surJoueur == null
          ? contenu
          : NuitAppui(onTap: () => surJoueur!(e), child: contenu),
    );
  }
}

/// Ce que veulent dire les petits dessins posés à côté des joueurs.
class _Legende extends StatelessWidget {
  const _Legende({
    required this.buts,
    required this.passes,
    required this.couronne,
  });

  final bool buts;
  final bool passes;
  final bool couronne;

  @override
  Widget build(BuildContext context) {
    if (!buts && !passes && !couronne) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 17,
        runSpacing: 3,
        children: [
          if (buts) _un(const DessinNuit.ballon(hauteur: 18), 'But'),
          if (passes)
            _un(const DessinNuit.chaussure(hauteur: 18), 'Passe décisive'),
          if (couronne)
            _un(const DessinNuit.couronne(hauteur: 17.5), 'Homme du match'),
        ],
      ),
    );
  }

  static Widget _un(Widget dessin, String mot) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          dessin,
          Flexible(
            child: Text(
              mot,
              style: NuitTexte.petit.enGris.copyWith(height: 20 / 15),
            ),
          ),
        ],
      );
}

/// Personne n'a été placé sur le terrain : ceux qui étaient là.
class PresentsNuit extends StatelessWidget {
  const PresentsNuit(this.joueurs, {super.key});

  final List<
      ({
        String nom,
        String? photo,
        String? initiale,
        int buts,
        bool couronne,
      })> joueurs;

  @override
  Widget build(BuildContext context) => NuitBulle(
        dehors: const EdgeInsets.only(bottom: NuitMesures.espace),
        titre: joueurs.isEmpty ? 'Joueurs' : 'Joueurs  ${joueurs.length}',
        child: joueurs.isEmpty
            ? Padding(
                padding: NuitBulle.dans,
                child: Text(
                  'Aucun joueur renseigné.',
                  style: NuitTexte.texte.enGris,
                ),
              )
            : NuitLignes([
                for (final j in joueurs)
                  Semantics(
                    container: true,
                    label: [
                      j.nom,
                      if (j.couronne) 'Homme du match',
                      if (j.buts > 0) '${j.buts} but${j.buts > 1 ? 's' : ''}',
                    ].join(', '),
                    child: ExcludeSemantics(
                      child: NuitLigne(
                        avant: PlayerAvatar(
                          photoUrl: j.photo,
                          name: j.nom,
                          lastName: j.initiale,
                          size: 38,
                        ),
                        nom: j.nom,
                        apres: !j.couronne && j.buts == 0
                            ? null
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 6,
                                children: [
                                  if (j.couronne)
                                    const DessinNuit.couronne(hauteur: 18),
                                  if (j.buts > 0)
                                    const DessinNuit.ballon(hauteur: 20),
                                  if (j.buts > 1)
                                    Text(
                                      '×${j.buts}',
                                      style: NuitTexte.texte,
                                    ),
                                ],
                              ),
                      ),
                    ),
                  ),
              ]),
      );
}

/// Les buts, dans l'ordre : la minute au bord, le score juste à côté, puis le
/// buteur et son passeur. Ceux de l'équipe qui reçoit partent de la gauche,
/// ceux de l'équipe qui se déplace de la droite, sous leur nom dans la
/// fenêtre.
class FaitsNuit extends StatelessWidget {
  const FaitsNuit({
    required this.buts,
    required this.noms,
    required this.chezNous,
    super.key,
  });

  final List<MatchGoalAction> buts;

  /// Le nom de chaque joueur de la feuille de match.
  final Map<String, String> noms;
  final bool chezNous;

  @override
  Widget build(BuildContext context) {
    var (nous, eux) = (0, 0);
    final lignes = <Widget>[];
    for (final b in buts) {
      b.isOwnTeam ? nous++ : eux++;
      lignes.add(
        _ligne(context, b, chezNous ? '$nous – $eux' : '$eux – $nous'),
      );
    }
    return NuitBullePliable(
      titre: 'Faits du match',
      teinte: NuitTeinte.marine,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: lignes,
        ),
      ),
    );
  }

  Widget _ligne(BuildContext context, MatchGoalAction b, String score) {
    final visiteurs = b.isOwnTeam != chezNous;
    final qui = !b.isOwnTeam
        ? (b.isOwnGoal ? 'CSC ${ClubIdentity.name}' : 'But adverse')
        : b.isOwnGoal
            ? 'CSC adverse'
            : noms[b.scorerParticipantId] ??
                b.scorerName ??
                'But ${ClubIdentity.name}';
    final passeur = b.isOwnTeam &&
            !b.isOwnGoal &&
            b.assistKind == MatchGoalAssistKind.player
        ? noms[b.assistParticipantId] ?? b.assistName
        : null;
    final texte = NuitTexte.texte.copyWith(height: 20 / 18);
    List<Widget> sens(List<Widget> l) => visiteurs ? l.reversed.toList() : l;
    final quand = sens([
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 27),
        child: Text(
          b.minute == null ? '—' : '${b.minute}’',
          textAlign: visiteurs ? TextAlign.right : TextAlign.left,
          style: texte.enGris,
        ),
      ),
      Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: visiteurs
            ? const EdgeInsets.only(left: 10, right: 7)
            : const EdgeInsets.only(left: 7, right: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: sens([
            const Icon(NuitIcones.ballon, size: 19),
            Text(score, style: texte.enDemi),
          ]),
        ),
      ),
    ]);
    final Widget ligneNoms = Wrap(
      alignment: visiteurs ? WrapAlignment.end : WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 11,
      runSpacing: 3,
      children: sens([
        Text(qui, style: texte),
        if (passeur != null)
          Semantics(
            label: 'passe de $passeur',
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                const DessinNuit.chaussure(hauteur: 18),
                Flexible(child: Text(passeur, style: texte.enGris)),
              ],
            ),
          ),
      ]),
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(
        horizontal: NuitMesures.marge,
        vertical: 5,
      ),
      // Texte très agrandi : les noms passent dessous, entiers.
      child: compoDessous(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 3,
              children: [
                Row(
                  spacing: 10,
                  mainAxisAlignment: visiteurs
                      ? MainAxisAlignment.end
                      : MainAxisAlignment.start,
                  children: quand,
                ),
                ligneNoms,
              ],
            )
          : Row(
              spacing: 10,
              children: visiteurs
                  ? [Expanded(child: ligneNoms), ...quand]
                  : [...quand, Expanded(child: ligneNoms)],
            ),
    );
  }
}

/// Le classement du vote de l'Homme du match.
class VotesNuit extends StatelessWidget {
  const VotesNuit(this.lignes, {super.key});

  final List<
      ({
        int rang,
        String nom,
        String? photo,
        String? initiale,
        bool gardien,
        int voix,
      })> lignes;

  @override
  Widget build(BuildContext context) => NuitBullePliable(
        titre: 'Votes de l’Homme du match',
        teinte: NuitTeinte.or,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final l in lignes)
                MergeSemantics(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    padding: const EdgeInsets.symmetric(
                      horizontal: NuitMesures.marge,
                    ),
                    child: Row(
                      spacing: 12,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 14),
                          child: Text(
                            '${l.rang}',
                            textAlign: TextAlign.center,
                            style: NuitTexte.texte,
                          ),
                        ),
                        ExcludeSemantics(
                          child: PlayerAvatar(
                            photoUrl: l.photo,
                            name: l.nom,
                            lastName: l.initiale,
                            isGoalkeeper: l.gardien,
                            size: 34,
                          ),
                        ),
                        Expanded(child: Text(l.nom, style: NuitTexte.texte)),
                        Text(
                          '${l.voix}\u00A0voix',
                          style: NuitTexte.texte,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

/// Ce que vaut un pronostic, du meilleur au moins bon : sa couleur et les mots
/// du barème.
enum RangProno {
  exact('Score exact', Color(0xFF9B6CFF), .17),
  proche('Bon écart de buts, ou un des deux scores', Color(0xFFFFC34D), .12),
  vainqueur('Bon vainqueur', Color(0xFF34C98A), .12),
  rien('Aucun point', null, 0);

  const RangProno(this.titre, this.couleur, this.fond);
  final String titre;
  final Color? couleur;
  final double fond;
}

class PronosNuit extends StatelessWidget {
  const PronosNuit(this.lignes, {super.key});

  /// Déjà dans l'ordre d'affichage.
  final List<({RangProno rang, String nom, String score, String points})>
      lignes;

  @override
  Widget build(BuildContext context) {
    final contenu = <Widget>[];
    for (final rang in RangProno.values) {
      final ici = lignes.where((l) => l.rang == rang);
      if (ici.isEmpty) continue;
      contenu
        ..add(
          Padding(
            padding: EdgeInsets.fromLTRB(4, contenu.isEmpty ? 0 : 6, 4, 0),
            child: Text(
              rang.titre,
              style: NuitTexte.petit.enGris.copyWith(height: 20 / 15),
            ),
          ),
        )
        ..addAll(ici.map((l) => _ligne(context, l)));
    }
    return NuitBullePliable(
      titre: 'Prono',
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: contenu,
        ),
      ),
    );
  }

  Widget _ligne(
    BuildContext context,
    ({RangProno rang, String nom, String score, String points}) l,
  ) {
    final couleur = l.rang.couleur;
    final nom = Text(l.nom, style: NuitTexte.texte);
    final score = Text(l.score, style: NuitTexte.texte.enDemi);
    final points = Text(
      '${l.points} point${l.points == '0' || l.points == '1' ? '' : 's'}',
      textAlign: TextAlign.right,
      style: NuitTexte.texte,
    );
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
        decoration: BoxDecoration(
          color: couleur?.withValues(alpha: l.rang.fond),
          borderRadius: BorderRadius.circular(14),
          border: couleur == null ? null : Border.all(color: couleur, width: 2),
        ),
        child: compoDessous(context)
            // Texte très agrandi : le nom garde sa ligne.
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  nom,
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: [score, points],
                  ),
                ],
              )
            : Row(
                spacing: 10,
                children: [
                  Expanded(child: nom),
                  score,
                  Expanded(child: points),
                ],
              ),
      ),
    );
  }
}

/// Un geste du coach, sous les blocs.
class LigneBoutonNuit extends StatelessWidget {
  const LigneBoutonNuit(this.texte, {required this.onTap, super.key});

  final String texte;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
          NuitMesures.espace,
          0,
          NuitMesures.espace,
          NuitMesures.espace,
        ),
        child: Semantics(
          container: true,
          button: true,
          child: NuitAppui(
            onTap: onTap,
            rayon: 24,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.only(left: 14, right: 9),
              decoration: BoxDecoration(
                color: NuitTeinte.ardoise.fond,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(texte, style: NuitTexte.texte)),
                  const Icon(
                    NuitIcones.suiv,
                    size: 22,
                    color: NuitCouleurs.gris,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
