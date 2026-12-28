import 'package:flutter/foundation.dart';

/// Ce que dit un rendez-vous du calendrier : quand, qui, où, et ce qu'ouvre un
/// appui.
class CalendarLigne {
  const CalendarLigne({
    required this.when,
    required this.title,
    this.showTime = true,
    this.homeName,
    this.awayName,
    this.address,
    this.onAddressTap,
    this.onTap,
    this.strikeTitle = false,
  });

  final DateTime when;

  /// Faux pour une archive sans heure connue : pas d'heure affichée.
  final bool showTime;
  final String title;

  /// Rencontre « Club — Adversaire » dans l'ordre du match (domicile à
  /// gauche). Quand les deux noms sont donnés, ils remplacent [title].
  final String? homeName;
  final String? awayName;
  final String? address;
  final VoidCallback? onAddressTap;
  final VoidCallback? onTap;

  /// Match annulé.
  final bool strikeTitle;
}
