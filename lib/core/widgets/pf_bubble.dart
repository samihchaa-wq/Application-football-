import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/pf_card_border.dart';

/// Bulle commune des écrans : un bandeau titre sombre (comme les cartes du
/// Calendrier), puis un corps teinté avec un liseré clair. La couleur dit le
/// sens (marine = championnat, bleu clair = amical, or = récompense…).
class PfBubble extends StatelessWidget {
  const PfBubble({
    super.key,
    required this.surface,
    required this.border,
    required this.title,
    required this.child,
    this.trailing,
    this.titleColor,
    this.onTap,
    this.padding = const EdgeInsets.fromLTRB(14, 12, 14, 12),
  });

  final Color surface;
  final Color border;

  /// Titre du bandeau, en capitales espacées.
  final String title;

  /// Mention à droite du bandeau (type de match, date…).
  final String? trailing;

  /// Couleur du titre ; par défaut celle du liseré.
  final Color? titleColor;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final contenu = NuitBulle(
      titre: title,
      droite: trailing,
      teinte: NuitTeinte.proche(surface),
      interieur: padding.resolve(Directionality.of(context)),
      dehors: EdgeInsets.zero,
      child: child,
    );
    return onTap == null
        ? contenu
        : NuitAppui(
            onTap: onTap,
            echelle: .98,
            rayon: NuitMesures.rayonBulle,
            child: contenu,
          );
  }
}
