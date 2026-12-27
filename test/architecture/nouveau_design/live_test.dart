// Le Live, dans le nouveau design : avant le match, pendant, et vu par un joueur.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/match_live/data/match_live_repository.dart';
import 'package:petit_filet/features/match_live/domain/match_live_add_player_options.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_tab.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/upcoming_match_fixture_header.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';

import 'photo_outils.dart';

const _butSansButeur = 'But à la 31\u1D49 minute';
const _systeme = '4-2-1-3';
const _onze = 'GB:Yanis|DG:Margaux|DCG:Samba|DCD:Pierre-Emmanuel|DD:Thomas Ra.|'
    'MDG:Aurélien|MDD:Baptiste|MOC:Tiago|AG:Gaël|BU:Corentin|AD:Rayan';
const _banc = ['Driss', 'Thomas Pe.', 'Nassim', 'Hugo'];

/// Avant les deux changements : la composition publiée, puis tout le groupe.
final _publie =
    _onze.replaceAll('Baptiste', 'Nassim').replaceAll('Rayan', 'Hugo');
const _bancPublie = ['Driss', 'Thomas Pe.', 'Baptiste', 'Rayan'];
const _groupe = [
  'Driss',
  'Thomas Ra.',
  'Thomas Pe.',
  'Pierre-Emmanuel',
  'Margaux',
  'Baptiste',
  'Samba',
  'Aurélien',
  'Tiago',
  'Gaël',
  'Corentin',
  'Rayan',
  'Nassim',
  'Hugo',
  'Yanis',
];

Map<String, dynamic> _joueur(String nom, String zone, int rang, Offset? ou) => {
      'participant_id': nom,
      'season_player_id': 'sp-$nom',
      'display_name': nom,
      'is_goalkeeper': nom == 'Yanis',
      'zone': zone,
      'x': ou?.dx,
      'y': ou?.dy,
      'sort_order': rang,
      'availability_status': 'available',
      'convocation_status': 'convoked',
      'selection_status': zone == 'field' ? 'starter' : 'substitute',
    };

Map<String, dynamic> _compo(String code, String onze, List<String> banc) {
  final places = formationForCode(code).slots;
  return {
    'match_id': 'm',
    'formation_code': code,
    'status': 'published',
    'version': 1,
    'has_unpublished_changes': false,
    'squad_size_exception_approved': false,
    'entries': [
      for (final (i, p) in onze.split('|').where((p) => p != '').indexed)
        _joueur(
          p.split(':')[1],
          'field',
          i,
          places.firstWhere((s) => s.label == p.split(':')[0]).position,
        ),
      for (final (i, n) in banc.indexed) _joueur(n, 'bench', i, null),
    ],
  };
}

Map<String, dynamic> _but(int min, String? de, int nous, int eux,
        {String? passe}) =>
    {
      'id': 'b$min',
      'event_type': de == 'eux' ? 'goal_them' : 'goal_us',
      'minute': min,
      'half': 1,
      if (de != 'eux') 'scorer_participant_id': de,
      if (de != 'eux') 'scorer_name': de,
      'assist_participant_id': passe,
      'assist_name': passe,
      'score_as_grinta_after': nous,
      'score_adverse_after': eux,
      'created_at': '2027-01-03T09:${min + 10}:00Z',
    };

Map<String, dynamic> _change(String id, String entre, String sort) => {
      'id': id,
      'event_type': 'substitution',
      'minute': 24,
      'half': 1,
      'player_in_participant_id': entre,
      'player_in_name': entre,
      'player_out_participant_id': sort,
      'player_out_name': sort,
      'created_at': '2027-01-03T09:34:00Z',
    };

class _Depot implements MatchLiveRepository {
  _Depot(this.etat, {this.moi = false, this.autre = false});

  String etat;
  bool moi;
  bool autre;
  bool vide = false;
  int nous = 2;
  int temps = 33 * 60 + 12;
  String? buteur;
  String systeme = _systeme;
  String onze = _onze;
  List<String> banc = _banc;
  Map<String, int> fois = const {
    'Driss': 1,
    'Thomas Pe.': 1,
    'Baptiste': 1,
    'Rayan': 1,
    'Nassim': 1,
    'Hugo': 1,
  };
  List<Map<String, dynamic>>? faits;
  final recu = <String>[];

