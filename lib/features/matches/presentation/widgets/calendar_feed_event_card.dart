import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/widgets/calendar_compact_row.dart';
import 'package:petit_filet/core/widgets/calendar_scoreline.dart';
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

    if (NouveauDesign.actif) {
      return carte(onEdit: () => _options(context, edit));
    }
    return row(onEdit: edit);
  }

  /// La même, dans le nouveau design.
  CalendarCarteNuit carte({VoidCallback? onEdit}) => CalendarCarteNuit(
        ligne: row(),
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

  /// La ligne elle-même : le calendrier en lit la hauteur sans l'afficher.
  CalendarCompactRow row({VoidCallback? onEdit}) {
    final editButton = isAdmin
        ? IconButton(
            tooltip: 'Modifier l’événement',
            onPressed: onEdit,
            color: CalendarCardPalette.eventBorder,
            icon: const Icon(Icons.edit_outlined),
          )
        : null;
    final location = event.location.trim();

    return CalendarCompactRow(
      surface: CalendarCardPalette.eventSurface,
      border: CalendarCardPalette.eventBorder,
      when: event.startsAt,
      title: event.title,
      address: location.isEmpty ? null : location,
      semanticLabel: 'Événement.',
      trailing: editButton == null
          ? null
          : SizedBox.square(
              dimension: CalendarCardActionsOverlay.actionExtent,
              child: editButton,
            ),
    );
  }
}
