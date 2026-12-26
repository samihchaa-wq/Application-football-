import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';

/// La pelouse se replie sur le bandeau du même match. Pendant le trajet,
/// seule l'affiche voyage. Le canevas web garde sa place dans l'accueil.
class PassageMatchNuit extends StatelessWidget {
  const PassageMatchNuit({
    required this.matchId,
    required this.child,
    this.equipes,
    super.key,
  });

  final String matchId;
  final Widget child;
  final Widget? equipes;

  @override
  Widget build(BuildContext context) {
    if (NuitMouvement.calme(context)) return child;
    final noms = equipes;
    return Hero(
      tag: ('pelouse', matchId),
      placeholderBuilder: (_, taille, enfant) => Visibility.maintain(
        visible: false,
        child: enfant,
      ),
      flightShuttleBuilder: noms == null
          ? null
          : (_, animation, sens, depart, arrivee) => AnimatedBuilder(
                animation: animation,
                builder: (context, enfant) {
                  final t = animation.value.clamp(0.0, 1.0).toDouble();
                  return Material(
                    clipBehavior: Clip.antiAlias,
                    borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
                    color: Color.lerp(
                      const Color(0xFF277539),
                      NuitTeinte.marine.fond,
                      t,
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Opacity(opacity: 1 - t, child: enfant),
                      ),
                    ),
                  );
                },
                child: noms,
              ),
      child: child,
    );
  }
}
