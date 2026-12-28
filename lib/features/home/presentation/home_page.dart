import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/home/presentation/accueil_nuit.dart';
import 'package:petit_filet/features/home/presentation/home_zone.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/presentation/calendar_entry_form_page.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/club_start_guide.dart';

/// Accueil : « maintenant ». Le dernier match, le prochain, les derniers
/// badges, sur une seule page.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  Timer? _horloge;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(matchesControllerProvider.notifier).load(allSeasons: true);
    });
    // Le cercle se trace, les réponses ouvrent, le Live ouvre, le match finit :
    // sans rien recharger.
    _horloge = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _horloge?.cancel();
    super.dispose();
  }

  Future<void> _recharge() => ref
      .read(matchesControllerProvider.notifier)
      .load(allSeasons: true, forceRefresh: true);

  Future<void> _createFirstMatch() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CalendarEntryFormPage()),
    );
    if (!mounted || created != true) return;
    await ref
        .read(matchesControllerProvider.notifier)
        .load(allSeasons: true, forceRefresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(matchesControllerProvider);
    final now = ServerClock.now();
    final active = [
      for (final m in state.matches)
        if (!m.isCancelled) m,
    ];
    // « Dernier » : le plus récent déjà joué (même sans compte rendu validé),
    // matchs passés ajoutés par le club compris.
    // « Prochain » : le premier à venir, ou celui qui se joue en ce moment.
    final past = active.where((m) {
      final phase = m.phase(now: now);
      return phase == MatchDisplayPhase.past ||
          phase == MatchDisplayPhase.awaitingValidation;
    }).toList()
      ..sort((a, b) => b.kickoffAt.compareTo(a.kickoffAt));
    final historyState = ref.watch(allHistoricalMatchesProvider);
    final history = [
      for (final m
          in historyState.valueOrNull ?? const <HistoricalMatchResult>[])
        matchFromHistory(m),
    ]..sort((a, b) => b.kickoffAt.compareTo(a.kickoffAt));
    final lastIsHistory = history.isNotEmpty &&
        (past.isEmpty || history.first.kickoffAt.isAfter(past.first.kickoffAt));
    final last = lastIsHistory ? history.first : past.firstOrNull;
    final next = active.where((m) {
      final phase = m.phase(now: now);
      return phase == MatchDisplayPhase.upcoming ||
          phase == MatchDisplayPhase.next ||
          phase == MatchDisplayPhase.live;
    }).toList()
      ..sort((a, b) => a.kickoffAt.compareTo(b.kickoffAt));
    // Un club tout neuf : l'administrateur arrive ici, pas au Calendrier. Il
    // doit y trouver par quoi commencer, pas une page vide. Le guide reste
    // jusqu'au premier match joué : une fois ce match créé, il manque encore
    // les joueurs.
    final showsStartGuide = ref.watch(isAdminViewProvider) &&
        past.isEmpty &&
        !(state.isLoading && state.matches.isEmpty) &&
        state.error == null &&
        ref.watch(clubStartGuideVisibleProvider(active.isNotEmpty));
    return AccueilNuit(
      prochain: next.firstOrNull,
      dernier: last,
      dernierEstPasse: lastIsHistory,
      charge: active.isEmpty &&
          ((state.isLoading && state.matches.isEmpty) ||
              (last == null && historyState.isLoading)),
      erreur: state.error != null,
      guide: showsStartGuide
          ? ClubStartGuide(
              hasMatches: active.isNotEmpty,
              onCreateMatch: _createFirstMatch,
              surAccueil: true,
            )
          : null,
      recharge: _recharge,
    );
  }
}
