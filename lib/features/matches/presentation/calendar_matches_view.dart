import 'package:petit_filet/core/utils/club_time.dart';

import 'package:petit_filet/app/shell/module_navigation.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/club_events_repository.dart';
import 'package:petit_filet/features/matches/presentation/calendar_entry_form_page.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/predictions/presentation/merged_matches_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _CalendarDisplayMode { scroll, month }

/// Le Calendrier, page entière : « Nouvel événement » y est
/// le + de l'en-tête. À ouvrir par `PronosHubPage` (lot D) à la place de son
/// propre cadre ; en attendant, [CalendarMatchesView] garde un bouton.
class CalendrierNuit extends StatelessWidget {
  const CalendrierNuit({super.key, this.focusMatchId});

  final String? focusMatchId;

  @override
  Widget build(BuildContext context) =>
      CalendarMatchesView(focusMatchId: focusMatchId, page: true);
}

class CalendarMatchesView extends ConsumerStatefulWidget {
  const CalendarMatchesView({super.key, this.focusMatchId, this.page = false});

  /// Avec son propre en-tête.
  final bool page;

  /// Match sur lequel ouvrir le défilé, sinon le dernier match joué.
  final String? focusMatchId;

  @override
  ConsumerState<CalendarMatchesView> createState() =>
      _CalendarMatchesViewState();
}

class _CalendarMatchesViewState extends ConsumerState<CalendarMatchesView> {
  _CalendarDisplayMode _displayMode = _CalendarDisplayMode.scroll;
  DateTime _monthCursor = DateTime(ClubTime.now().year, ClubTime.now().month);

  @override
  void didUpdateWidget(covariant CalendarMatchesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Un match demandé (notification de disponibilité) se montre dans le
    // défilé, où se trouve son sélecteur de présence.
    if (widget.focusMatchId != null &&
        widget.focusMatchId != oldWidget.focusMatchId &&
        _displayMode != _CalendarDisplayMode.scroll) {
      setState(() => _displayMode = _CalendarDisplayMode.scroll);
    }
  }

  Future<void> _refreshModernMatches() async {
    final state = ref.read(matchesControllerProvider);
    ref.invalidate(clubEventsProvider);
    ref.invalidate(allHistoricalMatchesProvider);
    await ref
        .read(matchesControllerProvider.notifier)
        .load(seasonId: state.selectedSeasonId, allSeasons: true);
  }

  Future<void> _openCreate() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CalendarEntryFormPage()),
    );
    if (!mounted || changed != true) return;
    await _refreshModernMatches();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(matchesFocusRequestProvider, (previous, next) {
      if (_displayMode != _CalendarDisplayMode.month) return;
      final now = ClubTime.now();
      final currentMonth = DateTime(now.year, now.month);
      if (_monthCursor == currentMonth) return;
      setState(() => _monthCursor = currentMonth);
    });

    final isAdmin = ref.watch(isAdminViewProvider);
    return _nuit(context, isAdmin);
  }

  Widget _nuit(BuildContext context, bool isAdmin) {
    // Le grand bouton au-dessus de la liste
    // (Samih, 28 décembre), et non le « + » de la maquette.
    final corps = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isAdmin)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              NuitMesures.espace,
              0,
              NuitMesures.espace,
              NuitMesures.espace,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: NuitPlace.maximum(context),
                ),
                child: NuitBouton.rouge(
                  'Nouvel événement',
                  key: const ValueKey('calendar-new-event-action'),
                  icone: NuitIcones.plus,
                  onTap: _openCreate,
                ),
              ),
            ),
          ),
        Expanded(
          // Avec le bouton au-dessus, pas de fondu en haut de la page : il
          // passerait sur le bouton.
          child: NotificationListener<ScrollNotification>(
            onNotification: (_) => isAdmin,
            child: MergedMatchesView(focusMatchId: widget.focusMatchId),
          ),
        ),
      ],
    );
    if (!widget.page) return corps;
    return NuitPage(
      titre: 'Calendrier',
      retour: false,
      actions: pfHomeActions(context),
      large: true,
      corps: corps,
    );
  }
}
