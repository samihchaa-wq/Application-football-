import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit_boutons.dart';
import 'package:petit_filet/core/nuit/nuit_messages.dart';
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
    super.key,
  });

  final String titre;
  final String? texte;
  final Widget? contenu;
  final Widget? bas;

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
            child: _Corps(
              titre: titre,
              texte: texte,
              contenu: contenu,
              bas: bas,
              auMilieu: true,
            ),
          ),
        ),
      );
}

class _Corps extends StatelessWidget {
  const _Corps({
    required this.titre,
    this.texte,
    this.contenu,
    this.bas,
    this.auMilieu = false,
  });

  final String titre;
  final String? texte;
  final Widget? contenu;
  final Widget? bas;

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
          if (contenu != null) ...[const SizedBox(height: 14), contenu!],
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
      contenu: (context) => _Corps(
        titre: titre,
        texte: texte,
        contenu: Builder(builder: contenu),
        bas: bas == null ? null : Builder(builder: bas),
      ),
    );

/// La même feuille, dont on écrit tout le contenu.
Future<T?> nuitFeuilleLibre<T>(
  BuildContext context, {
  required WidgetBuilder contenu,
}) =>
    showModalBottomSheet<T>(
      context: context,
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
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
            child: Builder(builder: contenu),
          ),
        ),
      ),
    );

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
