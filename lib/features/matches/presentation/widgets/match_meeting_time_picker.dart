import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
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
    if (NouveauDesign.actif) return _nuit(context, effective);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Heure de rendez-vous',
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w400),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _ChoiceButton(
                label: '30 min avant',
                selected: customMeetingAt == null,
                enabled: enabled,
                onPressed: () => onChanged(null),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ChoiceButton(
                label: 'Choisir',
                semanticLabel: 'Choisir l’heure de rendez-vous',
                selected: customMeetingAt != null,
                enabled: enabled,
                onPressed: () => _pickCustom(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          customMeetingAt == null
              ? 'Rendez-vous à ${_formatTime(effective)}'
              : _formatDateTime(effective),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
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

  Future<void> _pickCustom(BuildContext context) async {
    final latest = kickoffAt.subtract(const Duration(minutes: 1));
    final earliest = ClubTime.wallClock(
      kickoffAt.year - 1,
      kickoffAt.month,
      kickoffAt.day,
      kickoffAt.hour,
      kickoffAt.minute,
    );
    final initial =
        customMeetingAt ?? kickoffAt.subtract(const Duration(minutes: 30));

    final candidate = await MatchWheelPicker.pickDateTime(
      context: context,
      title: 'Heure de rendez-vous',
      initialDateTime: initial,
      minimumDate: earliest,
      maximumDate: latest,
    );
    if (candidate == null || !context.mounted) return;

    final error = validateCustomMeetingAt(
      kickoffAt: kickoffAt,
      customMeetingAt: candidate,
    );
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    onChanged(candidate);
  }

  String _formatDate(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';

  String _formatTime(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  String _formatDateTime(DateTime value) =>
      '${_formatDate(value)} · ${_formatTime(value)}';
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onPressed,
    this.semanticLabel,
  });

  final String? semanticLabel;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: _button(context),
      ),
    );
  }

  Widget _button(BuildContext context) {
    if (selected) {
      // Texte blanc par défaut : l'orange sur fond rouge était illisible.
      return FilledButton(
        onPressed: enabled ? onPressed : null,
        child: Text(label, semanticsLabel: semanticLabel),
      );
    }
    return OutlinedButton(
      onPressed: enabled ? onPressed : null,
      child: Text(label, semanticsLabel: semanticLabel),
    );
  }
}
