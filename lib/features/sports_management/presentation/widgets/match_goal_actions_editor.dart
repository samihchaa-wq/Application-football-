import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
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

  /// Nouveau design : posée sur le premier but sans buteur, pour y aller.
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
    if (NouveauDesign.actif) return _nuit();
    if (goalActions.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Icon(Icons.sports_soccer_outlined, size: 32),
              const SizedBox(height: 10),
              Text(
                'Aucun but sur ce match.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              const Text(
                'Change le score dans l’en-tête pour ajouter des buts à '
                'compléter.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          // Poignée posée dans la carte : celle de Flutter, sur ordinateur,
          // recouvrait la flèche du buteur.
          buildDefaultDragHandles: false,
          itemCount: goalActions.length,
          onReorderItem: onReorder,
          itemBuilder: (context, index) {
            final goal = goalActions[index];
            return ReorderableDelayedDragStartListener(
              key: ValueKey(goal.localKey),
              index: index,
              enabled: editable,
              child: _GoalActionCard(
                goal: goal,
                dragIndex: editable && goalActions.length > 1 ? index : null,
                squad: squad,
                opponentName: opponentName,
                editable: editable,
                onChanged: onChanged,
              ),
            );
          },
        ),
      ],
    );
  }
}

class _GoalActionCard extends StatelessWidget with _GoalPickers {
  const _GoalActionCard({
    required this.goal,
    required this.dragIndex,
    required this.squad,
    required this.opponentName,
    required this.editable,
    required this.onChanged,
  });

  @override
  final MatchGoalAction goal;

  /// Position du but dans la liste quand il peut être déplacé, sinon nul.
  final int? dragIndex;
  @override
  final List<MatchCompositionEntry> squad;
  @override
  final String opponentName;
  final bool editable;
  @override
  final void Function(MatchGoalAction updated) onChanged;

  @override
  Widget build(BuildContext context) {
    final incomplete = goal.hasUnknownScorer;
    final sideColor = goal.isOwnTeam ? AppTheme.primaryBright : AppTheme.error;
    final borderColor =
        incomplete ? AppTheme.warning : sideColor.withValues(alpha: .55);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: AppTheme.surfaceHigh,
      shape: AppTheme.cardShape(
        radius: 14,
        borderColor: borderColor,
        borderWidth: incomplete ? 1.5 : 1,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _MinuteField(
                  minute: goal.minute,
                  editable: editable,
                  onChanged: (minute) => onChanged(goal.withMinute(minute)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    goal.isOwnTeam ? ClubIdentity.name : opponentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: sideColor,
                    ),
                  ),
                ),
                if (dragIndex case final int index)
                  ReorderableDragStartListener(
                    index: index,
                    child: Tooltip(
                      message: 'Déplacer ce but',
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                          Icons.drag_handle,
                          size: 22,
                          color: sideColor,
                        ),
                      ),
                    ),
                  )
                else
                  Icon(Icons.sports_soccer_outlined,
                      size: 19, color: sideColor),
              ],
            ),
            const SizedBox(height: 6),
            if (goal.isOwnTeam)
              ..._buildOwnRows(context)
            else
              _buildOpponentRow(context),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildOwnRows(BuildContext context) {
    return [
      _AttributionTile(
        icon: const _TileIcon(Icons.sports_soccer_outlined),
        label: 'Buteur',
        value: _scorerLabel,
        muted: goal.hasUnknownScorer,
        enabled: editable,
        onTap: () => _pickScorer(context),
      ),
      if (goal.canCarryAssist)
        _AttributionTile(
          icon: const AssistBootIcon(size: 17),
          label: 'Passe décisive',
          value: _assistLabel,
          muted: goal.assistKind != MatchGoalAssistKind.player,
          // Sans buteur, il n'y a pas de passe décisive à rattacher.
          enabled: editable && goal.scorerParticipantId != null,
          onTap: () => _pickAssist(context),
        ),
    ];
  }

  Widget _buildOpponentRow(BuildContext context) {
    return _AttributionTile(
      icon: const _TileIcon(Icons.flag_outlined),
      label: 'Origine du but',
      value: _originLabel,
      muted: false,
      enabled: editable,
      onTap: () => _pickOpponentOrigin(context),
    );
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
    final ownGoal = NouveauDesign.actif
        ? await _choisitOrigine(context, goal, opponentName)
        : await showModalBottomSheet<bool>(
            context: context,
            showDragHandle: true,
            builder: (sheetContext) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: Text('But de $opponentName'),
                    onTap: () => Navigator.of(sheetContext).pop(false),
                  ),
                  ListTile(
                    leading: const Icon(Icons.shield_moon_outlined),
                    title: Text('CSC ${ClubIdentity.name}'),
                    subtitle: const Text(
                      'Un de nos joueurs a marqué contre son camp.',
                    ),
                    onTap: () => Navigator.of(sheetContext).pop(true),
                  ),
                ],
              ),
            ),
          );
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
    if (NouveauDesign.actif) {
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
    return SizedBox(
      width: 64,
      child: Focus(
        onFocusChange: (value) => _hasFocus = value,
        child: TextField(
          controller: _controller,
          enabled: widget.editable,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w400,
          ),
          inputFormatters: _formatters,
          decoration: InputDecoration(
            isDense: true,
            labelText: 'Min',
            filled: true,
            fillColor: AppTheme.surface,
            labelStyle: TextStyle(color: AppTheme.textFaint),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 10,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppTheme.outline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppTheme.accent, width: 1.5),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: AppTheme.outline.withValues(alpha: .55),
              ),
            ),
          ),
          onChanged: _typed,
        ),
      ),
    );
  }
}

class _AttributionTile extends StatelessWidget {
  const _AttributionTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.muted,
    required this.enabled,
    required this.onTap,
  });

  final Widget icon;
  final String label;
  final String value;
  final bool muted;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Material(
        color: enabled
            ? AppTheme.surface.withValues(alpha: .72)
            : AppTheme.surface.withValues(alpha: .38),
        borderRadius: radius,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            child: Row(
              children: [
                icon,
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppTheme.textFaint,
                              fontSize: 11,
                              height: 1.1,
                            ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                        ).copyWith(
                          color:
                              muted ? AppTheme.warning : AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (enabled) ...[
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right_outlined,
                    size: 18,
                    color: AppTheme.textSecondary,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TileIcon extends StatelessWidget {
  const _TileIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Icon(icon, size: 17, color: AppTheme.textSecondary);
  }
}
