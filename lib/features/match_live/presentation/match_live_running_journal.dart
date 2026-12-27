part of 'match_live_running_page.dart';

enum _JournalAction { scorer, assist, delete }

/// Ce que le coach peut corriger sur un fait du match.
List<(_JournalAction, String)> _corrections(MatchLiveEvent event) => [
      if (ClubRules.enabled(ClubFeature.liveScorers) &&
          event.type == MatchLiveEventType.goalUs)
        (
          _JournalAction.scorer,
          event.needsScorer ? 'Choisir le buteur' : 'Corriger le buteur',
        ),
      if (ClubRules.enabled(ClubFeature.liveAssists) &&
          event.type == MatchLiveEventType.goalUs &&
          event.scorerParticipantId != null)
        (
          _JournalAction.assist,
          event.assistName == null
              ? 'Ajouter la passe décisive'
              : 'Corriger la passe décisive',
        ),
      if (ClubRules.enabled(ClubFeature.liveEventDeletion))
        (_JournalAction.delete, 'Retirer'),
    ];

/// Le journal du coach dans le nouveau design : le dernier fait en haut, les
/// changements validés ensemble dans un cadre à la couleur de leur repère.
class _JournalNuit extends StatelessWidget {
  const _JournalNuit({
    required this.events,
    required this.canEdit,
    required this.onAction,
    this.feuille = false,
  });

  final List<MatchLiveEvent> events;
  final bool canEdit;
  final void Function(_JournalAction, MatchLiveEvent) onAction;

  /// Dans sa feuille : aligné sur le titre, et une correction prend sa place.
  final bool feuille;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return Padding(
        padding: feuille
            ? const EdgeInsets.fromLTRB(20, 8, 20, 0)
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Text(
          'Aucun événement pour le moment.',
          style: NuitTexte.texte.enGris,
        ),
      );
    }
    final salvos = ClubRules.enabled(ClubFeature.liveSubstitutionColors)
        ? substitutionSalvosByEvent(events)
        : const <MatchLiveEvent, SubstitutionSalvo>{};
    final marks = ClubRules.enabled(ClubFeature.liveShowBenchCounts)
        ? substitutionExitMarksByEvent(events)
        : const <MatchLiveEvent, SubstitutionExitMark>{};
    final ordered = events.reversed.toList();
    final lignes = <Widget>[];
    var trait = false;
    for (var i = 0; i < ordered.length;) {
      final salvo = salvos[ordered[i]];
      if (salvo == null) {
        final ligne = _ligne(context, ordered[i], marks, null);
        lignes.add(trait ? SousUnTraitNuit(child: ligne) : ligne);
        trait = true;
        i++;
        continue;
      }
      final couleur = substitutionSalvoColor(salvo);
      final groupe = <Widget>[];
      while (i < ordered.length && identical(salvos[ordered[i]], salvo)) {
        groupe.add(_ligne(context, ordered[i], marks, couleur));
        i++;
      }
      lignes.add(
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          // Dessiné par-dessus : le cadre ne pousse rien.
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: couleur, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: groupe,
          ),
        ),
      );
      trait = false;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: lignes,
    );
  }

  Widget _ligne(
    BuildContext context,
    MatchLiveEvent event,
    Map<MatchLiveEvent, SubstitutionExitMark> marks,
    Color? couleur,
  ) {
    final choix =
        canEdit ? _corrections(event) : const <(_JournalAction, String)>[];
    final menu = choix.isEmpty
        ? null
        : NuitIcone(
            NuitIcones.menu,
            nom: 'Corriger',
            taille: 22,
            cote: 44,
            onTap: () => _corrige(context, event, choix),
          );
    if (event.type != MatchLiveEventType.substitution) {
      return ButLiveNuit(event, menu: menu, feuille: feuille);
    }
    final mark = marks[event];
    final passage = mark == null
        ? null
        : Semantics(
            label: 'Passage ${mark.rest} sur le banc, série ${mark.rank}',
            excludeSemantics: true,
            child: PassageNuit(mark.label, couleur ?? NuitCouleurs.bord),
          );
    final echange = EchangeNuit(
      entre: event.playerInName ?? '?',
      sort: event.playerOutName ?? '?',
    );
    // Texte très agrandi : les prénoms prennent toute la largeur, dessous.
    final dessous = boutonsDessous(context);
    final ligne = Row(
      children: [
        if (passage != null) ...[passage, const SizedBox(width: 10)],
        Expanded(child: dessous ? const SizedBox() : echange),
        const SizedBox(width: 10),
        MinuteNuit(event.minute),
        if (menu != null) ...[
          const SizedBox(width: 4),
          // Sous ceux des buts : il dépasse un peu du cadre.
          SizedBox(
            width: 38,
            height: 44,
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              minWidth: 44,
              maxWidth: 44,
              child: menu,
            ),
          ),
        ],
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, 4, menu == null ? 4 : 0, 4),
        child: dessous
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [ligne, echange],
              )
            : ligne,
      ),
    );
  }

  Future<void> _corrige(
    BuildContext context,
    MatchLiveEvent event,
    List<(_JournalAction, String)> choix,
  ) async {
    if (feuille) Navigator.pop(context);
    final action = await nuitFeuilleLongue<_JournalAction>(
      context,
      titre: 'Corriger',
      contenu: (context) => Column(
        spacing: 8,
        children: [
          for (final (action, mot) in choix)
            NuitBouton.noir(mot, onTap: () => Navigator.pop(context, action)),
        ],
      ),
    );
    if (action != null) onAction(action, event);
  }
}

