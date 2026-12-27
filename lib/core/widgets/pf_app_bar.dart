import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/badges/presentation/badge_trophy_button.dart';
import 'package:petit_filet/features/notifications/presentation/notification_inbox_button.dart';
import 'package:petit_filet/features/season_wrapped/presentation/ceremony_entry_button.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_entry_button.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/pf_labeled_button.dart';
import 'package:go_router/go_router.dart';

/// Clé stable du badge club qui ramène au calendrier.
const pfClubHomeBadgeKey = ValueKey<String>('club-home-badge');

/// Barre supérieure commune de l'application.
class PfAppBar extends AppBar {
  PfAppBar({
    required Widget title,
    super.key,
    List<Widget>? actions,
    super.bottom,
    super.leading,
  }) : super(
          toolbarHeight: NouveauDesign.actif ? 52 : 60,
          titleSpacing: 0,
          centerTitle: false,
          flexibleSpace: NouveauDesign.actif ? null : const _HeaderBackdrop(),
          title: _PfTitleBar(
            pageName: title,
            actions: actions,
          ),
        );
}

void _returnToCalendar(BuildContext context) {
  final router = GoRouter.of(context);
  final navigator = Navigator.of(context);

  // Les écrans ouverts directement avec Navigator.push(MaterialPageRoute(...))
  // ne font pas partie de la pile déclarative de GoRouter. Si le routeur est
  // déjà sur /matches derrière eux, router.go('/matches') est donc un no-op et
  // l'écran impératif reste visible. On retire uniquement ces routes pageless
  // avant d'effectuer la navigation absolue vers le Calendrier.
  navigator.popUntil((route) => route.settings is Page || route.isFirst);
  router.go('/matches');
}

/// Badge du club réutilisable pour les en-têtes hors [PfAppBar].
///
/// Sa destination est volontairement absolue : quel que soit l'historique de
/// navigation, un appui revient toujours à la racine Calendrier.
class PfClubHomeButton extends StatelessWidget {
  const PfClubHomeButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Retour au calendrier',
      // Pas d'effet visuel au toucher : l'écusson renvoie au calendrier sans
      // faire apparaître de carré gris. Pas d'infobulle non plus : sur mobile,
      // un appui long l'affichait par-dessus l'en-tête sans rien apporter.
      // InkWell : atteignable à la touche Tab, sans effet au toucher.
      child: InkWell(
        key: pfClubHomeBadgeKey,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        onTap: () => _returnToCalendar(context),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Image(
              image: ClubIdentity.crestImage,
              height: 42,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderBackdrop extends StatelessWidget {
  const _HeaderBackdrop();

  @override
  Widget build(BuildContext context) {
    // Pas de flou d'arrière-plan : le contenu ne passe jamais sous la barre
    // (aucun Scaffold n'étend son corps derrière elle), le flou ne portait
    // donc que sur un fond uni et restait invisible. Il coûtait pourtant un
    // recalcul à chaque image pendant le défilement, surtout sur iPhone.
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppTheme.surface.withValues(alpha: .94),
            AppTheme.surface.withValues(alpha: .74),
          ],
        ),
        border: Border(
          bottom: BorderSide(
            color: AppTheme.accent.withValues(alpha: .22),
          ),
        ),
      ),
    );
  }
}

class _PfTitleBar extends StatelessWidget {
  const _PfTitleBar({
    required this.pageName,
    this.actions,
  });

  final Widget pageName;
  final List<Widget>? actions;

  /// Page sans titre écrit : les boutons disposent de toute la largeur.
  bool get noTitle => pageName is SizedBox;

