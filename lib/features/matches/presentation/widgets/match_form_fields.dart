import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/domain/club_venue.dart';
import 'package:petit_filet/features/matches/presentation/widgets/venue_picker_sheet.dart';

/// Adresse du match : champ sans icône, bouton « Autre stade » et, pour un
/// match avec adversaire, la case « Garder… » sur une ligne. À domicile, elle
/// change le terrain du club ; à l'extérieur, celui de l'adversaire.
class MatchAddressFields extends StatelessWidget {
  const MatchAddressFields({
    required this.controller,
    required this.enabled,
    required this.onEdited,
    required this.onPickVenue,
    required this.showRemember,
    required this.isHome,
    required this.remember,
    required this.onRememberChanged,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onEdited;
  final VoidCallback onPickVenue;
  final bool showRemember;
  final bool isHome;
  final bool remember;
  final ValueChanged<bool>? onRememberChanged;

  Widget _nuit() => NuitBulle(
        titre: 'Lieu',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: NuitBulle.dans,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NuitAdresse(
                    nom: 'Adresse, facultatif',
                    controleur: controller,
                    actif: enabled,
                    surChange: (_) => onEdited(),
                  ),
                  const SizedBox(height: 10),
                  NuitBouton.noir(
                    'Autre stade',
                    key: const Key('match-form-other-venue'),
                    icone: NuitIcones.stade,
                    onTap: enabled ? onPickVenue : null,
                  ),
                ],
              ),
            ),
            if (showRemember)
              NuitInterrupteur(
                marge: NuitMesures.marge,
                serre: true,
                texte: isHome
                    ? 'Garder pour nos matchs à domicile'
                    : 'Garder cette adresse pour cette équipe',
                valeur: remember,
                occupe: !enabled,
                onChange: onRememberChanged,
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

/// Ouvre la liste des stades connus du club ; renvoie le stade choisi.
Future<ClubVenue?> pickClubVenue({
  required BuildContext context,
  required WidgetRef ref,
  required bool canAdd,
}) async {
  final repository = ref.read(matchesRepositoryProvider);
  final venues = await repository.fetchClubVenues();
  if (!context.mounted) return null;
  return showVenuePickerSheet(
    context: context,
    venues: venues,
    onAdd: canAdd
        ? (name, address) =>
            repository.addClubVenue(name: name, address: address)
        : null,
  );
}
