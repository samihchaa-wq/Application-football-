import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Garantit un ordre de focus prévisible et un défilement utilisable au clavier,
/// à la souris et au tactile sur toutes les plateformes.
///
/// La vue suit également le focus : sans cela, la navigation au clavier
/// démarrait sur les fiches de matchs terminés situées plus de 1 600 px
/// au-dessus de la fenêtre, et il fallait dix-sept tabulations devant un écran
/// figé avant qu'un élément visible ne réagisse (échec WCAG 2.4.7).
class PfAccessibilityScope extends StatefulWidget {
  const PfAccessibilityScope({required this.child, super.key});

  final Widget child;

  @override
  State<PfAccessibilityScope> createState() => _PfAccessibilityScopeState();
}

class _PfAccessibilityScopeState extends State<PfAccessibilityScope> {
  FocusNode? _lastFocused;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChange);
    super.dispose();
  }

  void _handleFocusChange() {
    final node = FocusManager.instance.primaryFocus;
    if (node == null || identical(node, _lastFocused)) return;
    _lastFocused = node;

    // Un focus pris au doigt est déjà à l'écran : seul le parcours au clavier
    // a besoin de ce rattrapage.
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
      return;
    }

    final focusContext = node.context;
    if (focusContext == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !focusContext.mounted) return;
      if (Scrollable.maybeOf(focusContext) == null) return;
      Scrollable.ensureVisible(
        focusContext,
        alignment: .5,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Flèches : sur le web, Flutter ne les relie qu'au défilement. On les
    // relie au déplacement du focus (comme Tab, mais dans la direction de la
    // flèche). Un champ de saisie, un curseur ou la visionneuse du bilan
    // gardent leurs propres flèches : leurs raccourcis sont plus bas dans
    // l'arbre et passent en premier.
    return Actions(
      actions: <Type, Action<Intent>>{
        DirectionalFocusIntent: _PfArrowAction(),
      },
      child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.arrowUp):
              DirectionalFocusIntent(TraversalDirection.up),
          SingleActivator(LogicalKeyboardKey.arrowDown):
              DirectionalFocusIntent(TraversalDirection.down),
          SingleActivator(LogicalKeyboardKey.arrowLeft):
              DirectionalFocusIntent(TraversalDirection.left),
          SingleActivator(LogicalKeyboardKey.arrowRight):
              DirectionalFocusIntent(TraversalDirection.right),
        },
        child: FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: ScrollConfiguration(
            behavior: const _PfScrollBehavior(),
            child: Semantics(
              container: true,
              explicitChildNodes: false,
              child: PfFocusRing(child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Contour discret autour de l'élément qui a le focus clavier.
///
/// Le reflet de focus de Material (un voile à 12 %) était presque invisible
/// sur le thème sombre. Le contour n'apparaît qu'au clavier (Tab, flèches),
/// jamais au toucher ni à la souris. Les champs de saisie n'en ont pas : leur
/// propre bordure change déjà de couleur.
class PfFocusRing extends StatefulWidget {
  const PfFocusRing({required this.child, super.key});

  final Widget child;

  /// Couleur du contour : blanc cassé fin, contraste élevé sans jaune criard.
  static const Color color = Color(0xFFE6EBF1);

  @override
  State<PfFocusRing> createState() => _PfFocusRingState();
}

class _PfFocusRingState extends State<PfFocusRing> {
  final GlobalKey _stackKey = GlobalKey();
  Rect? _rect;
  bool _tracking = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_update);
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_update);
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    super.dispose();
  }

  void _onHighlightMode(FocusHighlightMode _) => _update();

  Rect? _focusedRect() {
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
      return null;
    }
    final node = FocusManager.instance.primaryFocus;
    final focusContext = node?.context;
    if (node == null || focusContext == null || !focusContext.mounted) {
      return null;
    }
    // Les nœuds qui ne servent qu'à regrouper (route, page) n'ont pas de
    // contour : seul un élément qu'on peut actionner en reçoit un.
    if (!node.canRequestFocus || node.skipTraversal) return null;
    if (_isTextInput(focusContext)) return null;
    final box = focusContext.findRenderObject();
    final stack = _stackKey.currentContext?.findRenderObject();
    if (box is! RenderBox ||
        stack is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        !stack.attached) {
      return null;
    }
    final size = stack.size;
    // Avec l'échelle : les joueurs du terrain sont dessinés agrandis.
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(stack),
      Offset.zero & box.size,
    );
    // Élément gardé en mémoire par une liste alors qu'il est sorti de l'écran :
    // il n'a plus de position. Rectangle vide : aucun contour, mais on le suit
    // encore pour le remontrer s'il revient.
    if (!rect.isFinite) return Rect.zero;
    // Élément couvrant presque tout l'écran (la page elle-même, à côté du
    // menu ou sous le bandeau) : pas de contour.
    if (rect.width >= size.width * .6 && rect.height >= size.height * .75) {
      return null;
    }
    return rect;
  }

  /// Vrai si le focus est celui d'un champ de saisie (le nœud est posé sur un
  /// widget autour ou au-dessus du vrai champ selon les cas).
  bool _isTextInput(BuildContext focusContext) {
    if (focusContext.widget is EditableText ||
        focusContext.findAncestorWidgetOfExactType<EditableText>() != null) {
      return true;
    }
    var found = false;
    void visit(Element element) {
      if (found) return;
      if (element.widget is EditableText) {
        found = true;
        return;
      }
      element.visitChildren(visit);
    }

    (focusContext as Element).visitChildren(visit);
    return found;
  }

  void _update() {
    if (!mounted) return;
    final next = _focusedRect();
    if (next != _rect) setState(() => _rect = next);
    // Tant qu'un focus clavier est affiché, on suit l'élément image après
    // image (défilement, animation) ; sinon on ne fait rien.
    if (next != null && !_tracking) {
      _tracking = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _tracking = false;
        _update();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final rect = _rect;
    return Stack(
      key: _stackKey,
      children: [
        widget.child,
        if (rect != null && !rect.isEmpty)
          Positioned.fromRect(
            rect: rect.inflate(2),
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: DecoratedBox(
                  key: const ValueKey('pf-focus-ring'),
                  decoration: BoxDecoration(
                    border: Border.all(color: PfFocusRing.color, width: 1.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Flèches gauche et droite : on reste sur la même ligne ou on va vers ce qui
/// est visible de ce côté, menu latéral compris. La règle par défaut de
/// Flutter choisissait aussi des fiches hors écran (la liste sautait) et ne
/// sortait jamais de la page vers le menu. Haut et bas gardent la règle par
/// défaut.
class _PfArrowAction extends DirectionalFocusAction {
  @override
  void invoke(DirectionalFocusIntent intent) {
    final left = intent.direction == TraversalDirection.left;
    final current = FocusManager.instance.primaryFocus;
    final context = current?.context;
    if ((!left && intent.direction != TraversalDirection.right) ||
        current == null ||
        current is FocusScopeNode ||
        context == null) {
      super.invoke(intent);
      return;
    }

    // Une fenêtre ouverte par-dessus la page (dialogue, menu) garde le focus.
    final Iterable<FocusNode> nodes = ModalRoute.of(context) is PopupRoute
        ? current.nearestScope!.traversalDescendants
        : FocusManager.instance.rootScope.descendants;

    final from = current.rect;
    FocusNode? best;
    var bestScore = double.infinity;
    for (final node in nodes) {
      if (node == current ||
          node is FocusScopeNode ||
          !node.canRequestFocus ||
          node.skipTraversal ||
          !_isVisible(node)) {
        continue;
      }
      final to = node.rect;
      final gap = left ? from.left - to.right : to.left - from.right;
      if (gap < -1) continue;
      final sameRow = to.top < from.bottom && to.bottom > from.top;
      // La même ligne passe toujours avant le reste.
      final score = sameRow
          ? gap
          : 100000 + gap + 2 * (to.center.dy - from.center.dy).abs();
      if (score < bestScore) {
        bestScore = score;
        best = node;
      }
    }
    best?.requestFocus();
  }

  /// Vrai si l'élément est réellement à l'écran et non recouvert.
  bool _isVisible(FocusNode node) {
    final context = node.context;
    if (context == null || !context.mounted) return false;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(
      result,
      node.rect.center,
      View.of(context).viewId,
    );
    return result.path.any((entry) {
      Object? target = entry.target;
      while (target is RenderObject) {
        if (identical(target, box)) return true;
        target = target.parent;
      }
      return false;
    });
  }
}

/// Ordre de lecture, sauf en entrant dans une zone qui défile : le clavier
/// arrive alors sur ce qui est à l'écran. Sans cela, Tab dans le Calendrier
/// partait au dernier match de la plus vieille saison, gardé en mémoire tout
/// en haut de la liste, et il fallait des centaines de Tab pour revenir.
class _PfScrollAreaTraversalPolicy extends ReadingOrderTraversalPolicy {
  @override
  Iterable<FocusNode> sortDescendants(
    Iterable<FocusNode> descendants,
    FocusNode currentNode,
  ) {
    final sorted = super.sortDescendants(descendants, currentNode);
    FocusNode? inside;
    for (final node in sorted) {
      if (node == currentNode || currentNode.ancestors.contains(node)) {
        inside = node;
      }
    }
    // Déjà dans la zone et encore placé : ordre de lecture complet.
    if (inside != null && inside.rect.isFinite) return sorted;

    final area =
        Scrollable.maybeOf(sorted.first.context!)?.context.findRenderObject();
    if (area is! RenderBox) return sorted;
    final screen = MatrixUtils.transformRect(
      area.getTransformTo(null),
      Offset.zero & area.size,
    );
    final onScreen = [
      for (final node in sorted)
        if (node != inside && node.rect.isFinite && node.rect.overlaps(screen))
          node,
    ];
    if (onScreen.isEmpty) return sorted;
    return [if (inside != null) inside, ...onScreen];
  }
}

class _PfScrollBehavior extends MaterialScrollBehavior {
  const _PfScrollBehavior();

  /// Chaque zone qui défile forme un groupe pour la touche Tab : le parcours
  /// « dans l'ordre de lecture » trie sinon les éléments par position à
  /// l'écran, et les cartes déjà construites au-dessus de la vue (historique
  /// de 2015 sur le Calendrier) passaient avant le bandeau, la cloche et
  /// « Nouvel événement ». En groupe, la liste prend la place de sa fenêtre
  /// visible dans l'ordre de la page.
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return FocusTraversalGroup(
      policy: _PfScrollAreaTraversalPolicy(),
      child: super.buildOverscrollIndicator(context, child, details),
    );
  }

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
