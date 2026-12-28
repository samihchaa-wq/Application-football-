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

/// Le journal du coach : le dernier fait en haut, les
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
