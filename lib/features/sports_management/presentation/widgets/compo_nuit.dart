import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_presentation.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';

/// L'onglet Compo contre un adversaire, dans le nouveau design : une bulle en
/// haut, le terrain en pleine largeur, les remplaçants dessous.

/// Texte très agrandi sur un petit écran : l'un sous l'autre.
bool compoDessous(BuildContext context) {
  final media = MediaQuery.of(context);
  return media.textScaler.scale(1) > 1.35 && media.size.width < 500;
}

/// Un bouton noir de la bulle du haut, sur une ligne ou deux.
class BoutonHautNuit extends StatelessWidget {
  const BoutonHautNuit(this.texte,
      {required this.onTap, this.icone, super.key});

  final String texte;
  final IconData? icone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        enabled: onTap != null,
        label: texte,
        child: Opacity(
          opacity: onTap == null ? .42 : 1,
          child: NuitAppui(
            onTap: onTap,
            child: ExcludeSemantics(
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: icone == null
                    ? const EdgeInsets.symmetric(horizontal: 10, vertical: 4)
                    : const EdgeInsets.fromLTRB(11, 4, 16, 4),
                decoration: BoxDecoration(
                  color: NuitCouleurs.sol,
                  borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 9,
                  children: [
                    if (icone != null) Icon(icone, size: 24),
                    Flexible(
                      child: Text(
                        texte,
                        textAlign: TextAlign.center,
                        style: NuitTexte.texte.copyWith(height: 20 / 18),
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

/// Le coach prépare : le dispositif à gauche, la simulation à droite.
class HautPrepareNuit extends StatelessWidget {
  const HautPrepareNuit({
    required this.code,
    required this.surDispositif,
    this.surSimule,
    this.simulation = true,
    super.key,
  });

  final String code;
  final ValueChanged<String>? surDispositif;
  final VoidCallback? surSimule;

  /// Un match terminé ne se simule pas.
  final bool simulation;

  @override
  Widget build(BuildContext context) {
    final choix = Semantics(
      container: true,
      button: true,
      enabled: surDispositif != null,
      label: 'Dispositif $code',
      child: Opacity(
        opacity: surDispositif == null ? .42 : 1,
        child: NuitAppui(
          onTap: surDispositif == null ? null : () => _ouvre(context),
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.fromLTRB(12, 6, 7, 6),
              decoration: BoxDecoration(
                color: NuitCouleurs.sol,
                borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 1,
                      children: [
                        Text(
                          'Dispositif',
                          style:
                              NuitTexte.petit.enGris.copyWith(height: 18 / 15),
                        ),
                        Text(code, style: NuitTexte.texte.enDemi),
                      ],
                    ),
                  ),
                  const Icon(
                    NuitIcones.bas,
                    size: 24,
                    color: NuitCouleurs.gris,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final simule = BoutonHautNuit('Simuler une composition', onTap: surSimule);
    return NuitBulle(
      interieur: const EdgeInsets.all(10),
      child: !simulation
          ? choix
          : compoDessous(context)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [choix, simule],
                )
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      Expanded(child: choix),
                      Expanded(child: simule),
                    ],
                  ),
                ),
    );
  }

  Future<void> _ouvre(BuildContext context) async {
    final choisi = await nuitFeuille<String>(
      context,
      titre: 'Dispositif',
      contenu: (context) {
        final media = MediaQuery.of(context);
        final n =
            media.textScaler.scale(1) > 1.35 && media.size.width < 340 ? 1 : 2;
        return Column(
          spacing: 8,
          children: [
            for (var i = 0; i < footballFormations.length; i += n)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    for (var k = i; k < i + n; k++)
                      Expanded(
                        child: k < footballFormations.length
                            ? _code(context, footballFormations[k].code)
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
    if (choisi != null) surDispositif?.call(choisi);
  }

  Widget _code(BuildContext context, String c) => Semantics(
        selected: c == code,
        child: c == code
            ? NuitBouton.rouge(c, onTap: () => Navigator.pop(context, c))
            : NuitBouton.noir(c, onTap: () => Navigator.pop(context, c)),
      );
}

/// Une phrase seule, dans sa bulle.
class PhraseNuit extends StatelessWidget {
  const PhraseNuit(this.texte, {super.key});

  final String texte;

  @override
  Widget build(BuildContext context) => NuitBulle(
        interieur: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
        child: Text(
          texte,
          textAlign: TextAlign.center,
          style: NuitTexte.texte,
        ),
      );
}

/// La composition est publiée : ce que l'équipe joue, et la vidéo.
class HautPublieNuit extends StatelessWidget {
  const HautPublieNuit({
    required this.code,
    required this.surVideo,
    this.coach = false,
    this.video = true,
    super.key,
  });

  final String? code;
  final VoidCallback? surVideo;
  final bool coach;

  /// Le club montre la vidéo.
  final bool video;

  @override
  Widget build(BuildContext context) {
    final mots = Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            coach || code == null ? 'Composition publiée' : 'Dispositif',
            style: NuitTexte.petit.enGris.copyWith(height: 18 / 15),
          ),
          if (code != null)
            Text(
              coach ? 'Dispositif ${code!.replaceFirst(' ', '\u00A0')}' : code!,
              style: NuitTexte.texte.enDemi.copyWith(height: 22 / 18),
            ),
        ],
      ),
    );
    final bouton = BoutonHautNuit(
      'Aperçu de la vidéo',
      icone: NuitIcones.play,
      onTap: surVideo,
    );
    return NuitBulle(
      interieur: const EdgeInsets.all(10),
      child: !video
          ? Align(alignment: Alignment.centerLeft, child: mots)
          : compoDessous(context)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [mots, bouton],
                )
              : Row(
                  spacing: 8,
                  children: [Expanded(child: mots), bouton],
                ),
    );
  }
}

/// La composition publiée, à lire : le terrain et les remplaçants.
class CompoPublieeNuit extends StatelessWidget {
  const CompoPublieeNuit({
    required this.matchId,
    required this.onze,
    required this.banc,
    this.landing,
    this.choix,
    super.key,
  });

  final String? matchId;

  /// Déjà calés sur leur poste.
  final List<MatchCompositionEntry> onze;
  final List<MatchCompositionEntry> banc;

  /// Repères du terrain pour la vidéo de la compo, qui s'y pose.
  final CompositionLanding? landing;
  final ChoixNuit? choix;

  @override
  Widget build(BuildContext context) {
    final equipe = EquipeNuit.lecture(onze, banc: banc);
    return MatchCompositionKitScope(
      matchId: matchId,
      child: Column(
        key: landing?.area,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: NuitMesures.espace),
            child: TerrainNuit(
              equipe: equipe,
              terrainKey: landing?.pitch,
              choix: choix,
            ),
          ),
          BancNuit(equipe: equipe, choix: choix),
        ],
      ),
    );
  }
}

/// La composition ne se modifie plus ici : le Live prend la suite.
class VerrouNuit extends StatelessWidget {
  const VerrouNuit({required this.surLive, super.key});

  final VoidCallback surLive;

  @override
  Widget build(BuildContext context) {
    final phrase = Row(
      spacing: 10,
      children: [
        const SizedBox(width: 0),
        const Icon(NuitIcones.verrou, size: 24, color: NuitCouleurs.ambre),
        Expanded(
          child: Text(
            'Composition modifiable depuis le Live, jusqu’au coup d’envoi.',
            style: NuitTexte.texte.copyWith(height: 20 / 18),
          ),
        ),
      ],
    );
    final live = NuitBouton.rouge(
      'Ouvrir le Live',
      onTap: surLive,
      large: compoDessous(context),
    );
    return compoDessous(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [phrase, live],
          )
        : Row(spacing: 10, children: [Expanded(child: phrase), live]);
  }
}

/// Deux boutons en bas : un petit noir à gauche, le rouge prend le reste.
class BasDeuxNuit extends StatelessWidget {
  const BasDeuxNuit({required this.gauche, required this.droite, super.key});

  final Widget gauche;
  final Widget droite;

  @override
  Widget build(BuildContext context) => compoDessous(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [gauche, droite],
        )
      : IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [gauche, Expanded(child: droite)],
          ),
        );
}
