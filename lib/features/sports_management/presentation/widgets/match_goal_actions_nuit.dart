part of 'match_goal_actions_editor.dart';

/// Les buts du compte rendu dans le nouveau design : une bulle par but, son
/// équipe dans le bandeau, puis des cases noires à toucher.
extension on MatchGoalActionsEditor {
  Widget _nuit() {
    if (goalActions.isEmpty) {
      return TraceNuit(
        PieceNuit.bloc,
        child: NuitSeule(
          icone: NuitIcones.ballon,
          titre: 'Aucun but sur ce match.',
          texte: editable ? 'Touche + en haut pour en ajouter un.' : null,
        ),
      );
    }
    final deplace = editable && goalActions.length > 1;
    final incomplet = goalActions.indexWhere((goal) => goal.hasUnknownScorer);
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: goalActions.length,
      onReorderItem: onReorder,
      // Le but tenu passe au-dessus des autres, cerné de blanc.
      proxyDecorator: (child, _, __) => Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            child,
            Positioned(
              left: NuitMesures.espace,
              right: NuitMesures.espace,
              top: 0,
              bottom: NuitMesures.espace,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 3),
                    borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      itemBuilder: (context, index) {
        final goal = goalActions[index];
        return ReorderableDelayedDragStartListener(
          key: ValueKey(goal.localKey),
          index: index,
          enabled: deplace,
          child: TraceNuit(
            PieceNuit.bloc,
            child: _ButNuit(
              key: index == incomplet ? incompleteKey : null,
              goal: goal,
              dragIndex: deplace ? index : null,
              squad: squad,
              opponentName: opponentName,
              editable: editable,
              onChanged: onChanged,
            ),
          ),
        );
      },
    );
  }
}

class _ButNuit extends StatelessWidget with _GoalPickers {
  const _ButNuit({
    required this.goal,
    required this.dragIndex,
    required this.squad,
    required this.opponentName,
    required this.editable,
    required this.onChanged,
    super.key,
  });

  @override
  final MatchGoalAction goal;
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
    final teinte = goal.hasUnknownScorer
        ? NuitTeinte.or
        : goal.isOwnTeam
            ? NuitTeinte.marine
            : NuitTeinte.ardoise;
    final minute = _MinuteField(
      minute: goal.minute,
      editable: editable,
      onChanged: (minute) => onChanged(goal.withMinute(minute)),
    );
    final cases = [
      if (!goal.isOwnTeam)
        _case(
          'Origine du but',
          _originLabel,
          const Icon(NuitIcones.drapeau, size: 18, color: NuitCouleurs.gris),
          () => _pickOpponentOrigin(context),
        )
      else ...[
        _case(
          'Buteur',
          _scorerLabel,
          const DessinNuit.ballon(hauteur: 17),
          () => _pickScorer(context),
          manque: goal.hasUnknownScorer,
        ),
        if (goal.canCarryAssist)
          _case(
            'Passe décisive',
            _assistLabel,
            const DessinNuit.chaussure(hauteur: 15),
            // Sans buteur, il n'y a pas de passe décisive à rattacher.
            goal.scorerParticipantId == null
                ? null
                : () => _pickAssist(context),
            manque: goal.assistKind == MatchGoalAssistKind.unknown,
          ),
      ],
    ];
    return NuitBulle(
      teinte: teinte,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: teinte.bandeau,
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.only(left: NuitMesures.marge),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      goal.isOwnTeam ? ClubIdentity.name : opponentName,
                      style: NuitTexte.petit.enDemi.copyWith(height: 18 / 15),
                    ),
                  ),
                ),
                if (dragIndex case final int index)
                  ReorderableDragStartListener(
                    index: index,
                    child: const Tooltip(
                      message: 'Déplacer ce but',
                      child: SizedBox(
                        width: 48,
                        height: 44,
                        child: Icon(NuitIcones.poignee, size: 25),
                      ),
                    ),
                  )
                else
                  const SizedBox(
                    width: 48,
                    height: 44,
                    child: Icon(NuitIcones.ballon, size: 22),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: boutonsDessous(context)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [minute, ...cases],
                  )
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        SizedBox(width: 54, child: minute),
                        for (final c in cases) Expanded(child: c),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _case(
    String nom,
    String valeur,
    Widget icone,
    VoidCallback? onTap, {
    bool manque = false,
  }) {
    final touche = editable ? onTap : null;
    return Semantics(
      container: true,
      button: true,
      enabled: touche != null,
      label: '$nom : $valeur',
      onTap: touche,
      excludeSemantics: true,
      child: NuitAppui(
        onTap: touche,
        child: CaseNuit(
          nom: nom,
          icone: icone,
          fleche: touche == null ? null : NuitIcones.suiv,
          child: Text(
            valeur,
            style: NuitTexte.texte.enDemi.copyWith(
              height: 20 / 18,
              color: manque ? NuitCouleurs.ambre : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Vrai : contre son camp. Faux : un but de l'adversaire. Rien : annulé.
Future<bool?> _choisitOrigine(
  BuildContext context,
  MatchGoalAction goal,
  String opponentName,
) =>
    nuitFeuille<bool>(
      context,
      titre: 'Origine du but',
      contenu: (context) {
        Widget choix(bool csc, IconData icone, String nom, [String? dit]) =>
            NuitTuile(
              choisi: goal.isOwnGoal == csc,
              onTap: () => Navigator.pop(context, csc),
              child: Row(
                spacing: 12,
                children: [
                  Icon(icone, size: 24),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(nom, style: NuitTexte.texte),
                        if (dit != null)
                          Text(dit, style: NuitTexte.petit.enGris),
                      ],
                    ),
                  ),
                ],
              ),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            choix(false, NuitIcones.drapeau, 'But de $opponentName'),
            choix(
              true,
              NuitIcones.bouclier,
              'CSC ${ClubIdentity.name}',
              'Un de nos joueurs a marqué contre son camp.',
            ),
          ],
        );
      },
      bas: (context) =>
          NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
    );
