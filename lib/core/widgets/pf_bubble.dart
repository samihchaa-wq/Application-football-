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
    if (NouveauDesign.actif) {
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
    final text = Theme.of(context).textTheme;
    final titleText = Text(
      title,
      style: TextStyle(
        fontFamily: AppTheme.displayFont,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 1.4,
        height: 1.1,
        color: titleColor ?? border,
      ),
    );
    final trailingText = trailing == null
        ? null
        : Text(
            trailing!,
            textAlign: TextAlign.end,
            style: text.labelMedium?.copyWith(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          );
    // Wrap : avec un texte très agrandi, la mention de droite passe sous le
    // titre au lieu d'être coupée par « … ».
    final band = Container(
      color: Colors.black.withValues(alpha: .24),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 2,
          children: [titleText, if (trailingText != null) trailingText],
        ),
      ),
    );
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        band,
        Padding(padding: padding, child: child),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: surface,
      shape: PfCardBorder(
        radius: AppTheme.radiusMd,
        borderColor: border,
        borderWidth: 1.2,
        flat: true,
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}
