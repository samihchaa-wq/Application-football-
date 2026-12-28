// Le Calendrier, avec les rendez-vous de la maquette
// (docs/refonte/ecrans/calendrier).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/match_live/data/match_live_notification_repository.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/club_events_repository.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/domain/club_event.dart';
import 'package:petit_filet/features/matches/domain/club_start_progress.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/club_start_guide.dart';
import 'package:petit_filet/features/predictions/presentation/pronos_hub_page.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'accueil_outils.dart' show onEst;
import 'photo_outils.dart';

class _Compte implements AuthRepository {
  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();
  @override
  bool get hasSession => false;
  @override
  bool get currentUserHasNoClub => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Rien implements MatchesRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Matchs extends MatchesController {
  _Matchs(Ref ref, List<MatchModel> l, String? panne) : super(_Rien(), ref) {
    state = MatchesState(
        matches: l, includesAllSeasons: true, isLoading: false, error: panne);
  }
  @override
  Future<void> load(
      {String? seasonId,
      bool allSeasons = false,
      bool forceRefresh = false}) async {}
}

/// Les rendez-vous de la maquette, à l'heure du club.
DateTime _d(int a, int m, int j, [int h = 10, int mn = 0]) =>
    ClubTime.fromWallClock(DateTime(a, m, j, h, mn));

MatchModel _m(
  String id,
  DateTime d,
  String adv, {
  bool chez = true,
  (int, int)? score,
  int? j,
  String type = 'championnat',
  String? statut,
  String? ou = _chez,
  String? direct,
}) =>
    MatchModel(
      id: id,
      seasonId: 's1',
      opponentId: 'o$id',
      kickoffAt: d,
      isHome: chez,
      plannedDurationMinutes: 90,
      status: statut ?? (score == null ? 'a_venir' : 'termine'),
      ownScore: score?.$1,
      opponentScore: score?.$2,
      liveState: direct,
      resultValidatedAt: score == null ? null : d.add(const Duration(hours: 2)),
      opponentName: adv,
      seasonName: '2026-2027',
      matchType: type,
      championshipRound: j,
      address: ou,
    );

const _chez = 'Stade des Tilleuls, 4 rue du Lavoir';
const _loin = 'Stade municipal, 12 chemin des Peupliers';
const _long = 'Olympique de Saint-Aubin-les-Tilleuls';

/// [saisir] : le match du 3 janvier attend son résultat. [direct] : celui du
/// 10 se joue.
List<MatchModel> _matchs({bool saisir = false, bool direct = false}) => [
      _m('1', _d(2026, 12, 6), _long, score: (0, 2), type: 'amical'),
      _m('2', _d(2026, 12, 13), 'US Clairval',
          chez: false, score: (1, 1), j: 9, ou: _loin),
      _m('3', _d(2026, 12, 20), 'Racing Corvenoire', score: (3, 1), j: 10),
      _m('4', _d(2027, 1, 3), 'FC Pont-Merlan',
          score: saisir ? null : (3, 1), j: 11),
      _m('5', _d(2027, 1, 10), 'AS Montcornu',
          j: 12, direct: direct ? 'running' : null),
      _m('6', _d(2027, 1, 13, 20), '', type: 'entre_nous'),
      _m('7', _d(2027, 1, 17), _long, chez: false, j: 13, ou: _loin),
      _m('8', _d(2027, 1, 24), 'US Clairval', j: 14, statut: 'annule'),
      _m('9', _d(2027, 2, 7), 'Racing Corvenoire', type: 'amical'),
    ];

final _fetes = [
  ClubEvent(
    id: 'e1',
    seasonId: 's1',
    title: 'Repas du club',
    startsAt: _d(2027, 1, 23, 19, 30),
    location: 'Salle des fêtes, place du Marché',
    createdBy: 'x',
  ),
];

final _anciens = [
  HistoricalMatchResult(
    id: 'h1',
    date: _d(2026, 5, 17),
    opponentName: 'FC Pont-Merlan',
    ownScore: 2,
    opponentScore: 2,
    isHome: true,
    hasTime: false,
    matchType: 'championnat',
    championshipRound: 22,
  ),
  HistoricalMatchResult(
    id: 'h2',
    date: _d(2026, 5, 31),
    opponentName: 'AS Montcornu',
    ownScore: 4,
    opponentScore: 1,
    isHome: false,
    hasTime: true,
    matchType: 'championnat',
    championshipRound: 23,
    address: 'Stade de la Gare, 3 avenue des Platanes',
  ),
];

class _Cas {
  const _Cas({
    this.matchs,
    this.sur = '4',
    this.admin = false,
    this.indispo = false,
    this.vide = false,
    this.panne,
    this.quand,
  });

  final List<MatchModel> Function()? matchs;
  final String? sur;
  final bool admin;
  final bool indispo;
  final bool vide;
  final String? panne;

