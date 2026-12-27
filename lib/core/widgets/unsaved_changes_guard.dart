import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/widgets/close_window.dart';

/// Demande « Quitter sans enregistrer ? ». Vrai si la personne veut quitter.
Future<bool> confirmDiscardChanges(
  BuildContext context, {
  String title = 'Quitter sans enregistrer\u00A0?',
  String message = 'Ce que tu as saisi sera perdu.',
  String reste = 'Continuer la saisie',
}) async {
  final leave = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => PfDialogue(
      scrollable: true,
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => closeWindow(dialogContext, false),
          child: Text(reste),
        ),
        FilledButton(
          onPressed: () => closeWindow(dialogContext, true),
          child: const Text('Quitter'),
        ),
      ],
    ),
  );
  return leave ?? false;
}

/// La même, quand on modifie ce qui existe déjà : le nouveau design parle alors
/// de changements.
Future<bool> confirmDiscardEdits(BuildContext context) => NouveauDesign.actif
    ? confirmDiscardChanges(
        context,
        message: 'Tes changements seront perdus.',
        reste: 'Rester',
      )
    : confirmDiscardChanges(context);

final _guards = <_UnsavedChangesGuardState>{};

/// Les saisies en cours dans les pages de [navigator]. [onTop] : seulement
/// dans la page affichée, pas dans celles d'en dessous.
Iterable<_UnsavedChangesGuardState> _unsaved(
  NavigatorState? navigator, {
  bool onTop = false,
}) =>
    _guards.where(
      (guard) =>
          guard._hasChanges &&
          Navigator.maybeOf(guard.context) == navigator &&
          (!onTop || (ModalRoute.of(guard.context)?.isCurrent ?? false)),
    );

/// Une saisie est-elle en cours dans la page affichée par [navigator] ?
bool hasUnsavedChanges(NavigatorState? navigator) =>
    _unsaved(navigator, onTop: true).isNotEmpty;

/// Une saisie est-elle en cours, ou en train de s'enregistrer, quelque part ?
/// Recharger l'application la ferait perdre.
bool anyUnsavedChanges() =>
    _guards.any((guard) => guard.widget.saving || guard._hasChanges);

/// Un formulaire ouvert au-dessus de la première page de [navigator] est-il en
/// train de s'enregistrer ?
///
/// Le fermer avant la réponse du serveur perdrait la suite et le message : un
/// match créé sans la journée choisie, et absent du calendrier.
bool isSavingAbove(NavigatorState? navigator) => _guards.any(
      (guard) =>
          guard.widget.saving &&
          Navigator.maybeOf(guard.context) == navigator &&
          ModalRoute.of(guard.context)?.isFirst == false,
    );

/// Avant d'ouvrir une autre adresse à la place de toutes les pages ouvertes :
/// vrai s'il n'y a rien à perdre, ou si la personne accepte de le perdre.
/// Attend d'abord la fin d'un enregistrement en cours.
Future<bool> confirmLeavingEverything() async {
  while (_guards.any((guard) => guard.widget.saving)) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  final unsaved = _guards.where((guard) => guard._hasChanges).firstOrNull;
  if (unsaved == null || !unsaved.mounted) return true;
  return unsaved.widget.confirm(unsaved.context);
}

/// Avant de changer d'onglet : vrai s'il n'y a rien à perdre dans les pages de
/// [navigator], ou si la personne accepte de le perdre.
///
/// Les onglets changent de page sans passer par le retour de l'application :
/// ils posent la question eux-mêmes.
Future<bool> confirmLeaving(
  BuildContext context,
  NavigatorState? navigator,
) async {
  final unsaved = _unsaved(navigator);
  return unsaved.isEmpty || await unsaved.first.widget.confirm(context);
}

/// Entoure un formulaire : le retour (bouton, geste, touche) demande une
/// confirmation tant que [hasChanges] renvoie vrai. Pendant un enregistrement,
/// il attend la réponse du serveur.
class UnsavedChangesGuard extends StatefulWidget {
  const UnsavedChangesGuard({
    super.key,
    required this.hasChanges,
    required this.child,
    this.saving = false,
    this.confirm = confirmDiscardChanges,
  });

  final bool Function() hasChanges;
  final bool saving;
  final Future<bool> Function(BuildContext context) confirm;
  final Widget child;

  @override
  State<UnsavedChangesGuard> createState() => _UnsavedChangesGuardState();
}

class _UnsavedChangesGuardState extends State<UnsavedChangesGuard> {
  bool get _hasChanges => !widget.saving && widget.hasChanges();

  @override
  void initState() {
    super.initState();
    _guards.add(this);
  }

  @override
  void dispose() {
    _guards.remove(this);
    super.dispose();
  }

  /// Une page peut contenir plusieurs saisies (la composition et le compte
  /// rendu du même match) : une seule répond, celle qui a des changements.
  bool get _answers {
    final route = ModalRoute.of(context);
    final here = _guards.where((it) => ModalRoute.of(it.context) == route);
    final changed = here.where((guard) => guard._hasChanges);
    return this == (changed.isEmpty ? here : changed).first;
  }

  Future<void> _onPop(bool didPop, Object? result) async {
    if (didPop || widget.saving || !_answers) return;
    if (_hasChanges && !await widget.confirm(context)) return;
    // Déjà en train de se fermer : ne pas fermer aussi la page du dessous.
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      // Ouverte par un lien ou une notification : rien derrière.
      context.go('/matches');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _onPop,
      child: widget.child,
    );
  }
}
