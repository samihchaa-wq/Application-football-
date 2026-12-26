// Le compte rendu d'un match, dans le nouveau design.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/sports_management/data/match_sport_report_repository.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:petit_filet/features/sports_management/domain/match_sport_report.dart';
import 'package:petit_filet/features/sports_management/presentation/match_report_page.dart';

import 'photo_outils.dart';

const _onze = 'GB:Yanis|DG:Margaux|DCG:Samba|DCD:Pierre-Emmanuel|DD:Thomas Ra.|'
    'MDG:Aurélien|MDD:Baptiste|MOC:Tiago|AG:Gaël|BU:Corentin|AD:Rayan';
const _banc = ['Driss', 'Thomas Pe.', 'Nassim', 'Hugo'];

Map<String, dynamic> _but(
  int? minute, {
  String? de,
  String? passe,
  bool eux = false,
}) =>
    {
      'id': 'b$minute',
      'minute': minute,
      'team_side': eux ? 'opponent' : 'as_grinta',
      'scorer_participant_id': de,
      'scorer_name': de,
      'assist_participant_id': passe,
      'assist_name': passe,
      'assist_kind': passe != null
          ? 'player'
          : de == null
              ? 'unknown'
              : 'none',
      'source': 'live',
    };

MatchSportReport _rendu({
  bool corrige = false,
  bool ouvert = true,
  bool joue = true,
  bool buts = true,
  String adversaire = 'FC Pont-Merlan',
}) {
  final places = formationForCode('4-2-1-3').slots;
  Map<String, dynamic> joueur(String nom, String zone, int i, Offset? ou) => {
        'participant_id': nom,
        'season_player_id': 'sp-$nom',
        'display_name': nom,
        'is_goalkeeper': nom == 'Yanis',
        'zone': zone,
        'x': ou?.dx,
        'y': ou?.dy,
        'sort_order': i,
        'availability_status': 'available',
        'convocation_status': 'convoked',
        'selection_status': zone == 'field' ? 'starter' : 'substitute',
      };
  return MatchSportReport.fromRpc({
    'match_id': 'm',
    'opponent_name': adversaire,
    'is_home': true,
    'kickoff_at': DateTime.now()
        .add(Duration(days: joue ? -1 : 2))
        .toUtc()
        .toIso8601String(),
    'score_own': buts ? 3 : 0,
    'score_as_grinta': buts ? 3 : 0,
    'score_adverse': buts ? 1 : 0,
    'version': corrige ? 1 : 0,
    'is_correction': corrige,
    'is_editable': ouvert,
    'live_finished': joue,
    'lineup': {
      'match_id': 'm',
      'formation_code': '4-2-1-3',
      'status': 'published',
      'version': 1,
      'entries': [
        for (final (i, p) in _onze.split('|').indexed)
          joueur(
            p.split(':')[1],
            'field',
            i,
            places.firstWhere((s) => s.label == p.split(':')[0]).position,
          ),
        for (final (i, n) in _banc.indexed) joueur(n, 'bench', i, null),
      ],
    },
    'goal_actions': [
      if (buts) ...[
        _but(8, de: 'Corentin', passe: 'Tiago'),
        _but(19, eux: true),
        _but(31, de: 'Gaël'),
        _but(null),
      ],
    ],
    'add_player_options': {
      'roster': [
        for (final n in ['Abdoulaye', 'Moussa', 'Sofiane'])
          {'season_player_id': 'sp-$n', 'display_name': n},
      ],
      'guests': [
        {'guest_player_id': 'g', 'display_name': 'Bastien', 'is_guest': true},
      ],
    },
  });
}

class _Depot implements MatchSportReportRepository {
  _Depot(this.rendu);

  MatchSportReport rendu;
  List<MatchGoalAction>? buts;
  int? nous;
  MatchComposition? compo;

  @override
  Future<MatchSportReport> fetch(String matchId) async => rendu;

