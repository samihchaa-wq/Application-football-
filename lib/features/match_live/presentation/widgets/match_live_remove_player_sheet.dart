import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/theme/pf_button_styles.dart';

/// Choix du joueur à retirer de la feuille de match, puis confirmation.
///
/// Le joueur retiré n'est plus ni sur le terrain ni sur le banc ; il reste
/// proposé dans « Ajouter un joueur » si l'on change d'avis. Renvoie `null`
/// si le coach annule.
Future<MatchCompositionEntry?> showMatchLiveRemovePlayerPicker(
  BuildContext context, {
  required List<MatchCompositionEntry> candidates,
  String? note,

  /// Dans la question, ce que ça change.
  String? message,
}) async {
  // Par ordre alphabétique : on retrouve un prénom sans chercher.
  final sorted = [...candidates]..sort(
      (a, b) => compareNames(a.displayName, b.displayName),
    );
  final chosen = NouveauDesign.actif
      ? await _choisisNuit(context, sorted, note)
      : await showModalBottomSheet<MatchCompositionEntry>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (sheetContext) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * .75,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                    child: Text(
                      'Retirer un joueur',
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                  ),
                  if (note != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Text(
                        note,
                        style: Theme.of(sheetContext).textTheme.bodySmall,
                      ),
                    ),
                  Flexible(
                    child: sorted.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(20),
                            child: Text('Aucun joueur à retirer.'),
                          )
                        : ListView(
                            shrinkWrap: true,
                            children: [
                              for (final entry in sorted)
                                ListTile(
                                  leading:
                                      const Icon(Icons.person_remove_outlined),
                                  title: Text(entry.displayName),
                                  subtitle: Text(
                                    entry.zone == MatchCompositionZone.field
                                        ? 'Terrain'
                                        : 'Banc',
                                  ),
                                  onTap: () =>
                                      Navigator.pop(sheetContext, entry),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
  if (chosen == null || !context.mounted) return null;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => PfDialogue(
      scrollable: true,
      title: Text('Retirer ${chosen.displayName} ?'),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          style: PfButtonStyles.danger,
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Retirer'),
        ),
      ],
    ),
  );
  return confirmed == true ? chosen : null;
}

/// Ceux du terrain, puis ceux du banc.
Future<MatchCompositionEntry?> _choisisNuit(
  BuildContext context,
  List<MatchCompositionEntry> joueurs,
  String? note,
) =>
    nuitFeuilleLongue<MatchCompositionEntry>(
      context,
      titre: 'Retirer un joueur',
      texte: joueurs.isEmpty ? 'Aucun joueur à retirer.' : note,
      contenu: (context) {
        List<Widget> ici(bool terrain) => [
              for (final e in joueurs)
                if ((e.zone == MatchCompositionZone.field) == terrain)
                  NuitChoixLong(
                    e.displayName,
                    onTap: () => Navigator.pop(context, e),
                  ),
            ];
        return NuitGroupes([('Terrain', ici(true)), ('Banc', ici(false))]);
      },
    );

/// Composition où [removed] passe hors de la feuille de match.
List<Map<String, dynamic>> lineupWithoutPlayer(
  MatchComposition lineup,
  MatchCompositionEntry removed,
) =>
    [
      for (final entry in lineup.entries)
        (entry.participantId == removed.participantId
                ? entry.moveTo(MatchCompositionZone.notSelected)
                : entry)
            .toRpcJson(),
    ];