  /// Ce que le serveur met à répondre.
  Completer<void>? attente;

  MatchLiveStateBundle get _tout => MatchLiveStateBundle.fromRpc({
        'match_id': 'm',
        'session_exists': true,
        'state': etat,
        'planned_duration_minutes': 90,
        'half': etat == 'finished' ? 2 : 1,
        'elapsed_seconds': etat == 'not_started' ? 0 : temps,
        'score_as_grinta': etat == 'not_started' ? 0 : nous,
        'score_adverse': etat == 'not_started' ? 0 : 1,
        'exported': false,
        'lineup_revision': 3,
        'pilot_active': moi || autre,
        'pilot_is_me': moi,
        'pilot_first_name': autre ? 'Franck' : null,
        'events': vide || etat == 'not_started'
            ? const []
            : faits ??
                [
                  _but(8, 'Corentin', 1, 0, passe: 'Tiago'),
                  _but(19, 'eux', 1, 1),
                  _change('c1', 'Rayan', 'Hugo'),
                  _change('c2', 'Baptiste', 'Nassim'),
                  _but(31, buteur, 2, 1),
                ],
        'substitute_counts': etat == 'not_started' ? const {} : fois,
        'lineup': _compo(systeme, onze, banc),
      });

  @override
  Future<MatchLiveStateBundle> fetchLiveState(String matchId) async => _tout;

  @override
  Future<MatchLiveStateBundle> claimPilot({
    required String matchId,
    int? plannedDurationMinutes,
  }) async {
    moi = true;
    return _tout;
  }

  @override
  Stream<void> watchChanges(String matchId) => const Stream<void>.empty();

  @override
  dynamic noSuchMethod(Invocation i) {
    if (i.memberName == #fetchAddPlayerOptions) {
      return Future.value(
        MatchLiveAddPlayerOptions.fromRpc({
          'match_id': 'm',
          'session_state': etat,
          'roster': [
            for (final n in ['Moussa', 'Élodie', 'Quentin'])
              {
                'kind': 'roster',
                'season_player_id': 'sp-$n',
                'display_name': n,
                'is_goalkeeper': false,
              },
          ],
          'guests': const [],
        }),
      );
    }
    recu.add(i.memberName.toString().split('"')[1]);
    return Future<MatchLiveStateBundle>(() async {
      await attente?.future;
      return _tout;
    });
  }
}

