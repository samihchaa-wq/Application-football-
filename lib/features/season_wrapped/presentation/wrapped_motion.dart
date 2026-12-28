import 'package:flutter/material.dart';

/// `true` quand le téléphone demande de réduire les animations.
///
/// Ce réglage existe pour les personnes sujettes au mal des transports : une
/// animation ignorée n'est pas un détail de confort, elle rend l'écran
/// pénible voire inutilisable. Toutes les animations du bilan passent par ce
/// drapeau.
bool wrappedReducedMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;
