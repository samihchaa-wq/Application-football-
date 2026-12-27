import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

/// Une question ou un petit formulaire au milieu de l'écran.
///
/// Mêmes réglages qu'un [AlertDialog]. Avec le nouveau design, les boutons
/// prennent toute la largeur : noir à gauche pour renoncer, rouge à droite.
class PfDialogue extends StatelessWidget {
  const PfDialogue({
    super.key,
    this.icon,
    this.title,
    this.content,
    this.actions,
    this.scrollable = false,
    this.insetPadding,
    this.contentPadding,
    this.titlePadding,
    this.actionsPadding,
    this.actionsAlignment,
    this.backgroundColor,
    this.shape,
    this.semanticLabel,
    this.constraints,
  });

  final Widget? icon;
  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;
  final bool scrollable;
  final EdgeInsets? insetPadding;
  final EdgeInsetsGeometry? contentPadding;
  final EdgeInsetsGeometry? titlePadding;
  final EdgeInsetsGeometry? actionsPadding;
  final MainAxisAlignment? actionsAlignment;
  final Color? backgroundColor;
  final ShapeBorder? shape;
  final String? semanticLabel;
  final BoxConstraints? constraints;

  /// Sur deux lignes, les mots d'un bouton restent au milieu et se rapprochent.
  static ButtonStyle? _serre(ButtonStyle? style) => style?.copyWith(
        foregroundBuilder: (_, __, mot) => DefaultTextStyle.merge(
          textAlign: TextAlign.center,
          child: mot ?? const SizedBox(),
        ),
        textStyle: WidgetStateProperty.resolveWith(
          (etats) => style.textStyle?.resolve(etats)?.copyWith(height: 20 / 18),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (!NouveauDesign.actif) {
      return AlertDialog(
        icon: icon,
        title: title,
        content: content,
        actions: actions,
        scrollable: scrollable,
        insetPadding: insetPadding,
        contentPadding: contentPadding,
        titlePadding: titlePadding,
        actionsPadding: actionsPadding,
        actionsAlignment: actionsAlignment,
        backgroundColor: backgroundColor,
        shape: shape,
        semanticLabel: semanticLabel,
        constraints: constraints,
      );
    }
    final theme = Theme.of(context);
    // Un contenu qui défile lui-même garde sa place ; sinon tout défile.
    Widget? corps = content == null
        ? null
        : DefaultTextStyle(style: NuitTexte.texte.enGris, child: content!);
    if (corps != null) {
      corps = Flexible(
        child: scrollable ? SingleChildScrollView(child: corps) : corps,
      );
    }
    return Dialog(
      clipBehavior: Clip.antiAlias,
      semanticsRole: SemanticsRole.alertDialog,
      constraints: constraints ?? const BoxConstraints(maxWidth: 480),
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: semanticLabel,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null)
                Semantics(
                  header: true,
                  child:
                      DefaultTextStyle(style: NuitTexte.grand, child: title!),
                ),
              if (title != null && corps != null) const SizedBox(height: 8),
              if (corps != null) corps,
              if (actions?.isNotEmpty ?? false) ...[
                const SizedBox(height: 20),
                Theme(
                  data: theme.copyWith(
                    textButtonTheme: TextButtonThemeData(
                      style: _serre(theme.outlinedButtonTheme.style),
                    ),
                    filledButtonTheme: FilledButtonThemeData(
                      style: _serre(theme.filledButtonTheme.style),
                    ),
                  ),
                  child: actions!.length == 2
                      ? NuitDuo(actions!.first, actions!.last)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (i, a) in actions!.indexed) ...[
                              if (i > 0) const SizedBox(height: 10),
                              a,
                            ],
                          ],
                        ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
