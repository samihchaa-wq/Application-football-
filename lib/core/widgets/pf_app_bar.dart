import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/features/badges/presentation/badge_trophy_button.dart';
import 'package:petit_filet/features/notifications/presentation/notification_inbox_button.dart';
import 'package:petit_filet/features/season_wrapped/presentation/ceremony_entry_button.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_entry_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Barre supérieure commune de l'application.
class PfAppBar extends AppBar {
  PfAppBar({
    required Widget title,
    super.key,
    List<Widget>? actions,
    super.bottom,
    super.leading,
  }) : super(
          toolbarHeight: 52,
          titleSpacing: 0,
          centerTitle: false,
          flexibleSpace: null,
          title: _PfTitleBar(
            pageName: title,
            actions: actions,
          ),
        );
}

class _PfTitleBar extends StatelessWidget {
  const _PfTitleBar({
    required this.pageName,
    this.actions,
  });

  final Widget pageName;
  final List<Widget>? actions;

  Widget _actionsRow() => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [...?actions],
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Sans flèche, le nouveau titre s'aligne sur le texte des bulles.
      padding: ModalRoute.of(context)?.impliesAppBarDismissal != true
          ? const EdgeInsets.only(left: 24, right: AppSpacing.screenGutter)
          : const EdgeInsets.symmetric(horizontal: AppSpacing.screenGutter),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: DefaultTextStyle.merge(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.left,
              style: NuitTexte.grand,
              child: pageName,
            ),
          ),
          if (actions?.isNotEmpty ?? false) ...[
            const SizedBox(width: 6),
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

/// Les boutons ronds de l'en-tête des onglets.
List<Widget> pfHomeActions(BuildContext context) => [
      // La cérémonie à gauche du récap.
      const CeremonyEntryButton(),
      const SeasonWrappedEntryButton(),
      const BadgeTrophyButton(),
      const NotificationInboxButton(),
      NuitIcone(
        NuitIcones.settings,
        nom: 'Paramètres',
        onTap: () => context.push('/more'),
      ),
    ];