  /// L'heure qu'il est ; sinon le lendemain du dernier match, à 18 h.
  final DateTime? quand;
}

List<Override> _r(_Cas c) => [
      authControllerProvider.overrideWith((ref) => AuthController(_Compte())),
      matchesControllerProvider.overrideWith(
        (ref) => _Matchs(
          ref,
          c.vide ? [] : c.matchs?.call() ?? _matchs(),
          c.panne,
        ),
      ),
      isAdminViewProvider.overrideWithValue(c.admin),
      sportsManagementEnabledProvider.overrideWithValue(true),
      clubModulesProvider
          .overrideWith((ref) async => const ClubModules.allEnabled()),
      clubEventsProvider
          .overrideWith((ref) => Stream.value(c.vide ? [] : _fetes)),
      allHistoricalMatchesProvider
          .overrideWith((ref) => Stream.value(c.vide ? [] : _anciens)),
      matchLiveNotificationStatusProvider.overrideWith(
        (ref, id) async => MatchLiveNotificationStatus(
          eligible: id == '5',
          subscribed: false,
        ),
      ),
      myMatchAvailabilityProvider.overrideWith(
        (ref, id) async => id != '5' && id != '6'
            ? null
            : MatchAvailability(
                matchId: id,
                participantId: 'p',
                seasonPlayerId: 'sp',
                isEligible: true,
                status: MatchAvailabilityStatus.fromWire(
                  id == '6' ? 'available' : 'no_response',
                ),
                privateComment: null,
                updatedAt: null,
                availabilityState: 'open',
                opensAt: _d(2027, 1, 4, 12),
                kickoffAt: id == '5' ? _d(2027, 1, 10) : _d(2027, 1, 13, 20),
                canRespond: !c.indispo,
                compositionState: 'draft',
                unavailabilityStartsOn: c.indispo ? _d(2027, 1, 5) : null,
                unavailabilityEndsOn: c.indispo ? _d(2027, 1, 15) : null,
              ),
      ),
      clubStartGuideHiddenProvider.overrideWith((ref) async => false),
      clubStartProgressProvider.overrideWith(
        (ref, h) async => ClubStartProgress(
          hasLogo: true,
          hasOpenSeason: true,
          hasMatches: h,
          activeMembers: 1,
        ),
      ),
    ];

void main() {
  Future<void> ouvre(WidgetTester t, _Cas c, {double hauteur = 845}) async {
    // Le téléphone a du réseau.
    for (final canal in ['connectivity', 'connectivity_status']) {
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel('dev.fluttercommunity.plus/$canal'),
        (m) async => m.method == 'check' ? ['wifi'] : null,
      );
    }
    onEst(c.quand ?? _d(2027, 1, 4, 18));
    telephone(t, hauteur);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      appli(
        PronosHubPage(initialCategory: 'matches', focusMatchId: c.sur),
        onglet: 1,
        reglages: _r(c),
      ),
    );
    await attends(t, 40);
  }

  final cas = {
    'calendrier': const _Cas(),
    'calendrier-prochain': const _Cas(sur: '5'),
    'calendrier-attente': _Cas(matchs: () => _matchs(saisir: true)),
    'calendrier-direct': _Cas(
      matchs: () => _matchs(direct: true),
      sur: '5',
      quand: _d(2027, 1, 10, 10, 20),
    ),
    'calendrier-indispo': const _Cas(indispo: true, sur: '5'),
    'calendrier-admin': _Cas(matchs: () => _matchs(saisir: true), admin: true),
    'calendrier-joue': _Cas(admin: true, quand: _d(2027, 1, 3, 20)),
    'calendrier-passe': const _Cas(sur: '1'),
    'calendrier-neuf': const _Cas(vide: true, admin: true),
    'calendrier-vide': const _Cas(vide: true),
    'calendrier-panne': const _Cas(
      vide: true,
      panne: 'Pas de connexion. Vérifie ton réseau, puis réessaie.',
    ),
  };

  photographie('calendrier', (t) async {
    for (final MapEntry(key: nom, value: c) in cas.entries) {
      await ouvre(t, c);
      await photo(t, nom);
      if (nouveau) {
        // Le score suffit : sa couleur dit déjà le résultat.
        for (final mot in ['Victoire', 'Nul', 'Défaite']) {
          expect(find.text(mot), findsNothing, reason: nom);
        }
        // La date a sa colonne, à gauche de la carte ; dans la carte quand le
        // texte est trop grand pour les deux.
        final ici = t.element(find.byType(Scaffold).first);
        final serre = MediaQuery.sizeOf(ici).width /
                (MediaQuery.textScalerOf(ici).scale(10) / 10) <
            350;
        if (nom == 'calendrier-prochain') {
          expect(
            find.text('10 janvier'),
            serre ? findsNothing : findsOneWidget,
          );
        }
        // Le grand bouton rouge en haut de la liste, pour l'admin seulement.
        expect(
          find.widgetWithText(NuitBouton, 'Nouvel événement'),
          c.admin ? findsOneWidget : findsNothing,
          reason: nom,
        );
      }
    }
  });

  photographie('calendrier, à l’heure du club', (t) async {
    if (!nouveau) return;
    await ouvre(t, cas['calendrier-attente']!, hauteur: 3000);
    expect(find.text('Résultat en attente'), findsNWidgets(2));
    await ouvre(t, cas['calendrier-admin']!, hauteur: 3000);
    expect(find.text('Résultat à saisir'), findsOneWidget);
    expect(find.text('Saisir le résultat'), findsOneWidget);
    await ouvre(t, cas['calendrier-direct']!, hauteur: 3000);
    expect(find.text('En direct'), findsWidgets);
  });

  photographie('calendrier, les places de la maquette', (t) async {
    if (!nouveau) return;
    await ouvre(t, cas['calendrier-admin']!, hauteur: 3000);
    final un = MediaQuery.textScalerOf(t.element(find.text('Calendrier').first))
            .scale(10) ==
        10;
    // Le bouton est au-dessus de la liste, pas parmi les icônes du haut.
    expect(
      t.getTopLeft(find.byKey(const ValueKey('calendar-new-event-action'))).dy,
      greaterThan(
        t.getBottomLeft(find.byIcon(NuitIcones.workspacePremium)).dy,
      ),
    );
    if (!un) return;
    double haut(String mot) => t.getTopLeft(find.text(mot).first).dy;
    // Une saison : 37 points ; un mois : 39.
    expect(haut('Mai 2026') - haut('Saison 2025-2026'), 37 - 8 + 6);
    expect(
      t.getTopLeft(find.byType(CalendarCarteNuit).first).dy - haut('Mai 2026'),
      39 - 6,
    );
  });
}
