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
  IconData? extraChoiceIcon = Icons.help_outlined,
  String? clearChoiceLabel,
  IconData clearChoiceIcon = Icons.undo_outlined,

  /// Nouveau design : une précision sous le choix supplémentaire, et ce qui est
  /// choisi pour l'instant.
  String? extraChoiceDetail,
  String? selected,
}) {
  final sorted = [...candidates]
    ..sort((a, b) => compareNames(a.displayName, b.displayName));
  return nuitFeuilleLongue<String>(
    context,
    titre: title,
    annule: 'Annuler',
    contenu: (context) {
      Widget choix(String id, String nom, {IconData? icone, String? dit}) =>
          NuitChoixLong(
            nom,
            icone: icone,
            dit: dit,
            choisi: id == selected,
            onTap: () => Navigator.pop(context, id),
          );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (extraChoiceLabel != null)
            choix(
              kMatchLiveExtraChoiceId,
              extraChoiceLabel,
              icone: _iconeNuit(extraChoiceIcon),
              dit: extraChoiceDetail,
            ),
          if (clearChoiceLabel != null)
            choix(
              kMatchLiveClearChoiceId,
              clearChoiceLabel,
              icone: _iconeNuit(clearChoiceIcon),
            ),
          NuitGrille(
            [
              for (final entry in sorted)
                choix(entry.participantId, entry.displayName),
            ],
            colonnes: 3,
            dehors: EdgeInsets.zero,
          ),
        ],
      );
    },
  );
}

IconData? _iconeNuit(IconData? icone) => switch (icone) {
      Icons.shield_moon_outlined => NuitIcones.bouclier,
      Icons.block_outlined => NuitIcones.interdit,
      Icons.help_outlined => NuitIcones.aide,
      _ => null,
    };
