// Le compte rendu d'un match, dans le nouveau design.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_identity.dart';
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
    'MDG:Aurélien|MDD:Nassim|MOC:Tiago|AG:Gaël|BU:Corentin|AD:Hugo';
const _banc = ['Driss', 'Thomas Pe.', 'Baptiste', 'Rayan'];

/// Un but de la maquette. [passe] : « » pour aucune, rien si on ne sait pas.
Map<String, dynamic> _but(
  int minute, {
  String? de,
  String? passe,
  bool eux = false,
  bool csc = false,
}) =>
    {
      'id': 'b$minute',
      'minute': minute,
      'team_side': eux ? 'opponent' : 'as_grinta',
      'is_own_goal': csc,
      'scorer_participant_id': de,
      'scorer_name': de,
      'assist_participant_id': passe == '' ? null : passe,
      'assist_name': passe == '' ? null : passe,
      'assist_kind': switch (passe) {
        null => 'unknown',
        '' => 'none',
        _ => 'player',
      },
      'source': 'live',
    };

final _huit = _but(8, de: 'Corentin', passe: 'Tiago');
final _contre = _but(19, eux: true);
final _gael = _but(31, de: 'Gaël', passe: '');

MatchSportReport _rendu({
  bool corrige = false,
  bool ouvert = true,
  bool joue = true,
  List<Map<String, dynamic>>? buts,
  String adversaire = 'FC Pont-Merlan',
  String systeme = '4-2-1-3',
  String onze = _onze,
  List<String> banc = _banc,
}) {
  final places = formationForCode(systeme).slots;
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
  buts ??= [
    _huit,
    _contre,
    _gael,
    corrige ? _but(74, de: 'Rayan', passe: 'Corentin') : _but(74),
  ];
  final contre = buts.where((b) => b['team_side'] == 'opponent').length;
  final pour = buts.length - contre;
  return MatchSportReport.fromRpc({
    'match_id': 'm',
    'opponent_name': adversaire,
    'is_home': true,
    'kickoff_at': DateTime.now()
        .add(Duration(days: joue ? -1 : 2))
        .toUtc()
        .toIso8601String(),
    'score_own': pour,
    'score_as_grinta': pour,
    'score_adverse': contre,
    'version': corrige ? 1 : 0,
    'is_correction': corrige,
    'is_editable': ouvert,
    'live_finished': joue,
    'lineup': {
      'match_id': 'm',
      'formation_code': systeme,
      'status': 'published',
      'version': 1,
      'entries': [
        for (final (i, p) in onze.split('|').indexed)
          joueur(
            p.split(':')[1],
            'field',
            i,
            places.firstWhere((s) => s.label == p.split(':')[0]).position,
          ),
        for (final (i, n) in banc.indexed) joueur(n, 'bench', i, null),
      ],
    },
    'goal_actions': buts,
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

    await touche(t, find.text('Ajouter'));
    await photo(t, 'rendu-ajouter');
    feuille(t, 312);
    await touche(t, croix);

    await touche(t, find.text('Retirer'));
    await photo(t, 'rendu-retirer');
    feuille(t, 602);
    await touche(t, find.widgetWithText(NuitChoixLong, 'Corentin'));
    await photo(t, 'rendu-retirer-question');
    question(t, 209);
    await touche(t, find.text('Annuler'));

    await touche(t, find.text('Valider le compte rendu'));
    await photo(t, 'rendu-question');
    question(t, 326);
    await touche(t, find.text('Compléter'));
    expect(depot.buts, isNull);
    await photo(t, 'rendu-completer');
    expect(find.text('Non attribué').hitTestable(), findsOneWidget);
  });

  photographie('les faits du match, juste après', (t) async {
    if (!nouveau) return;
    await ouvre(t, _rendu());
    await touche(t, find.text('Faits du match'));
    await photo(t, 'rendu-faits');

    await touche(t, find.text('Non attribué'));
    await photo(t, 'rendu-buteur');
    feuille(t, 485, annule: true);
    await touche(t, find.text('Annuler'));
    await touche(t, find.text('Tiago'));
    await photo(t, 'rendu-passe');
    feuille(t, 482, annule: true);
    await touche(t, find.text('Annuler'));
    await touche(t, find.text('But de FC Pont-Merlan'));
    await photo(t, 'rendu-origine');
    feuille(t, 195, annule: true);
    await touche(t, find.text('Annuler'));
    await touche(t, find.byTooltip(RegExp('^Retirer un but à Étoile')));
    await photo(t, 'rendu-supprime');
    question(t, 298);
  });

  photographie('saisir, compléter, valider', (t) async {
    if (!nouveau) return;
    final depot = await ouvre(t, _rendu());
    // Un remplaçant prend la place d'un titulaire.
    await touche(t, find.byKey(const ValueKey('banc-Rayan')));
    await touche(t, find.byKey(const ValueKey('joueur-Hugo')));
    await photo(t, 'rendu-echange');

    // Celui qu'on retire laisse son but sans buteur.
    await touche(t, find.text('Retirer'));
    await touche(t, find.widgetWithText(NuitChoixLong, 'Corentin'));
    await touche(t, find.text('Retirer').last);
    await touche(t, find.text('Ajouter'));
    expect(find.text('Retirés du compte rendu'), findsOneWidget);
    await photo(t, 'rendu-ajouter-retire');
    await touche(t, croix);
    await touche(t, find.text('Faits du match'));
    expect(find.text('Non attribué'), findsNWidgets(2));

    await touche(t, find.text('Non attribué').first);
    await touche(t, find.widgetWithText(NuitChoixLong, 'Tiago'));
    await touche(t, find.text('Non attribuée').first);
    // Personne ne se fait de passe à soi-même.
    expect(find.widgetWithText(NuitChoixLong, 'Tiago'), findsNothing);
    await touche(t, find.text('Aucune passe décisive').last);
    await touche(t, find.text('But de FC Pont-Merlan'));
    await touche(t, find.text('Un de nos joueurs a marqué contre son camp.'));
    expect(find.textContaining('CSC Étoile Sportive'), findsOneWidget);

    // Le score baisse : on choisit le but à enlever.
    await touche(t, find.byTooltip(RegExp('^Retirer un but à Étoile')));
    await touche(t, find.text('31’ · Gaël'));
    await touche(t, find.text('Supprimer'));
    expect(find.text('But supprimé.'), findsOneWidget);
    await t.pump(const Duration(seconds: 7));
    await attends(t);

    await touche(t, find.text('Valider le compte rendu'));
    await touche(t, find.text('Valider quand même'));
    expect(depot.nous, 2);
    expect(depot.buts, hasLength(3));
    MatchCompositionZone zone(String id) =>
        depot.compo!.entries.firstWhere((e) => e.participantId == id).zone;
    expect(zone('Rayan'), MatchCompositionZone.field);
    expect(zone('Hugo'), MatchCompositionZone.bench);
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
    await ouvre(t, _rendu(joue: false, buts: const []), seule: true);
    await photo(t, 'rendu-pasjoue');
    if (!nouveau) return;
    await ouvre(t, _rendu(buts: const []));
    await touche(t, find.text('Faits du match'));
    await photo(t, 'rendu-sansbut');
    ClubIdentity.set(
      name: 'Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes',
      shortName: 'Valbrume',
    );
    await ouvre(
      t,
      _rendu(
        adversaire: 'Association Sportive et Culturelle du '
            'Pont-Merlan-sur-Valbrume',
        systeme: '4-5-1',
        onze: 'GB:Yanis|DG:Maximilien|DCG:Jean-Christophe|'
            'DCD:Pierre-Emmanuel|DD:Barthélemy|MG:Marie-Antoinette|'
            'MCG:Alexandre|MC:Christopher|MCD:Abdoulaye|MD:Guillaume|'
            'BU:Constantin',
        banc: const [
          'Anne-Charlotte',
          'Thomas Ra.',
          'Emmanuelle',
          'Jean-Baptiste',
        ],
        buts: [
          _but(8, de: 'Jean-Christophe', passe: 'Marie-Antoinette'),
          _but(19, eux: true, csc: true),
          _but(31, de: 'Pierre-Emmanuel', passe: ''),
          _but(74),
        ],
      ),
    );
    await touche(t, find.text('Faits du match'));
    await photo(t, 'rendu-longs');
  });
}
