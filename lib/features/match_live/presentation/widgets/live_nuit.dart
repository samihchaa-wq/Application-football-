import 'package:flutter/material.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/features/match_live/domain/match_live_event.dart';
import 'package:petit_filet/features/match_live/domain/match_live_session.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_event_summary.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_substitution_line.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_clock.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/features/players/presentation/dessins_nuit.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';

/// Les morceaux du Live dans le nouveau design : le score, les boutons ronds,
/// les avis, les changements à valider, les faits du match.

/// « 4-3-3 offensif » : les chiffres, puis la précision.
(String, String?) systemeEnDeux(String code) {
  final i = code.indexOf(' ');
  return i < 0 ? (code, null) : (code.substring(0, i), code.substring(i + 1));
}

/// Un message au milieu d'une bulle, et son bouton s'il y en a un.
class MessageLiveNuit extends StatelessWidget {
  const MessageLiveNuit(
    this.texte, {
    this.suite,
    this.bouton,
    this.texteKey,
    this.gris = false,
    super.key,
  });

  final String texte;

  /// Rien à faire ici : une simple phrase, plus discrète.
  final bool gris;
  final String? suite;
  final Widget? bouton;
  final Key? texteKey;

  @override
  Widget build(BuildContext context) => NuitBulle(
        interieur:
            EdgeInsets.symmetric(horizontal: 14, vertical: gris ? 26 : 22),
        child: Column(
          children: [
            Text(
              texte,
              key: texteKey,
              textAlign: TextAlign.center,
              style: gris ? NuitTexte.texte.enGris : NuitTexte.texte,
            ),
            if (suite != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  suite!,
                  textAlign: TextAlign.center,
                  style: NuitTexte.texte.enGris,
                ),
              ),
            if (bouton != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 200),
                  child: bouton,
                ),
              ),
          ],
        ),
      );
}

/// Un avis au-dessus du score : son dessin, son texte, son bouton.
class AvisLiveNuit extends StatelessWidget {
  const AvisLiveNuit(
    this.texte, {
    required this.icone,
    this.suite,
    this.or = false,
    this.bouton,
    super.key,
  });

  final String texte;

  /// La fin de la phrase : à la suite, après un point, ou à la ligne.
  final String? suite;
  final IconData icone;

  /// À compléter ; sinon, une simple information.
  final bool or;
  final Widget? bouton;

  @override
  Widget build(BuildContext context) {
    final dessous = bouton != null && boutonsDessous(context);
    final mots = Row(
      spacing: 10,
      children: [
        Icon(
          icone,
          size: 23,
          color: or ? NuitCouleurs.ambre : NuitCouleurs.gris,
        ),
        Expanded(child: _texte(context)),
        if (bouton != null && !dessous) bouton!,
      ],
    );
    return NuitBulle(
      teinte: or ? NuitTeinte.or : NuitTeinte.ardoise,
      interieur: const EdgeInsets.fromLTRB(NuitMesures.marge, 9, 9, 9),
      child: Semantics(
        liveRegion: !or,
        child: dessous
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 9,
                children: [mots, bouton!],
              )
            : ConstrainedBox(
                constraints: BoxConstraints(minHeight: bouton == null ? 30 : 0),
                child: mots,
              ),
      ),
    );
  }

  Widget _texte(BuildContext context) {
    final style = NuitTexte.texte.copyWith(height: 20 / 18);
    final fin = suite;
    if (fin == null) return Text(texte, style: style);
    final entier = '$texte · $fin';
    return LayoutBuilder(
      builder: (context, c) {
        final p = TextPainter(
          text: TextSpan(text: entier, style: style),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final tient = p.width <= c.maxWidth;
        p.dispose();
        return Text(
          tient ? entier : '$texte\n$fin',
          semanticsLabel: entier,
          style: style,
        );
      },
    );
  }
}

