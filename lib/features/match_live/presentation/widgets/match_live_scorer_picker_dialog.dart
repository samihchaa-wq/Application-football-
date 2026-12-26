import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';

/// Valeur renvoyée quand le choix supplémentaire est retenu (« CSC adverse »).
/// Ce n'est jamais un participantId : il ne peut donc pas y avoir de collision.
const String kMatchLiveExtraChoiceId = '__extra__';

/// Valeur renvoyée quand le coach efface l'attribution déjà enregistrée
/// (« Remettre à attribuer »). Distincte de `null`, qui veut dire « feuille
/// fermée, ne touche à rien ».
const String kMatchLiveClearChoiceId = '__clear__';

/// Liste de joueurs à choisir : buteur, ou remplaçant qui entre.
/// Retourne le participantId choisi, [kMatchLiveExtraChoiceId] si le choix
/// supplémentaire est retenu, [kMatchLiveClearChoiceId] si l'attribution
/// existante est effacée, ou `null` si annulé.
///
/// [playerLeading] remplace l'icône [icon] devant chaque joueur, pour une
/// image qui n'est pas une icône (le crampon de la passe décisive).
Future<String?> pickMatchLiveScorer(
  BuildContext context, {
  required List<MatchCompositionEntry> candidates,
  String title = 'Qui a marqué\u00A0?',
  IconData icon = Icons.sports_soccer_outlined,
  Widget? playerLeading,
  String? extraChoiceLabel,
  IconData extraChoiceIcon = Icons.help_outlined,
  String? clearChoiceLabel,
  IconData clearChoiceIcon = Icons.undo_outlined,

  /// Nouveau design : une précision sous le choix supplémentaire, et ce qui est
  /// choisi pour l'instant.
  String? extraChoiceDetail,
  String? selected,
}) {
  final sorted = [...candidates]
    ..sort((a, b) => compareNames(a.displayName, b.displayName));
  if (NouveauDesign.actif) {
    return nuitFeuille<String>(
      context,
      titre: title,
      contenu: (context) {
        Widget tuile(String id, String nom, {IconData? icone, String? dit}) =>
            NuitTuile(
              choisi: id == selected,
              onTap: () => Navigator.pop(context, id),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 9,
                children: [
                  if (icone != null) Icon(icone, size: 24),
                  Flexible(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          nom,
                          textAlign: TextAlign.center,
                          style: NuitTexte.texte.copyWith(height: 19 / 18),
                        ),
                        if (dit != null)
                          Text(
                            dit,
                            textAlign: TextAlign.center,
                            style: NuitTexte.petit.enGris,
                          ),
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
            if (extraChoiceLabel != null)
              tuile(
                kMatchLiveExtraChoiceId,
                extraChoiceLabel,
                icone: _iconeNuit(extraChoiceIcon),
                dit: extraChoiceDetail,
              ),
            if (clearChoiceLabel != null)
              tuile(
                kMatchLiveClearChoiceId,
                clearChoiceLabel,
                icone: _iconeNuit(clearChoiceIcon),
              ),
            NuitGrille(
              [
                for (final entry in sorted)
                  tuile(entry.participantId, entry.displayName),
              ],
              colonnes: 3,
              dehors: EdgeInsets.zero,
            ),
          ],
        );
      },
      bas: (context) =>
          NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
    );
  }
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // La liste des joueurs remplit l'écran : sans poignée ni bouton d'annulation
    // visibles, il n'y avait plus aucun moyen de refermer la feuille sans
    // désigner quelqu'un.
    showDragHandle: true,
    builder: (context) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Annuler'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (extraChoiceLabel != null)
                ListTile(
                  leading: Icon(extraChoiceIcon),
                  title: Text(extraChoiceLabel),
                  onTap: () =>
                      Navigator.of(context).pop(kMatchLiveExtraChoiceId),
                ),
              if (clearChoiceLabel != null)
                ListTile(
                  leading: Icon(clearChoiceIcon),
                  title: Text(clearChoiceLabel),
                  onTap: () =>
                      Navigator.of(context).pop(kMatchLiveClearChoiceId),
                ),
              if (extraChoiceLabel != null || clearChoiceLabel != null)
                const Divider(height: 1),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: sorted.length,
                  itemBuilder: (context, index) {
                    final entry = sorted[index];
                    return ListTile(
                      leading: playerLeading ?? Icon(icon),
                      title: Text(entry.displayName),
                      onTap: () =>
                          Navigator.of(context).pop(entry.participantId),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

IconData? _iconeNuit(IconData icone) => switch (icone) {
      Icons.shield_moon_outlined => NuitIcones.bouclier,
      Icons.block_outlined => NuitIcones.interdit,
      Icons.help_outlined => NuitIcones.aide,
      _ => null,
    };
