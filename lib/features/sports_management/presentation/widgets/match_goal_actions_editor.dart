import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/match_contribution_icons.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_nuit.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_scorer_picker_dialog.dart';
import 'package:petit_filet/features/players/presentation/dessins_nuit.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

part 'match_goal_actions_nuit.dart';

/// Onglet « Faits du match » : la chronologie des buts des deux camps.
///
/// On y corrige la minute, le buteur, le passeur et les contre-son-camp. Les
/// remplacements n'y figurent pas : ils appartiennent au suivi en direct, pas
/// au compte rendu sportif.
class MatchGoalActionsEditor extends StatelessWidget {
  const MatchGoalActionsEditor({
    super.key,
    required this.goalActions,
    required this.squad,
    required this.opponentName,
    required this.editable,
    required this.onChanged,
    required this.onReorder,
    this.incompleteKey,
  });

  /// Posée sur le premier but sans buteur, pour y aller.
  final Key? incompleteKey;

  final List<MatchGoalAction> goalActions;

  /// Joueurs de l'effectif du compte rendu : les seuls qu'on peut désigner.
  final List<MatchCompositionEntry> squad;
  final String opponentName;
  final bool editable;
  final void Function(MatchGoalAction updated) onChanged;
  final void Function(int oldIndex, int newIndex) onReorder;

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

/// Ce qu'on choisit sur un but : son buteur, son passeur, son origine.
mixin _GoalPickers {
  MatchGoalAction get goal;
  List<MatchCompositionEntry> get squad;
  String get opponentName;
  void Function(MatchGoalAction updated) get onChanged;

  String get _scorerLabel =>
      goal.isOwnGoal ? 'CSC adverse' : (goal.scorerName ?? 'Non attribué');

  String get _assistLabel => switch (goal.assistKind) {
        MatchGoalAssistKind.player => goal.assistName ?? 'Non attribué',
        MatchGoalAssistKind.none => 'Aucune passe décisive',
        MatchGoalAssistKind.unknown => 'Non attribuée',
      };

  String get _originLabel =>
      goal.isOwnGoal ? 'CSC ${ClubIdentity.name}' : 'But de $opponentName';

  Future<void> _pickScorer(BuildContext context) async {
    final choice = await pickMatchLiveScorer(
      context,
      candidates: squad,
      title: 'Qui a marqué\u00A0?',
      extraChoiceLabel: 'CSC adverse',
      extraChoiceDetail: 'Un adversaire a marqué contre son camp.',
      selected: goal.isOwnGoal
          ? kMatchLiveExtraChoiceId
          : goal.scorerParticipantId ?? kMatchLiveClearChoiceId,
      extraChoiceIcon: Icons.shield_moon_outlined,
      clearChoiceLabel: 'Buteur inconnu',
      clearChoiceIcon: Icons.help_outlined,
    );
    if (choice == null) return;
    if (choice == kMatchLiveExtraChoiceId) {
      onChanged(goal.withOwnGoal());
      return;
    }
    if (choice == kMatchLiveClearChoiceId) {
      onChanged(goal.withUnknownScorer());
      return;
    }
    final entry = squad
        .where((candidate) => candidate.participantId == choice)
        .firstOrNull;
    if (entry != null) onChanged(goal.withScorer(choice, entry.displayName));
  }

  Future<void> _pickAssist(BuildContext context) async {
    // Personne ne se fait de passe à soi-même : le buteur sort de la liste.
    final candidates = squad
        .where((entry) => entry.participantId != goal.scorerParticipantId)
        .toList();
    final choice = await pickMatchLiveScorer(
      context,
      candidates: candidates,
      title: 'Qui a fait la passe\u00A0?',
      playerLeading: const AssistBootIcon(size: 22),
      extraChoiceLabel: 'Aucune passe décisive',
      selected: switch (goal.assistKind) {
        MatchGoalAssistKind.player => goal.assistParticipantId,
        MatchGoalAssistKind.none => kMatchLiveExtraChoiceId,
        MatchGoalAssistKind.unknown => kMatchLiveClearChoiceId,
      },
      extraChoiceIcon: Icons.block_outlined,
      clearChoiceLabel: 'Passeur inconnu',
      clearChoiceIcon: Icons.help_outlined,
    );
    if (choice == null) return;
    if (choice == kMatchLiveExtraChoiceId) {
      onChanged(goal.withNoAssist());
      return;
    }
    if (choice == kMatchLiveClearChoiceId) {
      onChanged(goal.withUnknownAssist());
      return;
    }
    final entry = candidates
        .where((candidate) => candidate.participantId == choice)
        .firstOrNull;
    if (entry != null) onChanged(goal.withAssist(choice, entry.displayName));
  }

  Future<void> _pickOpponentOrigin(BuildContext context) async {
    final ownGoal = await _choisitOrigine(context, goal, opponentName);
    if (ownGoal == null) return;
    onChanged(ownGoal ? goal.withOwnGoal() : goal.withoutOwnGoal());
  }
}

class _MinuteField extends StatefulWidget {
  const _MinuteField({
    required this.minute,
    required this.editable,
    required this.onChanged,
  });

  final int? minute;
  final bool editable;
  final ValueChanged<int?> onChanged;

  @override
  State<_MinuteField> createState() => _MinuteFieldState();
}

class _MinuteFieldState extends State<_MinuteField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.minute?.toString() ?? '',
  );

  @override
  void didUpdateWidget(covariant _MinuteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final expected = widget.minute?.toString() ?? '';
    if (_controller.text != expected && !_hasFocus) {
      _controller.text = expected;
    }
  }

  static final _formatters = [
    FilteringTextInputFormatter.digitsOnly,
    // Limité à deux chiffres, un but de la 105e minute (prolongation)
    // était noté à la 10e. Un chiffre de trop est refusé à la frappe :
    // la minute affichée reste celle qui sera enregistrée.
    TextInputFormatter.withFunction((before, after) {
      final minute = int.tryParse(after.text) ?? 0;
      return minute > kMatchGoalMaxMinute ? before : after;
    }),
  ];

  /// Champ vide : minute inconnue.
  void _typed(String value) => widget.onChanged(int.tryParse(value));

  bool _hasFocus = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (value) => _hasFocus = value,
      child: CaseNuit(
        nom: 'Min',
        milieu: true,
        child: TextField(
          controller: _controller,
          enabled: widget.editable,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: NuitTexte.texte.enDemi,
          inputFormatters: _formatters,
          onChanged: _typed,
          decoration: champNuNuit.copyWith(
            hintText: '–',
            hintStyle: NuitTexte.texte.enGris,
          ),
        ),
      ),
    );
  }
}
