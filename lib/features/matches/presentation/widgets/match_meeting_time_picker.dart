import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_bulles.dart';
import 'package:petit_filet/features/matches/domain/match_meeting.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_wheel_picker.dart';
import 'package:flutter/material.dart';

class MatchMeetingTimePicker extends StatelessWidget {
  const MatchMeetingTimePicker({
    super.key,
    required this.kickoffAt,
    required this.customMeetingAt,
    required this.enabled,
    required this.onChanged,
  });

  final DateTime kickoffAt;
  final DateTime? customMeetingAt;
  final bool enabled;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    final effective = resolvedMatchMeetingAt(
      kickoffAt: kickoffAt,
      customMeetingAt: customMeetingAt,
    );
    return _nuit(context, effective);
  }

  Widget _nuit(BuildContext context, DateTime effective) {
    final memeJour = effective.year == kickoffAt.year &&
        effective.month == kickoffAt.month &&
        effective.day == kickoffAt.day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NuitSousTitre('Heure de rendez-vous'),
        NuitTuiles<bool>(
          choix: const [(false, '30 min avant'), (true, 'Choisir')],
          valeur: customMeetingAt != null,
          onChange: enabled
              ? (choisir) =>
                  choisir ? _nuitChoisit(context, effective) : onChanged(null)
              : null,
        ),
        NuitPrecision(
          'Rendez-vous '
          '${memeJour || customMeetingAt == null ? '' : '${nuitJourSemaine(effective)} '}'
          'à ${nuitHeure(effective)}.',
        ),
      ],
    );
  }

  /// L'heure seulement : le jour déjà choisi est gardé (la veille, parfois).
  Future<void> _nuitChoisit(BuildContext context, DateTime effective) async {
    final choix = await MatchWheelPicker.pickTime(
      context: context,
      title: 'Heure de rendez-vous',
      initialDateTime: effective,
    );
    if (choix == null || !context.mounted) return;
    if (!choix.isBefore(kickoffAt)) {
      nuitMot(context, 'Le rendez-vous doit être avant le match.');
      return;
    }
    onChanged(choix);
  }
}