class _LiveJournal extends StatelessWidget {
  const _LiveJournal({
    super.key,
    required this.events,
    required this.expanded,
    required this.canEdit,
    required this.onExpandedChanged,
    required this.onEditScorer,
    required this.onEditAssist,
    required this.onDelete,
    this.plain = false,
    this.title = 'Journal du match',
    this.emptyText = 'Aucun événement pour le moment.',
  });

  /// Vue spectateur : ni encadrés de salve ni repères « passage.série ».
  final bool plain;
  final String title;
  final String emptyText;

  final List<MatchLiveEvent> events;
  final bool expanded;
  final bool canEdit;
  final ValueChanged<bool> onExpandedChanged;
  final ValueChanged<MatchLiveEvent> onEditScorer;
  final ValueChanged<MatchLiveEvent> onEditAssist;
  final ValueChanged<MatchLiveEvent> onDelete;

  @override
  Widget build(BuildContext context) {
    final ordered = events.reversed.toList();
    final latest = ordered.isEmpty ? null : ordered.first;
    final salvos =
        plain || !ClubRules.enabled(ClubFeature.liveSubstitutionColors)
            ? <MatchLiveEvent, SubstitutionSalvo>{}
            : substitutionSalvosByEvent(events);
    final marks = plain || !ClubRules.enabled(ClubFeature.liveShowBenchCounts)
        ? <MatchLiveEvent, SubstitutionExitMark>{}
        : substitutionExitMarksByEvent(events);

    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            onTap: () => onExpandedChanged(!expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.cardPadding,
                vertical: AppSpacing.compactCardPadding,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(Icons.receipt_long_outlined),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w400),
                    ),
                  ),
                  if (events.isNotEmpty)
                    Text(
                      '${events.length}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  const SizedBox(width: AppSpacing.microGap),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_outlined
                        : Icons.keyboard_arrow_down_outlined,
                  ),
                ],
              ),
            ),
          ),
          if (latest == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.cardPadding,
                0,
                AppSpacing.cardPadding,
                AppSpacing.cardPadding,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(emptyText),
              ),
            )
          else if (!expanded) ...[
            const Divider(height: 1),
            _framed(
              salvos[latest],
              _JournalEventRow(
                event: latest,
                mark: marks[latest],
                canEdit: false,
                canEditScorer: canEdit,
                onEditScorer: onEditScorer,
                onEditAssist: onEditAssist,
                onDelete: onDelete,
              ),
            ),
          ] else ...[
            const Divider(height: 1),
            ..._expandedRows(ordered, salvos, marks),
          ],
        ],
      ),
    );
  }

  Widget _framed(SubstitutionSalvo? salvo, Widget child) => salvo == null
      ? child
      : SubstitutionSalvoFrame(
          salvo: salvo,
          margin: const EdgeInsets.fromLTRB(4, 4, 4, 4),
          child: child,
        );

  /// Liste dépliée : les remplacements consécutifs d'une même salve partagent
  /// un encadré coloré, les autres lignes restent séparées par un trait.
  List<Widget> _expandedRows(
    List<MatchLiveEvent> ordered,
    Map<MatchLiveEvent, SubstitutionSalvo> salvos,
    Map<MatchLiveEvent, SubstitutionExitMark> marks,
  ) {
    Widget row(MatchLiveEvent event) => _JournalEventRow(
          event: event,
          mark: marks[event],
          canEdit: canEdit,
          canEditScorer: canEdit,
          onEditScorer: onEditScorer,
          onEditAssist: onEditAssist,
          onDelete: onDelete,
        );

    final widgets = <Widget>[];
    var index = 0;
    while (index < ordered.length) {
      if (widgets.isNotEmpty) {
        widgets.add(const Divider(height: 1, indent: 48));
      }
      final salvo = salvos[ordered[index]];
      if (salvo == null) {
        widgets.add(row(ordered[index]));
        index += 1;
        continue;
      }
      final group = <Widget>[];
      while (
          index < ordered.length && identical(salvos[ordered[index]], salvo)) {
        group.add(row(ordered[index]));
        index += 1;
      }
      widgets.add(_framed(salvo, Column(children: group)));
    }
    return widgets;
  }
}

