import 'package:flutter/widgets.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/stade_nuit_etat.dart';

export 'stade_nuit_etat.dart';

/// Hors navigateur : pas de grand stade.
class StadeNuit {
  static Future<bool> charge() async => false;

  static StadeNuit? cree(StadeReglages _) => null;

  bool get vivant => false;
  Widget get vue => const SizedBox.shrink();
  void dessine(StadeCamera camera, StadeEtat etat) {}
  void allege() {}
  void fin() {}
}