/// Un bouton rond et son mot dessous, comme sur l'accueil.
class RondNuit extends StatelessWidget {
  const RondNuit(
    this.icone,
    this.mot, {
    required this.onTap,
    this.rouge = false,
    this.nombre = 0,
    this.lecture,
    super.key,
  });

  final IconData icone;
  final String mot;
  final VoidCallback? onTap;
  final bool rouge;
  final int nombre;

  /// Ce que dit le lecteur d'écran, si le mot ne suffit pas.
  final String? lecture;

  @override
  Widget build(BuildContext context) {
    final (debut, precision) = systemeEnDeux(mot);
    final style = NuitTexte.petit.enDemi.copyWith(height: 15 / 15);
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: '${lecture ?? mot}${nombre > 0 ? ', $nombre' : ''}',
      child: Opacity(
        opacity: onTap == null ? .42 : 1,
        child: NuitAppui(
          onTap: onTap,
          echelle: .9,
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: rouge ? NuitCouleurs.rouge : NuitCouleurs.sol,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icone, size: 25, color: NuitCouleurs.encre),
                      ),
                      if (nombre > 0)
                        Positioned(
                          top: -5,
                          right: -7,
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 21,
                              minHeight: 20,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            decoration: BoxDecoration(
                              color: NuitCouleurs.rouge,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: NuitTeinte.ardoise.fond,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Center(
                              widthFactor: 1,
                              heightFactor: 1,
                              child: Text(
                                '$nombre',
                                textScaler: TextScaler.noScaling,
                                style:
                                    NuitTexte.petit.enDemi.copyWith(height: 1),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // Un mot seul rétrécit au lieu de se couper en deux.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      precision == null ? debut : '$debut\n$precision',
                      textAlign: TextAlign.center,
                      style: style,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Avant le match : la durée, le système, ajouter ou retirer un joueur.
class ReglagesLiveNuit extends StatelessWidget {
  const ReglagesLiveNuit({
    required this.duree,
    required this.code,
    required this.surSysteme,
    required this.surAjout,
    required this.surRetrait,
    this.actif = true,
    super.key,
  });

  final TextEditingController duree;
  final bool actif;
  final String code;
  final VoidCallback? surSysteme;
  final VoidCallback? surAjout;
  final VoidCallback? surRetrait;

  @override
  Widget build(BuildContext context) {
    final dessous = boutonsDessous(context);
    final temps = CaseNuit(
      nom: 'Durée (min)',
      child: TextField(
        controller: duree,
        enabled: actif,
        keyboardType: TextInputType.number,
        style: NuitTexte.texte.enDemi,
        decoration: champNuNuit,
      ),
    );
    final systeme = CaseSystemeNuit(
      nom: 'Système',
      code: code,
      onTap: surSysteme,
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
      child: dessous
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                temps,
                systeme,
                Row(
                  children: [Expanded(child: ajoute), Expanded(child: retire)],
                ),
              ],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  SizedBox(width: 86, child: temps),
                  Expanded(child: systeme),
                  SizedBox(width: 58, child: ajoute),
                  SizedBox(width: 58, child: retire),
                ],
              ),
            ),
    );
  }
}

/// Le système choisi : les chiffres, la précision dessous. Le toucher ouvre la
/// feuille des systèmes.
class CaseSystemeNuit extends StatelessWidget {
  const CaseSystemeNuit({
    required this.nom,
    required this.code,
    required this.onTap,
    super.key,
  });

  final String nom;
  final String code;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (chiffres, precision) = systemeEnDeux(code);
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: '$nom : $code',
      onTap: onTap,
      excludeSemantics: true,
      child: NuitAppui(
        onTap: onTap,
        child: CaseNuit(
          nom: nom,
          fleche: onTap == null ? null : NuitIcones.bas,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(chiffres, style: NuitTexte.texte.enDemi),
              if (precision != null)
                Text(
                  precision,
                  style: NuitTexte.petit.copyWith(height: 16 / 15),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Un champ sans dessin : la case noire autour suffit.
const champNuNuit = InputDecoration(
  filled: false,
  isDense: true,
  isCollapsed: true,
  constraints: BoxConstraints(),
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  disabledBorder: InputBorder.none,
  contentPadding: EdgeInsets.zero,
);

/// Une case noire : ce que c'est, en petit, et sa valeur.
class CaseNuit extends StatelessWidget {
  const CaseNuit({
    required this.nom,
    required this.child,
    this.icone,
    this.fleche,
    this.tailleFleche = 24,
    this.milieu = false,
    super.key,
  });

  final String nom;
  final Widget child;

  /// Un petit dessin avant le nom.
  final Widget? icone;

  /// Elle ouvre une feuille : la flèche, en bas à droite.
  final IconData? fleche;
  final double tailleFleche;
  final bool milieu;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: NuitCouleurs.sol,
          borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            MergeSemantics(
              child: Column(
                crossAxisAlignment: milieu
                    ? CrossAxisAlignment.stretch
                    : CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Row(
                    spacing: 5,
                    children: [
                      if (icone != null) icone!,
                      Expanded(
                        child: Text(
                          nom,
                          textAlign: milieu ? TextAlign.center : null,
                          style:
                              NuitTexte.petit.enGris.copyWith(height: 18 / 15),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.only(right: fleche == null ? 0 : 22),
                    child: child,
                  ),
                ],
              ),
            ),
            if (fleche != null)
              Positioned(
                right: -3,
                bottom: -3,
                child: Icon(
                  fleche,
                  size: tailleFleche,
                  color: NuitCouleurs.gris,
                ),
              ),
          ],
        ),
      );
}

/// Le chrono dans le bandeau, puis le score, puis les boutons du coach.
class ScoreLiveNuit extends StatelessWidget {
  const ScoreLiveNuit({
    required this.session,
    required this.adversaire,
    required this.chezNous,
    this.change,
    this.boutons,
    super.key,
  });

  final MatchLiveSession session;
  final String adversaire;
  final bool chezNous;

  /// Ajoute ou retire un but, à nous ou à eux. Rien : on regarde.
  final void Function({required bool nous, required int delta})? change;

  /// Un trait sépare les trois premiers des suivants.
  final List<Widget>? boutons;

  @override
  Widget build(BuildContext context) {
    final cotes = [chezNous, !chezNous];
    final joue = session.state == MatchLiveState.running;
    final largeur = MediaQuery.sizeOf(context).width;
    return NuitBulle(
      interieur: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MatchLiveClock(
            session: session,
            dessin: (context, passe, temps, periode) => AnimatedContainer(
              duration: NuitMouvement.dureeDe(context),
              color: joue ? NuitCouleurs.rouge : NuitTeinte.ardoise.bandeau,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 7, 14, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      spacing: 12,
                      children: [
                        Text(
                          temps,
                          style: NuitTexte.grand.enFort.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Expanded(
                          child: Text(
                            periode,
                            textAlign: TextAlign.right,
                            style: NuitTexte.texte,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 3,
                    child: _LigneDuTemps(
                      passe.inSeconds /
                          (session.planPlannedDurationMinutes.clamp(1, 999) *
                              60),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
            child: DuelNuit(
              gauche: _nom(cotes[0]),
              droite: _nom(cotes[1]),
              scores: [for (final nous in cotes) _score(nous)],
              tiret: change == null || largeur > 350,
            ),
          ),
          if (boutons != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 8),
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 7),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: NuitCouleurs.trait)),
              ),
              child: LayoutBuilder(
                builder: (context, c) {
                  // Texte très agrandi, ou colonne à côté du terrain : trois
                  // par rangée, aucun mot réduit.
                  final n = boutonsDessous(context) || PanDroit.aDeux(context)
                      ? 3
                      : boutons!.length;
                  return Column(
                    spacing: 8,
                    children: [
                      for (var i = 0; i < boutons!.length; i += n)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var k = i; k < i + n; k++) ...[
                              if (k == 3 && n > 3)
                                Container(
                                  width: 1,
                                  height: 50,
                                  margin: const EdgeInsets.only(top: 5),
                                  color: NuitCouleurs.trait,
                                ),
                              Expanded(
                                child: k < boutons!.length
                                    ? boutons![k]
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ],
                        ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  String _nom(bool nous) => nous ? ClubIdentity.name : adversaire;

  Widget _score(bool nous) => ScoreNuit(
        nom: _nom(nous),
        score: nous ? session.scoreOwn : session.scoreAdverse,
        plus: change == null ? null : () => change!(nous: nous, delta: 1),
        moins: change == null ? null : () => change!(nous: nous, delta: -1),
        modifiable: change != null,
      );
}

/// Les deux équipes, et sous chacune son score.
class DuelNuit extends StatelessWidget {
  const DuelNuit({
    required this.gauche,
    required this.droite,
    required this.scores,
    this.tiret = true,
    super.key,
  });

  final String gauche;
  final String droite;
  final List<Widget> scores;
  final bool tiret;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final nom in [gauche, droite])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      nom,
                      textAlign: TextAlign.center,
                      style: NuitTexte.texte.enDemi.copyWith(height: 20 / 18),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Stack(
            alignment: Alignment.center,
            children: [
              Row(children: [for (final s in scores) Expanded(child: s)]),
              if (tiret)
                ExcludeSemantics(
                  child: Text(
                    '–',
                    style: NuitTexte.grand.copyWith(
                      fontWeight: NuitTexte.texte.fontWeight,
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
}

/// Un score, entre moins et plus quand on peut le changer.
class ScoreNuit extends StatelessWidget {
  const ScoreNuit({
    required this.nom,
    required this.score,
    this.plus,
    this.moins,
    this.modifiable = false,
    super.key,
  });

  final String nom;
  final int score;
  final bool modifiable;
  final VoidCallback? plus;
  final VoidCallback? moins;

  @override
  Widget build(BuildContext context) {
    final chiffre = Semantics(
      label: '$nom : $score',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 44),
        child: AnimatedSwitcher(
          duration: NuitMouvement.dureeDe(context),
          switchInCurve: NuitMouvement.doux,
          switchOutCurve: NuitMouvement.doux,
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, .3), end: Offset.zero)
                  .animate(a),
              child: child,
            ),
          ),
          child: Text(
            '$score',
            key: ValueKey(score),
            textAlign: TextAlign.center,
            style: NuitTexte.score.copyWith(
              height: 48 / 44,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 4,
      children: [
        if (modifiable)
          _RondNoir(
            NuitIcones.moins,
            'Retirer un but à $nom',
            score > 0 ? moins : null,
          ),
        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: chiffre)),
        if (modifiable)
          _RondNoir(NuitIcones.plus, 'Ajouter un but à $nom', plus),
      ],
    );
  }
}

/// Une icône dans un rond noir.
class _RondNoir extends StatelessWidget {
  const _RondNoir(this.icone, this.nom, this.onTap);

  final IconData icone;
  final String nom;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: nom,
        excludeFromSemantics: true,
        child: Semantics(
          container: true,
          button: true,
          enabled: onTap != null,
          label: nom,
          child: Opacity(
            opacity: onTap == null ? .42 : 1,
            child: NuitAppui(
              onTap: onTap,
              echelle: .88,
              rayon: 22,
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: NuitCouleurs.sol,
                  shape: BoxShape.circle,
                ),
                child: Icon(icone, size: 24, color: NuitCouleurs.encre),
              ),
            ),
          ),
        ),
      );
}

/// Le temps qui passe : un ballon avance sur la ligne, plus blanche derrière
/// lui, comme sur le cercle de l'accueil.
class _LigneDuTemps extends StatelessWidget {
  const _LigneDuTemps(this.part);

  final double part;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: part.clamp(0, 1)),
          duration: NuitMouvement.dureeDe(
            context,
            const Duration(milliseconds: 700),
          ),
          curve: NuitMouvement.doux,
          builder: (context, v, _) => LayoutBuilder(
            builder: (context, c) {
              final x = 10 + (c.maxWidth - 20) * v;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.white.withValues(alpha: .28),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: x,
                    child: const ColoredBox(color: Colors.white),
                  ),
                  Positioned(
                    left: x - 8,
                    top: -6,
                    // Cerné de noir : le trait qu'il pousse est blanc aussi.
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: NuitCouleurs.sol,
                        boxShadow: [
                          BoxShadow(color: NuitCouleurs.sol, spreadRadius: 1.5),
                        ],
                      ),
                      child: DessinNuit.ballon(hauteur: 15),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
}

/// En bas de l'écran : les changements préparés, tant qu'ils ne sont pas
/// validés.
class ChangementsNuit extends StatefulWidget {
  const ChangementsNuit({
    required this.changements,
    required this.occupe,
    required this.defait,
    required this.annule,
    required this.valide,
    super.key,
  });

  /// Celui qui entre, celui qui sort.
  final List<(String, String)> changements;
  final bool occupe;
  final ValueChanged<int> defait;
  final VoidCallback annule;
  final VoidCallback valide;

  @override
  State<ChangementsNuit> createState() => _ChangementsNuitState();
}

class _ChangementsNuitState extends State<ChangementsNuit> {
  final _liste = ScrollController();

  @override
  void initState() {
    super.initState();
    _auDernier();
  }

  @override
  void didUpdateWidget(ChangementsNuit old) {
    super.didUpdateWidget(old);
    if (old.changements.length < widget.changements.length) _auDernier();
  }

  /// Le dernier préparé se voit toujours.
  void _auDernier() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_liste.hasClients) _liste.jumpTo(_liste.position.maxScrollExtent);
      });

  @override
  void dispose() {
    _liste.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.changements.length;
    final occupe = widget.occupe;
    final echelle = MediaQuery.textScalerOf(context);
    final k = echelle.scale(1).clamp(1, 1.6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Le titre : un bandeau, tout en haut de la bulle.
        SizedBox(
          height: echelle.scale(NuitTexte.petit.fontSize!) * 19 / 15 + 3,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -10,
                top: -10,
                right: -10,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: NuitTeinte.ardoise.bandeau,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(NuitMesures.rayonBulle),
                    ),
                  ),
                  child: Semantics(
                    header: true,
                    liveRegion: true,
                    child: Text(
                      n > 1
                          ? '$n changements en attente'
                          : 'Changement en attente',
                      style: NuitTexte.petit.enDemi,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: 104.0 * k),
          child: ListView(
            controller: _liste,
            shrinkWrap: true,
            padding: const EdgeInsets.only(top: 4),
            children: [
              for (final (i, (entre, sort)) in widget.changements.indexed)
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 46),
                  child: Row(
                    children: [
                      const SizedBox(width: 4),
                      Expanded(
                        child: EchangeNuit(
                          entre: entre,
                          sort: sort,
                          grand: true,
                        ),
                      ),
                      _RondNoir(
                        NuitIcones.defaire,
                        'Annuler ce changement',
                        occupe ? null : () => widget.defait(i),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        NuitDuo(
          NuitBouton.noir('Annuler', onTap: occupe ? null : widget.annule),
          NuitBouton.rouge(
            n > 1 ? 'Valider ($n)' : 'Valider',
            occupe: occupe,
            onTap: widget.valide,
          ),
        ),
      ],
    );
  }
}

/// Une flèche verte pour celui qui entre, rouge pour celui qui sort.
class EchangeNuit extends StatelessWidget {
  const EchangeNuit({
    required this.entre,
    required this.sort,
    this.grand = false,
    super.key,
  });

  final String entre;
  final String sort;

  /// Tant qu'il n'est pas validé : les flèches sont un peu plus grandes.
  final bool grand;

  @override
  Widget build(BuildContext context) => Semantics(
        label: LiveSubstitutionLine.describe(
          playerInName: entre,
          playerOutName: sort,
        ),
        child: ExcludeSemantics(
          child: Wrap(
            spacing: grand ? 15 : 12,
            children: [
              _cote(NuitIcones.monte, NuitCouleurs.oui, entre),
              _cote(NuitIcones.descend, NuitCouleurs.non, sort),
            ],
          ),
        ),
      );

  Widget _cote(IconData icone, Color couleur, String nom) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: grand ? 6 : 3,
        children: [
          Icon(icone, size: grand ? 24 : 20, color: couleur),
          Flexible(
            child: Text(
              nom,
              style: grand
                  ? NuitTexte.texte
                  : NuitTexte.texte.copyWith(height: 20 / 18),
            ),
          ),
        ],
      );
}

/// Des lignes séparées d'un trait qui ne va pas jusqu'au bord. Il se pose sur
/// la ligne, sans l'agrandir.
class SousUnTraitNuit extends StatelessWidget {
  const SousUnTraitNuit({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          child,
          const Positioned(
            left: NuitMesures.marge,
            right: NuitMesures.marge,
            top: 0,
            height: 1,
            child: ColoredBox(color: NuitCouleurs.trait),
          ),
        ],
      );
}

/// Un but dans la liste : les nôtres à gauche, les leurs à droite.
class ButLiveNuit extends StatelessWidget {
  const ButLiveNuit(
    this.but, {
    this.menu,
    this.feuille = false,
    super.key,
  });

  final MatchLiveEvent but;
  final Widget? menu;

  /// Dans la feuille du journal, aligné sur son titre.
  final bool feuille;

  @override
  Widget build(BuildContext context) {
    final eux = but.type == MatchLiveEventType.goalThem;
    final couleur = eux ? NuitCouleurs.non : NuitCouleurs.encre;
    final (own, adverse) = (but.scoreOwnAfter, but.scoreAdverseAfter);
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: EdgeInsets.fromLTRB(
        feuille ? 20 : 14,
        8,
        menu == null ? 14 : 4,
        8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              mainAxisAlignment:
                  eux ? MainAxisAlignment.end : MainAxisAlignment.start,
              spacing: 10,
              children: [
                Icon(NuitIcones.ballon, size: 22, color: couleur),
                Flexible(
                  child: Column(
                    crossAxisAlignment:
                        eux ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                    children: [
                      Text(
                        liveGoalLabel(but),
                        textAlign: eux ? TextAlign.right : TextAlign.left,
                        style: NuitTexte.texte
                            .copyWith(color: couleur, height: 20 / 18),
                      ),
                      if (own != null && adverse != null)
                        Text('$own – $adverse', style: NuitTexte.petit.enGris),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          MinuteNuit(but.minute),
          if (menu != null) ...[const SizedBox(width: 4), menu!],
        ],
      ),
    );
  }
}

class MinuteNuit extends StatelessWidget {
  const MinuteNuit(this.minute, {super.key});

  final int minute;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 29),
        child: Text(
          '$minute’',
          textAlign: TextAlign.right,
          semanticsLabel: '${AppFormats.ordinalFeminine(minute)} minute',
          style: NuitTexte.texte.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
}

/// La feuille des systèmes. Rend le code choisi.
Future<String?> choisisSystemeNuit(
  BuildContext context, {
  required String titre,
  required String code,
}) =>
    nuitFeuilleLongue<String>(
      context,
      titre: titre,
      contenu: (context) => NuitGrille(
        [
          for (final f in footballFormations)
            if (f.code == code)
              NuitEnVue(
                child: NuitChoixLong(
                  f.code,
                  choisi: true,
                  onTap: () => Navigator.pop(context, f.code),
                ),
              )
            else
              NuitChoixLong(f.code,
                  onTap: () => Navigator.pop(context, f.code)),
        ],
        dehors: EdgeInsets.zero,
      ),
    );