class _JournalEventRow extends StatelessWidget {
  const _JournalEventRow({
    required this.event,
    this.mark,
    required this.canEdit,
    required this.canEditScorer,
    required this.onEditScorer,
    required this.onEditAssist,
    required this.onDelete,
  });

  final MatchLiveEvent event;

  /// Repère du joueur qui sort : il remplace l'icône. `null` sur un but.
  final SubstitutionExitMark? mark;
  final bool canEdit;
  final bool canEditScorer;
  final ValueChanged<MatchLiveEvent> onEditScorer;
  final ValueChanged<MatchLiveEvent> onEditAssist;
  final ValueChanged<MatchLiveEvent> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, color, label) = switch (event.type) {
      MatchLiveEventType.goalUs => (
          Icons.sports_soccer_outlined,
          theme.colorScheme.onSurface,
          liveGoalLabel(event),
        ),
      MatchLiveEventType.goalThem => (
          Icons.sports_soccer_outlined,
          theme.colorScheme.error,
          liveGoalLabel(event),
        ),
      MatchLiveEventType.substitution => (
          Icons.swap_horiz_outlined,
          theme.colorScheme.secondary,
          '${event.playerInName ?? '?'} entre · '
              '${event.playerOutName ?? '?'} sort',
        ),
    };
    final hasScore =
        event.scoreOwnAfter != null && event.scoreAdverseAfter != null;
    final canChooseScorer = canEditScorer &&
        ClubRules.enabled(ClubFeature.liveScorers) &&
        event.type == MatchLiveEventType.goalUs &&
        event.needsScorer;
    final canCorrect = canEdit &&
        (ClubRules.enabled(ClubFeature.liveEventDeletion) ||
            (event.type == MatchLiveEventType.goalUs &&
                ClubRules.enabled(ClubFeature.liveScorers)));
    final isSubstitution = event.type == MatchLiveEventType.substitution;
    final isOpponentGoal = event.type == MatchLiveEventType.goalThem;
    final goalIndent =
        (MediaQuery.sizeOf(context).width * .12).clamp(36.0, 64.0).toDouble();

    Widget actions() => PopupMenuButton<_JournalAction>(
          tooltip: 'Corriger',
          onSelected: (action) {
            switch (action) {
              case _JournalAction.scorer:
                onEditScorer(event);
              case _JournalAction.assist:
                onEditAssist(event);
              case _JournalAction.delete:
                onDelete(event);
            }
          },
          itemBuilder: (context) => [
            for (final (action, label) in _corrections(event))
              PopupMenuItem(
                value: action,
                child: Row(
                  children: [
                    Icon(
                      switch (action) {
                        _JournalAction.scorer => Icons.person_search_outlined,
                        _JournalAction.assist => Icons.emoji_events_outlined,
                        _JournalAction.delete => Icons.delete_outlined,
                      },
                    ),
                    const SizedBox(width: AppSpacing.contentGap),
                    Flexible(child: Text(label)),
                  ],
                ),
              ),
          ],
        );

    if (isSubstitution) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 32,
              child: mark == null ? null : SubstitutionExitBadge(mark: mark!),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: LiveSubstitutionLine(
                playerInName: event.playerInName ?? '?',
                playerOutName: event.playerOutName ?? '?',
              ),
            ),
            const SizedBox(width: 4),
            Text(
              "${event.minute}'",
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w400,
              ),
            ),
            if (canCorrect) ...[const SizedBox(width: 2), actions()],
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Align(
                  alignment: isOpponentGoal
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: isOpponentGoal ? 0 : goalIndent,
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: canChooseScorer ? () => onEditScorer(event) : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(icon, size: 20, color: color),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: constraints.maxWidth * .52,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: isOpponentGoal
                                    ? CrossAxisAlignment.end
                                    : CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    label,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: isOpponentGoal
                                        ? TextAlign.right
                                        : TextAlign.left,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                  if (hasScore)
                                    Text(
                                      '${event.scoreOwnAfter}-'
                                      '${event.scoreAdverseAfter}',
                                      textAlign: isOpponentGoal
                                          ? TextAlign.right
                                          : TextAlign.left,
                                      style:
                                          theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w400,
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
                ),
              ),
              const SizedBox(width: 6),
              Text(
                "${event.minute}'",
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w400,
                ),
              ),
              if (canCorrect) ...[const SizedBox(width: 2), actions()],
            ],
          ),
        );
      },
    );
  }
}
