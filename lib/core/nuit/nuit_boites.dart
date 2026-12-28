import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit_boutons.dart';
import 'package:petit_filet/core/nuit/nuit_icones.dart';
import 'package:petit_filet/core/nuit/nuit_messages.dart';
import 'package:petit_filet/core/nuit/nuit_place.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';

/// Une question au milieu. Le bouton rouge dit ce qui va se passer
/// (« Supprimer la période »), jamais « OK » ni « Oui ».
Future<bool> nuitQuestion(
  BuildContext context, {
  required String titre,
  required String oui,
  String? texte,
  String non = 'Annuler',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => NuitBoite(
        titre: titre,
        texte: texte,
        bas: NuitDuo(
          NuitBouton.noir(non, onTap: () => Navigator.pop(context, false)),
          NuitBouton.rouge(oui, onTap: () => Navigator.pop(context, true)),
        ),
      ),
    ) ??
    false;

class NuitBoite extends StatelessWidget {
  const NuitBoite({
    required this.titre,
    this.texte,
    this.contenu,
    this.bas,
    this.ecart = 14,
    super.key,
  });

  final String titre;
  final String? texte;
  final Widget? contenu;
  final Widget? bas;

  /// Entre le titre et le contenu.
  final double ecart;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
        tween: Tween(begin: .92, end: 1.0),
        duration: NuitMouvement.dureeDe(context),
        curve: NuitMouvement.doux,
        builder: (context, taille, child) =>
            Transform.scale(scale: taille, child: child),
        child: Dialog(
          clipBehavior: Clip.antiAlias,
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: NuitCorps(
              titre: titre,
              texte: texte,
              contenu: contenu,
              bas: bas,
              ecart: ecart,
              auMilieu: true,
            ),
          ),
        ),
      );
}

/// Le titre, sa phrase, le contenu et les boutons du bas.
class NuitCorps extends StatelessWidget {
  const NuitCorps({
    required this.titre,
    this.texte,
    this.contenu,
    this.bas,
    this.ecart = 14,
    this.auMilieu = false,
    super.key,
  });

  final String titre;
  final String? texte;
  final Widget? contenu;
  final Widget? bas;
  final double ecart;

  /// Une question, et pas une feuille.
  final bool auMilieu;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            namesRoute: true,
            child: Text(titre, style: NuitTexte.grand),
          ),
          if (texte != null) ...[
            const SizedBox(height: 8),
            Text(texte!, style: NuitTexte.texte.enGris),
          ],
          if (contenu != null) ...[SizedBox(height: ecart), contenu!],
          if (bas != null) ...[
            const SizedBox(height: 20),
            SousLeMot(ecart: 10, aCote: auMilieu ? 20 : null, child: bas!),
          ],
        ],
      );
}

/// Une feuille qui monte du bas.
Future<T?> nuitFeuille<T>(
  BuildContext context, {
  required String titre,
  required WidgetBuilder contenu,
  String? texte,
  WidgetBuilder? bas,
}) =>
    nuitFeuilleLibre<T>(
      context,
      contenu: (context) => NuitCorps(
        titre: titre,
        texte: texte,
        contenu: Builder(builder: contenu),
        bas: bas == null ? null : Builder(builder: bas),
      ),
    );

/// La même feuille, dont on écrit tout le contenu. [glisse] : la tirer vers le
/// bas la ferme.
Future<T?> nuitFeuilleLibre<T>(
  BuildContext context, {
  required WidgetBuilder contenu,
  bool glisse = true,
}) =>
    _monte<T>(
      context,
      (_) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
        child: Builder(builder: contenu),
      ),
      glisse: glisse,
    );

/// La même fenêtre dans les deux designs : une feuille dans le nouveau.
Future<T?> nuitFenetre<T>(BuildContext context, WidgetBuilder contenu) =>
    NouveauDesign.actif
        ? nuitFeuilleLibre<T>(context, contenu: contenu)
        : showDialog<T>(context: context, builder: contenu);

