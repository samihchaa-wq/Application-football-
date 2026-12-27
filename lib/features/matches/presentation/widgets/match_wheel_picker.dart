import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/widgets/dispose_with.dart';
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
    if (NouveauDesign.actif) {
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
    final scheme = Theme.of(context).colorScheme;

    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minimum,
      lastDate: maximum,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: title,
      cancelText: 'Annuler',
      confirmText: 'Valider',
      builder: (pickerContext, child) {
        final theme = Theme.of(pickerContext);
        return Theme(
          data: theme.copyWith(
            datePickerTheme: theme.datePickerTheme.copyWith(
              backgroundColor: scheme.surface,
              surfaceTintColor: Colors.transparent,
              headerBackgroundColor: scheme.surface,
              headerForegroundColor: scheme.onSurface,
              dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return scheme.secondary;
                }
                return null;
              }),
              dayForegroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return scheme.onSecondary;
                }
                if (states.contains(WidgetState.disabled)) {
                  return scheme.onSurface.withValues(alpha: .38);
                }
                return scheme.onSurface;
              }),
              todayForegroundColor: WidgetStateProperty.all(scheme.secondary),
              todayBorder: BorderSide(color: scheme.secondary, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }

  static Future<DateTime?> pickTime({
    required BuildContext context,
    required DateTime initialDateTime,
    String title = 'Heure',
  }) async {
    if (NouveauDesign.actif) {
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
    final picked = await _showDateTimeSheet(
      context: context,
      title: title,
      initialDateTime: _wall(initialDateTime),
      mode: CupertinoDatePickerMode.time,
    );
    return picked == null ? null : ClubTime.fromWallClock(picked);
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
    if (NouveauDesign.actif) {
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
    final picked = await _showDateTimeSheet(
      context: context,
      title: title,
      initialDateTime: initial,
      mode: CupertinoDatePickerMode.dateAndTime,
      minimumDate: minimum,
      maximumDate: maximum,
    );
    return picked == null ? null : ClubTime.fromWallClock(picked);
  }

  /// Les champs du club (jour, heure, minute) dans une date simple, que les
  /// roues affichent telles quelles. Une date UTC est d'abord passée à
  /// l'heure du club ; les autres sont déjà « au mur ».
  static DateTime _wall(DateTime value) {
    final club = value.isUtc ? ClubTime.of(value) : value;
    return DateTime(club.year, club.month, club.day, club.hour, club.minute);
  }

  static Future<int?> pickInt({
    required BuildContext context,
    required int initialValue,
    required int minValue,
    required int maxValue,
    required String title,
    String Function(int value)? labelBuilder,
  }) async {
    assert(minValue <= maxValue);
    final initial = initialValue < minValue
        ? minValue
        : initialValue > maxValue
            ? maxValue
            : initialValue;
    var selected = initial;
    final controller = FixedExtentScrollController(
      initialItem: initial - minValue,
    );

    return showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => DisposeWith(
        onDispose: controller.dispose,
        child: SafeArea(
          child: SizedBox(
            height: 330,
            child: Column(
              children: [
                _SheetHeader(
                  title: title,
                  onCancel: () => Navigator.pop(sheetContext),
                  onDone: () => Navigator.pop(sheetContext, selected),
                ),
                const Divider(height: 1),
                Expanded(
                  child: CupertinoPicker(
                    scrollController: controller,
                    itemExtent: 46,
                    useMagnifier: true,
                    magnification: 1.08,
                    onSelectedItemChanged: (index) {
                      selected = minValue + index;
                    },
                    children: [
                      for (var value = minValue; value <= maxValue; value++)
                        Center(
                          child: Text(
                            labelBuilder?.call(value) ?? value.toString(),
                            style: Theme.of(sheetContext).textTheme.titleMedium,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<DateTime?> _showDateTimeSheet({
    required BuildContext context,
    required String title,
    required DateTime initialDateTime,
    required CupertinoDatePickerMode mode,
    DateTime? minimumDate,
    DateTime? maximumDate,
  }) async {
    var selected = initialDateTime;
    return showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: 370,
          child: Column(
            children: [
              _SheetHeader(
                title: title,
                onCancel: () => Navigator.pop(sheetContext),
                onDone: () => Navigator.pop(sheetContext, selected),
              ),
              const Divider(height: 1),
              Expanded(
                child: CupertinoDatePicker(
                  mode: mode,
                  initialDateTime: initialDateTime,
                  minimumDate: minimumDate,
                  maximumDate: maximumDate,
                  use24hFormat: true,
                  minuteInterval: 1,
                  onDateTimeChanged: (value) => selected = value,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({
    required this.title,
    required this.onCancel,
    required this.onDone,
  });

  final String title;
  final VoidCallback onCancel;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Row(
        children: [
          TextButton(onPressed: onCancel, child: const Text('Annuler')),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w400),
            ),
          ),
          FilledButton(onPressed: onDone, child: const Text('Valider')),
        ],
      ),
    );
  }
}