  @override
  Future<MatchSportReport> submit({
    required String matchId,
    required int knownVersion,
    required int scoreOwn,
    required int scoreAdverse,
    required MatchComposition lineup,
    required List<MatchGoalAction> goalActions,
    String? reason,
  }) async {
    buts = goalActions;
    nous = scoreOwn;
    compo = lineup;
    return rendu;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  Future<_Depot> ouvre(
    WidgetTester t,
    MatchSportReport rendu, {
    bool seule = false,
    double hauteur = 1200,
  }) async {
    telephone(t, hauteur);
    final depot = _Depot(rendu);
    const vue = MatchReportView(matchId: 'm', embedded: true);
    await t.pumpWidget(
      appli(
        seule
            ? const MatchReportPage(matchId: 'm')
            : nouveau
                ? const FicheNuit(enfants: [vue])
                : const SingleChildScrollView(child: vue),
        onglet: 1,
        reglages: [
          matchSportReportRepositoryProvider.overrideWithValue(depot),
          matchDetailsProvider
              .overrideWith((ref, _) => throw StateError('rien')),
          matchInfoProvider.overrideWith(
            (ref, _) async => const MatchInfo(
              kickoffAt: null,
              address: null,
              lastEncounters: [],
            ),
          ),
        ],
      ),
    );
    await attends(t);
    return depot;
  }

  Future<void> touche(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(f);
    await attends(t);
  }

  photographie('la saisie, juste après le match', (t) async {
    final depot = await ouvre(t, _rendu());
    await photo(t, 'rendu-effectif');
    if (!nouveau) return;

    // Un remplaçant prend la place d'un titulaire.
    await touche(t, find.byKey(const ValueKey('banc-Hugo')));
    await touche(t, find.byKey(const ValueKey('joueur-Rayan')));
    await photo(t, 'rendu-echange');

    await touche(t, find.text('Ajouter'));
    await photo(t, 'rendu-ajouter');
    await touche(t, find.text('Fermer'));

    await touche(t, find.text('Retirer'));
    await touche(t, find.widgetWithText(NuitBouton, 'Corentin'));
    await photo(t, 'rendu-retirer-question');
    await touche(t, find.text('Retirer').last);

    await touche(t, find.text('Faits du match'));
    await photo(t, 'rendu-faits');
    expect(find.text('Non attribué'), findsNWidgets(2));

    await touche(t, find.text('Non attribué').first);
    await photo(t, 'rendu-buteur');
    await touche(t, find.widgetWithText(NuitTuile, 'Tiago'));
    await touche(t, find.text('Non attribuée').first);
    await photo(t, 'rendu-passe');
    await touche(t, find.text('Aucune passe décisive').last);
    await touche(t, find.text('But de FC Pont-Merlan'));
    await photo(t, 'rendu-origine');
    await touche(t, find.text('Annuler'));

    // Le score baisse : on choisit le but à enlever.
    await touche(t, find.byTooltip(RegExp('^Retirer un but à Étoile')));
    await touche(t, find.text('31’ · Gaël'));
    await photo(t, 'rendu-supprime');
    await touche(t, find.text('Supprimer'));
    expect(find.text('But supprimé.'), findsOneWidget);
    await t.pump(const Duration(seconds: 7));
    await attends(t);

    await touche(t, find.text('Effectif'));
    await touche(t, find.text('Valider le compte rendu'));
    await photo(t, 'rendu-question');
    await touche(t, find.text('Compléter'));
    expect(depot.buts, isNull);
    await photo(t, 'rendu-completer');
    expect(find.text('Non attribué').hitTestable(), findsOneWidget);

    await touche(t, find.text('Valider le compte rendu'));
    await touche(t, find.text('Valider quand même'));
    expect(depot.nous, 2);
    expect(depot.buts, hasLength(3));
    MatchCompositionZone zone(String id) =>
        depot.compo!.entries.firstWhere((e) => e.participantId == id).zone;
    expect(zone('Hugo'), MatchCompositionZone.field);
    expect(zone('Rayan'), MatchCompositionZone.bench);
    expect(zone('Corentin'), isNot(MatchCompositionZone.field));
  });

  photographie('un but se déplace par sa poignée', (t) async {
    await ouvre(t, _rendu(), hauteur: 1700);
    if (!nouveau) return;
    await touche(t, find.text('Faits du match'));
    double y(String nom) => t.getCenter(find.text(nom)).dy;
    final ecart = y('Gaël') - y('Corentin');
    expect(ecart, isPositive);
    final g = await t.startGesture(
      t.getCenter(find.byTooltip('Déplacer ce but').first),
    );
    for (var i = 0; i < 10; i++) {
      await g.moveBy(Offset(0, (ecart + 40) / 10));
      await t.pump(const Duration(milliseconds: 60));
    }
    await photo(t, 'rendu-deplace');
    await g.up();
    await attends(t);
    expect(y('Gaël'), lessThan(y('Corentin')));
  });

  photographie('corriger, trop tard, pas joué, sans but', (t) async {
    await ouvre(t, _rendu(corrige: true), seule: true);
    await photo(t, 'rendu-page');
    expect(find.text('Corriger le compte rendu'), findsOneWidget);
    await ouvre(t, _rendu(corrige: true, ouvert: false), seule: true);
    await photo(t, 'rendu-ferme');
    await ouvre(t, _rendu(joue: false, buts: false), seule: true);
    await photo(t, 'rendu-pasjoue');
    if (!nouveau) return;
    await touche(t, find.text('Faits du match'));
    await photo(t, 'rendu-sansbut');
    await ouvre(
      t,
      _rendu(
        adversaire: 'Association Sportive et Culturelle du '
            'Pont-Merlan-sur-Valbrume',
      ),
    );
    await touche(t, find.text('Faits du match'));
    await photo(t, 'rendu-longs');
  });
}
