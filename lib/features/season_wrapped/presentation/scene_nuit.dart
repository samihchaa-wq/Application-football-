import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/word_safe_text.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';

/// L'or de la cérémonie.
const orCeremonie = Color(0xFFFFD96A);

/// Le récap et la cérémonie : plein cadre, sans menu. En haut, où j'en suis,
/// le titre et la croix ; en bas, les boutons, posés sur la couleur du fond.
class SceneNuit extends StatelessWidget {
  const SceneNuit({
    required this.titre,
    required this.surFerme,
    required this.corps,
    this.fond,
    this.faits = 0,
    this.total = 0,
    this.encre,
    this.actions = const [],
    this.sous,
    this.bas = const [],
    super.key,
  });

  final String titre;
  final VoidCallback surFerme;
  final Widget corps;

  /// Sans couleur : celle qui est derrière.
  final Color? fond;

  /// Les traits du haut : [faits] allumés sur [total].
  final int faits;
  final int total;

  /// La couleur du titre et des traits, sinon celle des textes et du blanc.
  final Color? encre;
  final List<Widget> actions;

  /// Reste sous le titre pendant que le reste défile.
  final Widget? sous;
  final List<Widget> bas;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: fond ?? Colors.transparent,
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: NuitMesures.largeurMax),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (total > 0) _traits(),
                  _entete(),
                  if (sous != null) sous!,
                  Expanded(child: corps),
                  if (bas.isNotEmpty)
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                        child: SousLeMot(
                          ecart: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (i, b) in bas.indexed) ...[
                                if (i > 0) const SizedBox(height: 8),
                                b,
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _traits() => Semantics(
        label: 'Écran $faits sur $total',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: Row(
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) SizedBox(width: total > 12 ? 3 : 4),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 4,
                    decoration: BoxDecoration(
                      color: (encre ?? Colors.white).withValues(
                          alpha: i < faits ? 1 : (encre == null ? .3 : .25)),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );

  Widget _entete() => Padding(
        padding: const EdgeInsets.only(left: 24, right: 14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: WordSafeText(
                    titre,
                    minScale: .4,
                    style: NuitTexte.grand.copyWith(color: encre),
                  ),
                ),
              ),
              ...actions,
              NuitIcone(
                key: const ValueKey('wrapped-close-button'),
                NuitIcones.rcFermer,
                nom: 'Fermer',
                onTap: surFerme,
              ),
            ],
          ),
        ),
      );
}

/// Le contenu d'une scène : il défile s'il est plus haut que l'écran.
class CorpsNuit extends StatelessWidget {
  const CorpsNuit({
    required this.enfants,
    this.marge = EdgeInsets.zero,
    this.pose = MainAxisAlignment.start,
    super.key,
  });

  final List<Widget> enfants;
  final EdgeInsets marge;
  final MainAxisAlignment pose;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Padding(
              padding: marge,
              child: Column(
                mainAxisAlignment: pose,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: enfants,
              ),
            ),
          ),
        ),
      );
}

/// Un texte sur des lignes de longueurs voisines : pas de mot seul à la fin.
class TexteEquilibreNuit extends StatelessWidget {
  const TexteEquilibreNuit(this.texte,
      {required this.style, this.align, super.key});

  final String texte;
  final TextStyle style;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final m = CalendarMesuresNuit(
            largeur: c.maxWidth,
            echelle: MediaQuery.textScalerOf(context),
          );
          return Align(
            alignment: align == TextAlign.center
                ? Alignment.center
                : Alignment.centerLeft,
            heightFactor: 1,
            child: SizedBox(
              // Un mot plus large que la page : il rétrécit, seul cas où
              // l'équilibre ne change rien.
              width: m.motDe(texte, style) > c.maxWidth
                  ? c.maxWidth
                  : m.equilibre(texte, style, c.maxWidth),
              child: WordSafeText(
                texte,
                minScale: .4,
                textAlign: align,
                style: style,
              ),
            ),
          );
        },
      );
}
