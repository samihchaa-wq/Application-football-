import 'package:flutter/widgets.dart';

/// Libère une ressource seulement quand la fenêtre a fini de disparaître :
/// fermer le champ dès le retour de `showDialog` le coupe pendant l'animation
/// de fermeture (erreur « contrôleur utilisé après fermeture »).
class DisposeWith extends StatefulWidget {
  const DisposeWith({super.key, required this.onDispose, required this.child});

  final VoidCallback onDispose;
  final Widget child;

  @override
  State<DisposeWith> createState() => DisposeWithState();
}

class DisposeWithState extends State<DisposeWith> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
