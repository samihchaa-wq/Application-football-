import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/widgets/kit_jersey.dart';
import 'package:flutter/material.dart';

/// Vignette d'un maillot proposé pour un match, avec son cadre quand il est
/// choisi. Partagée par le formulaire de création et celui de modification
/// d'un match.
/// Rangée des maillots proposés. Chaque vignette prend une part égale de la
/// largeur disponible, pour que les maillots restent sur une seule ligne quelle
/// que soit la taille de l'écran (plafonnés pour ne pas devenir énormes sur
/// tablette).
class JerseyOptionPicker extends StatelessWidget {
  const JerseyOptionPicker({
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final JerseyOption? selected;

  /// Reçoit le maillot choisi, ou `null` quand on retape sur celui déjà
  /// sélectionné. `null` désactive la sélection.
  final ValueChanged<JerseyOption?>? onChanged;

  static const double _spacing = 10;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: ClubKits.revision,
      builder: (context, _, __) => _buildRow(),
    );
  }

  Widget _buildRow() {
    // Les maillots proposés par le club, plus celui déjà choisi pour ce match
    // s'il a été retiré depuis : il reste visible et désélectionnable.
    final options = [
      for (final option in JerseyOption.values)
        if (option.kit.enabled || option == selected) option,
    ];
    if (NouveauDesign.actif) {
      return NuitGrille(
        dehors: EdgeInsets.zero,
        [
          for (final o in options)
            _MaillotNuit(
              option: o,
              choisi: o == selected,
              onTap: onChanged == null
                  ? null
                  : () => onChanged!(o == selected ? null : o),
            ),
        ],
      );
    }
    // Le nombre de maillots n'est plus plafonné : défilement horizontal
    // plutôt qu'une rangée qui devient illisible ou déborde.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: _spacing),
            SizedBox(
              width: 94,
              child: JerseyOptionTile(
                option: options[i],
                selected: selected == options[i],
                onTap: onChanged == null
                    ? null
                    : () => onChanged!(
                          selected == options[i] ? null : options[i],
                        ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MaillotNuit extends StatelessWidget {
  const _MaillotNuit({
    required this.option,
    required this.choisi,
    required this.onTap,
  });

  final JerseyOption option;
  final bool choisi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        selected: choisi,
        label: option.label,
        excludeSemantics: true,
        onTap: onTap,
        child: NuitAppui(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
            decoration: BoxDecoration(
              color: NuitCouleurs.sol,
              borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
            ),
            foregroundDecoration: choisi
                ? BoxDecoration(
                    border: Border.all(color: Colors.white, width: 3),
                    borderRadius:
                        BorderRadius.circular(NuitMesures.rayonBouton),
                  )
                : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 44,
                  height: 50.3,
                  child: KitJersey(
                    kit: option.kit,
                    tour: TourMaillot.fin,
                    semanticLabel: 'Maillot',
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  option.label,
                  textAlign: TextAlign.center,
                  style: NuitTexte.texte.copyWith(
                    height: 20 / 18,
                    color: choisi ? Colors.white : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class JerseyOptionTile extends StatelessWidget {
  const JerseyOptionTile({
    required this.option,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final JerseyOption option;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Le maillot choisi doit se voir au premier coup d'œil, quelle que soit la
    // couleur du maillot : cadre rouge + fond teinté autour de la tuile
    // (pas de coche : elle masquait le maillot). La bordure garde la même
    // épaisseur choisie ou non : rien ne bouge au toucher.
    final accent = AppTheme.primaryBright;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            key: selected ? const ValueKey('jersey-selected-frame') : null,
            decoration: BoxDecoration(
              color: selected ? AppTheme.primary.withValues(alpha: .16) : null,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                width: 2,
                color: selected ? accent : Colors.transparent,
              ),
            ),
            child: AspectRatio(
              aspectRatio: 96 / 128,
              child: Stack(
                children: [
                  Positioned.fill(
                    bottom: 20,
                    child: Center(
                      child: SizedBox(
                        width: 76,
                        child: Stack(
                          children: [
                            // Le choix concerne la tenue du match : celle des
                            // joueurs. Le gardien porte sa déclinaison automatique.
                            KitJersey(
                                kit: option.kit, semanticLabel: 'Maillot'),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Text(
                      option.label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: selected ? accent : null,
                          ),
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
