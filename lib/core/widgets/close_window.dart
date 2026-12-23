import 'package:flutter/widgets.dart';

/// Après un enregistrement : ferme la fenêtre qui affiche [context], et elle
/// seule.
///
/// La personne a pu la fermer à la main en attendant le serveur, en touchant à
/// côté ou en la tirant vers le bas. Tant que sa sortie est animée, elle est
/// encore « mounted » : un `pop` de plus fermait la page du dessous.
void closeWindow<T>(BuildContext context, [T? result]) {
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
  Navigator.of(context).pop(result);
}
