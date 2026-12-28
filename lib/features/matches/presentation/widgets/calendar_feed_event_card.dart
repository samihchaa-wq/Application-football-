import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/domain/calendar_ligne.dart';
import 'package:petit_filet/features/matches/data/club_events_repository.dart';
import 'package:petit_filet/features/matches/domain/club_event.dart';
import 'package:petit_filet/features/matches/presentation/calendar_entry_form_page.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Carte événement dédiée au flux « Défilé » du calendrier.
class CalendarFeedEventCard extends ConsumerWidget {
  const CalendarFeedEventCard({
    super.key,
    required this.event,
    this.isAdmin = false,
  });

  final ClubEvent event;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> edit() async {
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => CalendarEntryFormPage(event: event)),
      );
      if (changed != true) return;

      // CalendarEntryFormPage invalide déjà clubEventsProvider après une
      // mutation réussie. Attendre le snapshot rafraîchi suffit : la liste
      // conserve alors naturellement son viewport autour de la carte retirée.
      //
      // Ne surtout pas déclencher matchesFocusRequestProvider ici : ce signal
      // sert à un recentrage global du calendrier et peut envoyer l'utilisateur
      // loin de l'événement qu'il vient de supprimer.
      await ref.read(clubEventsProvider.future);
    }

    return carte(onEdit: () => _options(context, edit));
  }

  /// Le calendrier en lit aussi la hauteur, sans l'afficher.
  CalendarCarteNuit carte({VoidCallback? onEdit}) => CalendarCarteNuit(
        ligne: CalendarLigne(
          when: event.startsAt,
          title: event.title,
          address: event.location.trim().isEmpty ? null : event.location.trim(),
        ),
        genre: CalendarGenreNuit.evenement,
        type: 'Événement',
        boutons: [
          if (isAdmin)
            CalendarBoutonNuit(
              NuitIcones.crayon,
              nom: 'Options de l’événement',
              onTap: onEdit,
            ),
        ],
      );

  void _options(BuildContext context, VoidCallback edit) => nuitFeuille<void>(
        context,
        titre: event.title,
        texte: nuitJourSemaine(event.startsAt),
        contenu: (feuille) => NuitLignesFeuille([
          NuitLigne(
            icone: NuitIcones.crayon,
            nom: 'Modifier',
            chevron: false,
            onTap: () {
              Navigator.pop(feuille);
              edit();
            },
          ),
        ]),
        bas: (feuille) => NuitBouton.noir(
          'Fermer',
          onTap: () => Navigator.pop(feuille),
        ),
      );
}