/// Une feuille du match, souvent longue : le titre et sa croix restent en haut,
/// le reste défile dessous. [annule] : un mot à la place de la croix. [bords] :
/// le contenu va d'un bord à l'autre.
Future<T?> nuitFeuilleLongue<T>(
  BuildContext context, {
  required String titre,
  required WidgetBuilder contenu,
  String? texte,
  String? annule,
  bool bords = false,
}) =>
    _monte<T>(
      context,
      (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height -
              MediaQuery.viewInsetsOf(context).bottom -
              44,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
                    child: Semantics(
                      header: true,
                      namesRoute: true,
                      child: Text(titre, style: NuitTexte.grand),
                    ),
                  ),
                ),
                if (annule == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12, right: 12),
                    child: NuitIcone(
                      NuitIcones.close,
                      nom: 'Fermer',
                      taille: 24,
                      cote: 44,
                      onTap: () => Navigator.pop(context),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 12, right: 12),
                    child: Semantics(
                      container: true,
                      button: true,
                      child: NuitAppui(
                        onTap: () => Navigator.pop(context),
                        rayon: 22,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          child: Text(annule, style: NuitTexte.texte),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Flexible(
              child: SingleChildScrollView(
                padding:
                    EdgeInsets.fromLTRB(bords ? 0 : 20, 2, bords ? 0 : 20, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (texte != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(texte, style: NuitTexte.texte.enGris),
                      ),
                    Builder(builder: contenu),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

/// Elle monte du bas sur un téléphone ; avec de la place, elle s'ouvre au
/// milieu, comme une question.
Future<T?> _monte<T>(
  BuildContext context,
  WidgetBuilder feuille, {
  bool glisse = true,
}) {
  if (NuitPlace.grandeFenetre(context)) {
    return showDialog<T>(
      context: context,
      builder: (context) => TweenAnimationBuilder(
        tween: Tween(begin: .92, end: 1.0),
        duration: NuitMouvement.dureeDe(context),
        curve: NuitMouvement.doux,
        builder: (context, taille, child) =>
            Transform.scale(scale: taille, child: child),
        child: Dialog(
          clipBehavior: Clip.antiAlias,
          constraints: const BoxConstraints(minWidth: 280, maxWidth: 560),
          child: SizedBox(width: 560, child: Builder(builder: feuille)),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    enableDrag: glisse,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    clipBehavior: Clip.antiAlias,
    sheetAnimationStyle: AnimationStyle(
      duration: NuitMouvement.duree,
      curve: NuitMouvement.doux,
      reverseDuration: const Duration(milliseconds: 170),
      reverseCurve: Curves.easeIn.flipped,
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(top: false, child: Builder(builder: feuille)),
    ),
  );
}

/// Un mot en bas de l'écran, quelques secondes, avec parfois un bouton.
void nuitMot(
  BuildContext context,
  String texte, {
  String? bouton,
  VoidCallback? surBouton,
  Duration? duree,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        persist: false,
        duration: duree ??
            (bouton != null
                ? const Duration(seconds: 6)
                : NuitMouvement.lecture(texte)),
        content: Text(texte),
        action: bouton == null
            ? null
            : SnackBarAction(label: bouton, onPressed: surBouton ?? () {}),
      ),
    );
}

/// Grandit ou rétrécit avec ce qu'il contient, sans que la page saute.
class NuitHauteur extends StatelessWidget {
  const NuitHauteur({required this.child, super.key});

  final Widget child;

  // Un AnimatedSize sans durée se relancerait pendant qu'il se mesure.
  @override
  Widget build(BuildContext context) => NuitMouvement.calme(context)
      ? child
      : AnimatedSize(
          duration: NuitMouvement.duree,
          curve: NuitMouvement.doux,
          alignment: Alignment.topCenter,
          child: child,
        );
}
