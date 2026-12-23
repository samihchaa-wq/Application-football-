import 'package:flutter/material.dart';

/// Zone cliquable accessible : atteinte au clavier (Tab), activée par Entrée
/// ou Espace, annoncée comme un bouton par les lecteurs d'écran, avec un
/// contour visible quand elle a le focus.
///
/// À utiliser à la place d'un `GestureDetector` nu quand le toucher est la
/// seule façon d'agir (joueur du terrain, zone où déposer un joueur).
/// Sans [onTap], le contenu est rendu tel quel.
class PfTapTarget extends StatefulWidget {
  const PfTapTarget({
    super.key,
    required this.onTap,
    required this.semanticLabel,
    required this.child,
    this.borderRadius = 12,
    this.isZone = false,
  });

  /// Vrai pour une zone qui contient d'autres contrôles (liste, section) :
  /// leur sémantique reste lue, la zone s'ajoute comme un bouton à part.
  final bool isZone;

  final VoidCallback? onTap;
  final String semanticLabel;
  final Widget child;
  final double borderRadius;

  @override
  State<PfTapTarget> createState() => _PfTapTargetState();
}

class _PfTapTargetState extends State<PfTapTarget> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    if (onTap == null) return widget.child;
    // Contenu exclu, mais pas le focus : sinon un lecteur d'écran n'annonçait
    // rien quand on arrivait ici avec Tab.
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      onTap: onTap,
      container: true,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: !widget.isZone,
          onTap: onTap,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: _focused
                  ? Border.all(
                      color: Theme.of(context).colorScheme.primary,
                      width: 2,
                    )
                  : null,
            ),
            child: ExcludeSemantics(
              excluding: !widget.isZone,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