  Widget _actionsRow() => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [...?actions],
      );

  /// Actions séparées par un [_ActionsGap] : celles d'avant collées à gauche,
  /// celles d'après collées à droite.
  Widget _splitActionsRow(int gapIndex, double width) {
    Widget group(List<Widget> items) => Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: items,
        );
    return FittedBox(
      fit: BoxFit.scaleDown,
      // Au moins toute la largeur ; plus large si le contenu l'exige, et c'est
      // alors le FittedBox qui réduit l'ensemble.
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: width),
        child: IntrinsicWidth(
            child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            group(actions!.sublist(0, gapIndex)),
            group(actions!.sublist(gapIndex + 1)),
          ],
        )),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Sans flèche, le nouveau titre s'aligne sur le texte des bulles.
      padding: NouveauDesign.actif &&
              !noTitle &&
              ModalRoute.of(context)?.impliesAppBarDismissal != true
          ? const EdgeInsets.only(left: 24, right: AppSpacing.screenGutter)
          : const EdgeInsets.symmetric(horizontal: AppSpacing.screenGutter),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (!noTitle)
            Expanded(
              child: DefaultTextStyle.merge(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.left,
                style: NouveauDesign.actif
                    ? NuitTexte.grand
                    : Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w400,
                          letterSpacing: -.3,
                        ),
                child: pageName,
              ),
            ),
          if (actions?.isNotEmpty ?? false) ...[
            if (!noTitle) const SizedBox(width: 6),
            if (noTitle)
              // Sans titre : toute la largeur, avec réduction si trop étroit.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final gap = actions!.indexWhere((a) => a is _ActionsGap);
                    if (gap >= 0) return _splitActionsRow(gap, box.maxWidth);
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: _actionsRow(),
                    );
                  },
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 60),
                child: _actionsRow(),
              ),
          ],
        ],
      ),
    );
  }
}

/// [labeled] écrit le nom à droite des boutons ; la barre se réduit
/// légèrement si l'écran est trop étroit.
///
/// [enPremier] : un bouton de la page, juste avant l'armoire à badges.
List<Widget> pfHomeActions(
  BuildContext context, {
  bool labeled = false,
  Widget? enPremier,
}) {
  return _homeActions(context, labeled, enPremier);
}

/// Repère : sépare les actions collées à gauche de celles collées à droite.
class _ActionsGap extends SizedBox {
  const _ActionsGap();
}

List<Widget> _homeActions(
  BuildContext context,
  bool labeled, [
  Widget? enPremier,
]) =>
    [
      // Pages aux boutons nommés : la cloche à gauche, le reste à droite.
      if (labeled) const NotificationInboxButton(compact: true),
      if (labeled) const _ActionsGap(),
      // La cérémonie à gauche du récap.
      const CeremonyEntryButton(),
      const SeasonWrappedEntryButton(),
      if (enPremier != null) enPremier,
      BadgeTrophyButton(showLabel: labeled),
      if (!labeled) ...[
        if (!NouveauDesign.actif) const SizedBox(width: 2),
        const NotificationInboxButton(),
      ],
      if (!NouveauDesign.actif) const SizedBox(width: 2),
      _settingsButton(context, labeled),
    ];

Widget _settingsButton(BuildContext context, bool labeled) {
  if (NouveauDesign.actif && !labeled) {
    return NuitIcone(
      NuitIcones.settings,
      nom: 'Paramètres',
      onTap: () => context.push('/more'),
    );
  }
  final button = IconButton(
    tooltip: 'Paramètres',
    iconSize: 27,
    visualDensity: VisualDensity.compact,
    padding: const EdgeInsets.all(7),
    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    style: IconButton.styleFrom(
      foregroundColor: AppTheme.textSecondary,
      backgroundColor: AppTheme.surfaceHigh.withValues(alpha: .46),
    ),
    icon: const Icon(Icons.settings_outlined),
    onPressed: () => context.push('/more'),
  );
  return labeled
      ? PfLabeledButton(
          label: 'Paramètres',
          color: AppTheme.textSecondary,
          backgroundColor: AppTheme.surfaceHigh.withValues(alpha: .46),
          borderColor: Colors.transparent,
          icon: const Icon(
            Icons.settings_outlined,
            size: 24,
            color: AppTheme.textSecondary,
          ),
          onTap: () => context.push('/more'),
        )
      : button;
}
