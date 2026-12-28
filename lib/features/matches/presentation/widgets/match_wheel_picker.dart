import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';

/// Compact pickers used by the match/event forms.
///
/// Dates use a month calendar so the user can see the surrounding days at a
/// glance. Time and numeric values keep the Cupertino wheels so their gesture
/// remains identical in the PWA and on iPhone.
///
/// Les roues montrent l'heure du club : les valeurs reçues sont lues « au mur »
/// (jour, heure, minute) et la valeur choisie revient à l'heure du club, quel
/// que soit le fuseau du téléphone.
class MatchWheelPicker {
  const MatchWheelPicker._();

  static Future<DateTime?> pickDate({
    required BuildContext context,
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
    String title = 'Date',
    bool choisi = true,
  }) {
    final initial = DateUtils.dateOnly(
      _clampDate(initialDate, firstDate, lastDate),
    );
    final minimum = DateUtils.dateOnly(firstDate);
    final maximum = DateUtils.dateOnly(lastDate);
    return nuitJour(
      context,
      titre: switch (title) {
        'Date' => 'Quel jour\u00A0?',
        'Date du match' => 'Quand s’est joué ce match\u00A0?',
        _ => title,
      },
      valeur: choisi ? initial : null,
      premier: minimum,
      dernier: maximum,
    );
  }

  static Future<DateTime?> pickTime({
    required BuildContext context,
    required DateTime initialDateTime,
    String title = 'Heure',
  }) async {
    final jour = _wall(initialDateTime);
    final heure = await nuitRoue(
      context,
      titre: title == 'Heure' ? 'À quelle heure\u00A0?' : title,
      valeur: jour,
    );
    if (heure == null) return null;
    return ClubTime.fromWallClock(
      DateTime(jour.year, jour.month, jour.day, heure.$1, heure.$2),
    );
  }

  static Future<DateTime?> pickDateTime({
    required BuildContext context,
    required DateTime initialDateTime,
    required DateTime minimumDate,
    required DateTime maximumDate,
    String title = 'Date et heure',
  }) async {
    final minimum = _wall(minimumDate);
    final maximum = _wall(maximumDate);
    final initial = _clampDateTime(_wall(initialDateTime), minimum, maximum);
    // Le jour, puis l'heure. Le formulaire vérifie ensuite les bornes : il
    // dit ce qui ne va pas au lieu de corriger en silence.
    final jour = await nuitJour(
      context,
      titre: title,
      valeur: initial,
      premier: minimum,
      dernier: maximum,
    );
    if (jour == null || !context.mounted) return null;
    final heure = await nuitRoue(
      context,
      titre: 'À quelle heure\u00A0?',
      valeur: initial,
    );
    if (heure == null) return null;
    return ClubTime.fromWallClock(
      DateTime(jour.year, jour.month, jour.day, heure.$1, heure.$2),
    );
  }

  /// Les champs du club (jour, heure, minute) dans une date simple, que les
  /// roues affichent telles quelles. Une date UTC est d'abord passée à
  /// l'heure du club ; les autres sont déjà « au mur ».
  static DateTime _wall(DateTime value) {
    final club = value.isUtc ? ClubTime.of(value) : value;
    return DateTime(club.year, club.month, club.day, club.hour, club.minute);
  }

  static DateTime _clampDate(
    DateTime value,
    DateTime minimum,
    DateTime maximum,
  ) {
    final date = DateUtils.dateOnly(value);
    final min = DateUtils.dateOnly(minimum);
    final max = DateUtils.dateOnly(maximum);
    if (date.isBefore(min)) return min;
    if (date.isAfter(max)) return max;
    return date;
  }

  static DateTime _clampDateTime(
    DateTime value,
    DateTime minimum,
    DateTime maximum,
  ) {
    if (value.isBefore(minimum)) return minimum;
    if (value.isAfter(maximum)) return maximum;
    return value;
  }
}