void main() {
  Future<void> ouvre(
    WidgetTester t,
    _Depot depot, {
    bool coach = true,
    bool admin = false,
    double hauteur = 1200,
    String adversaire = 'FC Pont-Merlan',
    List<Override> reglages = const [],
  }) async {
    telephone(t, hauteur);
    const onglet = MatchLiveTab(matchId: 'm');
    await t.pumpWidget(
      appli(
        nouveau
            ? const FicheNuit(enfants: [onglet])
            : const SingleChildScrollView(child: onglet),
        onglet: 1,
        reglages: [
          matchLiveRepositoryProvider.overrideWithValue(depot),
          isMatchCoachOrAdminProvider
              .overrideWith((ref, _) async => coach || admin),
          isMatchLiveCoachProvider.overrideWith((ref, _) async => coach),
          upcomingMatchFixtureProvider.overrideWith(
            (ref, _) async => UpcomingMatchFixtureData(
              status: 'scheduled',
              location: 'domicile',
              opponentName: adversaire,
            ),
          ),
          ...reglages,
        ],
      ),
    );
    await attends(t);
    final pilote = find.text('Piloter le Live');
    if (coach && !depot.autre && pilote.evaluate().isNotEmpty) {
      await photo(t, 'live-personne');
      await t.tap(pilote);
      await attends(t);
    }
  }

  Future<void> touche(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(f);
    await attends(t);
  }

  Finder joueur(String id) => find.byKey(ValueKey('joueur-$id'));
  Finder banc(String id) => find.byKey(ValueKey('banc-$id'));

  // Les mesures de la maquette ne valent qu'à la taille normale du texte.
  photographie('avant le match, le coach place ses joueurs', (t) async {
    await ouvre(
      t,
      _Depot('not_started')
        ..onze = ''
        ..banc = _groupe,
    );
    await photo(t, 'live-placer');
    if (!nouveau) return;
    expect(find.text('0 titulaire sur 11'), findsOneWidget);
    if (mesures(t)) {
      // Les mesures de la maquette.
      expect(t.getSize(find.byType(CaseSystemeNuit)).height, 67);
      final demarre =
          t.getRect(find.widgetWithText(NuitBouton, 'Démarrer le match'));
      expect(demarre.right, t.getSize(find.byType(MatchLiveTab)).width - 20);
      expect(demarre.width, closeTo(155.7, .6));
      expect(t.getTopLeft(find.text('0 titulaire sur 11')).dx, 24);
    }
    await touche(t, find.text('Retirer'));
    feuille(t, 575);
    await photo(t, 'live-retirer');
    await touche(t, croix);

    final depot = _Depot('not_started');
    await ouvre(t, depot);
    await photo(t, 'live-placer-onze');
    expect(find.text('11 titulaires sur 11'), findsOneWidget);
    expect(find.text('Démarrer le match').hitTestable(), findsOneWidget);

    await touche(t, find.bySemanticsLabel('Système : $_systeme'));
    feuille(t, 830);
    await photo(t, 'live-systeme');
    await t.tap(find.text('4-3-3 offensif').hitTestable().first,
        warnIfMissed: false);
    await attends(t);

    await touche(t, banc('Hugo'));
    await photo(t, 'live-placer-choisi');
    await touche(t, joueur('Rayan'));
    expect(depot.recu.where((r) => r != 'updateFormation'), isNotEmpty);

    await touche(t, find.text('Ajouter'));
    feuille(t, 399);
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(PlayerAvatar),
      ),
      findsNothing,
    );
    await photo(t, 'live-ajouter');
    // Personne de choisi : un mot le dit, au-dessus du bouton.
    await touche(t, find.text('Ajouter au banc'));
    final mot = find.text('Sélectionne au moins un joueur de l’effectif.');
    expect(mot, findsOneWidget);
    expect(
      t.getRect(mot).bottom,
      lessThan(
        t.getRect(find.widgetWithText(NuitBouton, 'Ajouter au banc')).top,
      ),
    );
    await t.pump(const Duration(seconds: 7));
    await attends(t);
    await touche(t, find.text('Quentin'));
    await photo(t, 'live-ajouter-un');
    await touche(t, find.text('Invité'));
    feuille(t, 485);
    await photo(t, 'live-ajouter-invite');
    await touche(t, croix);

    await touche(t, find.text('Retirer'));
    await touche(t, find.widgetWithText(NuitChoixLong, 'Driss'));
    await photo(t, 'live-retirer-question');
  });

  photographie('les messages avant le match', (t) async {
    await ouvre(
      t,
      _Depot('not_started')
        ..onze = ''
        ..banc = _groupe,
      coach: false,
      admin: true,
    );
    await photo(t, 'live-sanscoach');
    expect(find.text('Tu ne peux pas lancer le Live'), findsOneWidget);
    await ouvre(
      t,
      _Depot('not_started')
        ..onze = _publie
        ..banc = _bancPublie,
      coach: false,
    );
    await photo(t, 'live-avantj');
    await ouvre(t, _Depot('running', autre: true)..buteur = 'Gaël');
    await photo(t, 'live-autre');
    expect(find.text('Prendre la main'), findsOneWidget);
    await ouvre(t, _Depot('finished'), coach: false);
    await photo(t, 'live-fini');
  });

  photographie('pendant le match, le coach pilote', (t) async {
    final depot = _Depot('running', moi: true);
    await ouvre(t, depot);
    await photo(t, 'live-encours');
    if (!nouveau) return;
    if (mesures(t)) {
      Size bouton(String mot) =>
          t.getSize(find.widgetWithText(NuitBouton, mot));
      expect(bouton('Choisir').height, 46);
      expect(bouton('Ajouter').height, 44);
      expect(bouton('Retirer').height, 44);
      expect(t.getSize(find.byType(RondNuit).first).height, 64);
      expect(find.text('$_butSansButeur · buteur à désigner'), findsOneWidget);
      // Quatre points entre un prénom et ses minutes.
      final nom = t.getRect(find.byKey(const ValueKey('nom-Gaël')));
      expect(nom.width, closeTo(22.4 + 4 + 15.5 + 12, .6));
    } else {
      // Sur deux lignes, le point qui les sépare disparaît.
      expect(find.text('$_butSansButeur\nbuteur à désigner'), findsOneWidget);
    }

    await touche(t, find.bySemanticsLabel(RegExp('^Ajouter un but à Étoile')));
    expect(depot.recu, contains('adjustScore'));

    // Un but sans buteur.
    await touche(t, find.text('Choisir'));
    // Ici, un mot à la place de la croix.
    expect(croix, findsNothing);
    if (mesures(t)) {
      expect(t.getSize(find.byType(BottomSheet)).height, 424);
      expect(
        t.getCenter(find.text('Annuler')).dy,
        t.getCenter(find.textContaining('Qui a marqué')).dy,
      );
    }
    await photo(t, 'live-buteur');
    // Dans la foulée, la passe : « Aucune » n'a pas d'icône ici.
    await touche(t, find.widgetWithText(NuitChoixLong, 'Gaël'));
    final aucune = find.widgetWithText(NuitChoixLong, 'Aucune passe décisive');
    await photo(t, 'live-passeur');
    expect(aucune, findsOneWidget);
    expect(
      find.descendant(of: aucune, matching: find.byType(Icon)),
      findsNothing,
    );
    await touche(t, find.text('Annuler'));

    await touche(t, find.text('Journal'));
    feuille(t, 380);
    await photo(t, 'live-journal');
    await touche(t, find.byTooltip('Corriger').first);
    // Elle prend la place du journal.
    expect(find.text('Journal du match'), findsNothing);
    feuille(t, 192);
    await photo(t, 'live-corriger');
    // La question se suffit : pas de phrase en plus.
    await touche(t, find.text('Retirer').last);
    await photo(t, 'live-oter-question');
    question(t, 138);
    await touche(t, find.text('Annuler'));
    if (croix.evaluate().isNotEmpty) await touche(t, croix.last);

    await touche(t, find.text(_systeme));
    await photo(t, 'live-dispositif');
    await touche(t, croix);
    await touche(t, find.text('Retirer'));
    await photo(t, 'live-retirer-banc');
    await touche(t, croix);

    // Un changement se prépare, puis se valide en bas de l'écran.
    depot
      ..recu.clear()
      ..buteur = 'Gaël';
    await ouvre(t, depot);
    expect(find.text('Choisir'), findsNothing);
    await touche(t, banc('Driss'));
    await photo(t, 'live-choisi');
    await touche(t, joueur('Gaël'));
    await photo(t, 'live-change');
    expect(depot.recu, isEmpty);
    expect(find.text('Changement en attente').hitTestable(), findsOneWidget);
    await touche(t, joueur('Driss'));
    expect(
      find.text('Ce joueur fait déjà partie des changements en attente.'),
      findsOneWidget,
    );
    await t.pump(const Duration(seconds: 7));
    await touche(t, banc('Hugo'));
    await touche(t, joueur('Tiago'));
    expect(find.text('2 changements en attente'), findsOneWidget);
    await photo(t, 'live-changes');
    await touche(t, find.byTooltip('Annuler ce changement').last);
    expect(find.text('Changement en attente'), findsOneWidget);
    await touche(t, find.text('Valider'));
    expect(find.text('Changement en attente'), findsNothing);
    expect(depot.recu, isNotEmpty);

    await touche(t, find.text('Plus'));
    feuille(t, 163);
    await photo(t, 'live-plus');
    await touche(t, find.text('Remise à 0'));
    await photo(t, 'live-plus-question');
    await touche(t, find.text('Annuler'));
    await touche(t, find.text('Fin'));
    await photo(t, 'live-fin');
  });

  photographie('mi-temps, prénoms seuls, joueurs longs', (t) async {
    await ouvre(
      t,
      _Depot('halftime', moi: true)
        ..temps = 2700
        ..buteur = 'Gaël',
    );
    await photo(t, 'live-mitemps');

    ClubRules.set({'live_names_only': 1, 'live_show_playing_time': 1});
    await ouvre(t, _Depot('running', moi: true)..buteur = 'Gaël');
    await photo(t, 'live-noms');
    if (nouveau) {
      await touche(t, banc('Driss'));
      await touche(t, joueur('Gaël'));
      await photo(t, 'live-noms-change');
    }

    ClubRules.reset();
    ClubIdentity.set(
      name: 'Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes',
      shortName: 'ESV',
    );
    await ouvre(
      t,
      _Depot('running', moi: true)
        ..systeme = '4-5-1'
        ..onze = 'GB:Yanis|DG:Maximilien|DCG:Jean-Christophe|'
            'DCD:Pierre-Emmanuel|DD:Barthélemy|MG:Marie-Antoinette|'
            'MCG:Alexandre|MC:Christopher|MCD:Abdoulaye|MD:Guillaume|'
            'BU:Constantin'
        ..banc = ['Anne-Charlotte', 'Thomas Ra.', 'Emmanuelle', 'Jean-Baptiste']
        ..fois = {
          for (final n in [
            'Anne-Charlotte',
            'Thomas Ra.',
            'Emmanuelle',
            'Jean-Baptiste',
            'Alexandre',
            'Abdoulaye',
          ])
            n: 1,
        }
        ..faits = [
          _but(8, 'Constantin', 1, 0, passe: 'Marie-Antoinette'),
          _but(19, 'eux', 1, 1),
          _change('c1', 'Alexandre', 'Emmanuelle'),
          _change('c2', 'Abdoulaye', 'Jean-Baptiste'),
          _but(31, 'Pierre-Emmanuel', 2, 1),
        ],
      adversaire: 'Association Sportive et Culturelle du '
          'Pont-Merlan-sur-Valbrume',
    );
    await photo(t, 'live-longs');
  });

  photographie('vu par un joueur', (t) async {
    await ouvre(
      t,
      _Depot('running', autre: true)..buteur = 'Gaël',
      coach: false,
    );
    await photo(t, 'live-joueur');
    expect(find.text('Fin'), findsNothing);
    expect(find.text('Faits du match'), findsOneWidget);
  });

  photographie('plus de réseau : les saisies attendent', (t) async {
    await ouvre(
      t,
      _Depot('running', moi: true)..buteur = 'Gaël',
      reglages: [
        matchLiveConnectionLostSinceProvider.overrideWith(
          (ref, _) => DateTime.now().subtract(const Duration(seconds: 15)),
        ),
        matchLivePendingScoreCountProvider.overrideWith((ref, _) => 2),
      ],
    );
    await photo(t, 'live-reseau');
    // Chaque phrase commence sa ligne.
    expect(
      find.textContaining(
        RegExp(
          'Pas de réseau : tu restes pilote encore \\d+\u00A0s.'
          '${nouveau ? r'\n' : ' '}'
          '2 saisies gardées, envoyées au retour du réseau.',
        ),
      ),
      findsOneWidget,
    );
  });

  photographie('un long banc : le terrain reste à l’écran', (t) async {
    if (!nouveau) return;
    final depot = _Depot('running', moi: true)
      ..banc = [for (var i = 1; i <= 14; i++) 'Remplaçant $i']
      ..fois = const {}
      ..vide = true;
    await ouvre(t, depot, hauteur: 700);
    // Texte très agrandi : le banc est sous le terrain, rien à suivre.
    if (t.getTopLeft(banc('Remplaçant 1')).dy >
        t.getBottomLeft(joueur('Yanis')).dy) {
      return;
    }
    await touche(t, banc('Remplaçant 14'));
    await photo(t, 'live-long-banc');
    expect(joueur('Corentin').hitTestable(), findsOneWidget);
    await t.tap(joueur('Corentin'));
    await attends(t);
    expect(find.text('Changement en attente'), findsOneWidget);
  });
}
