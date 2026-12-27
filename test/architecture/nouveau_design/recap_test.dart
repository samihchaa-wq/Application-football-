// Le bilan de l'année et la cérémonie du Ballon d'or : les cas particuliers, le
// vote et les résultats, avec les données de la maquette.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/wrapped_music.dart';
import 'package:petit_filet/features/season_wrapped/presentation/ceremony_page.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_page.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_slides.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'photo_outils.dart';

class _Musique implements WrappedMusic {
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}

class _Urne implements CeremonyRepository {
  bool panne = false;
  final voix = <String, String>{};
  @override
  Future<void> vote(String categorie, String joueur) async {
    if (panne) throw StateError('hors ligne');
    voix[categorie] = joueur;
  }

  @override
  Future<bool> claimBadge(String categorie) async => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Les emojis, que l'essai n'affiche pas tout seul.
Widget _e(Widget page) => DefaultTextStyle.merge(
      style: const TextStyle(fontFamilyFallback: ['Emoji']),
      child: page,
    );

const _vide = Armoire(validated: [], inProgress: [], locked: []);

const _gens = {
  'co': 'Corentin',
  'hu': 'Hugo',
  'ka': 'Karim',
  'ga': 'Gaël',
  'pe': 'Pierre-Emmanuel',
  'ya': 'Yanis',
  'ma': 'Margaux',
  'th': 'Théo',
};
Map<String, dynamic> _g(String id) =>
    {'id': id, 'name': _gens[id], 'me': id == 'ka'};
Map<String, dynamic> _p(String id, int v, int r) =>
    {..._g(id), 'votes': v, 'rank': r};

CeremonyState _etat({
  bool peut = true,
  String phase = 'voting',
  bool personne = false,
}) =>
    CeremonyState.fromJson({
      'enabled': true,
      'year': 2027,
      'phase': phase,
      'closes_at': '2028-01-07T19:00:00+00:00',
      'can_vote': peut,
      'voters': 11,
      'electorate': 19,
      'categories': [
        for (final (k, l, h, g) in [
          (
            'gardien',
            'Meilleur gardien',
            'Celui qui a sauvé le plus de points.',
            ['ya', 'hu'],
          ),
          (
            'espoir',
            'Révélation de l’année',
            'La bonne surprise de l’année.',
            ['th', 'ma', 'ga'],
          ),
          (
            'ballon',
            'Ballon d’or',
            'Le meilleur joueur de l’année.',
            ['co', 'hu', 'ka', 'ga', 'pe'],
          ),
        ])
          {
            'key': k,
            'label': l,
            'hint': h,
            'kind': k == 'gardien' ? 'gardien' : 'general',
            'candidates': personne ? const [] : g.map(_g).toList(),
          },
      ],
    });

Map<String, dynamic> _trophee(
  String cle,
  String nom,
  List<Map<String, dynamic>> podium,
) =>
    {
      'key': cle,
      'label': nom,
      if (cle == 'gardien') 'kind': 'gardien',
      'badge': {'name': nom, 'color': '#14161C'},
      'podium': podium,
    };

final _resultats = CeremonyResults.fromJson({
  'available': true,
  'year': 2027,
  'voters': 16,
  'results': [
    _trophee('gardien', 'Meilleur gardien', [_p('ya', 12, 1), _p('hu', 4, 2)]),
    _trophee('espoir', 'Révélation de l’année',
        [_p('th', 6, 1), _p('ma', 6, 1), _p('ga', 4, 3)]),
    _trophee('ballon', 'Ballon d’or',
        [_p('ka', 9, 1), _p('co', 5, 2), _p('ga', 2, 3)]),
  ],
});

void main() {
  setUp(() =>
      SharedPreferences.setMockInitialValues({'wrapped_music_muted': true}));

  Future<void> bilan(
    WidgetTester t, {
    Future<SeasonWrapped?> Function()? annee,
    bool apercu = false,
  }) async {
    await t.pumpWidget(appli(
      _e(SeasonWrappedPage(preview: apercu)),
      reglages: [
        mySeasonWrappedProvider.overrideWith((ref) => annee!()),
        seasonWrappedStateProvider.overrideWith(
          (ref) async => const SeasonWrappedState.unavailable(),
        ),
        wrappedMusicProvider.overrideWithValue(_Musique()),
        wrappedPlayerNameProvider.overrideWithValue('Karim'),
        wrappedPlayerPhotoProvider.overrideWithValue(null),
        myArmoireProvider.overrideWith((ref) async => _vide),
      ],
    ));
    await attends(t, 30);
  }

  photographie('bilan, avant qu’il existe', (t) async {
    telephone(t);
    final jamais = Completer<SeasonWrapped?>();
    await bilan(t, annee: () => jamais.future);
    expect(find.text('Préparation de ton bilan'), findsOneWidget);
    await photo(t, 'attente');
    await bilan(t, annee: () async => null);
    expect(find.text('Pas encore de bilan'), findsOneWidget);
    await photo(t, 'pas-encore');
  });

  photographie('bilan, sans un but', (t) async {
    telephone(t);
    final b = demoSeasonWrapped('2027', overrides: {
      'goals': 0,
      'goals_rank': null,
      'goals_before': 0,
    });
    await bilan(t, annee: () async => b);
    final plan = wrappedSlidePlan(b, ClubRules.wrappedStatsMask);
    for (final k in plan) {
      if (k.name == 'goals') break;
      await t.tapAt(const Offset(300, 420));
      await attends(t, 30);
    }
    expect(find.textContaining('Toujours à la recherche'), findsOneWidget);
    await photo(t, 'sans-but');
  });

  photographie('bilan, l’aperçu du responsable', (t) async {
    telephone(t);
    await bilan(t, annee: () async => null, apercu: true);
    await t.tapAt(const Offset(300, 420));
    await attends(t, 30);
    expect(find.text('Aperçu, chiffres d’exemple'), findsOneWidget);
    await photo(t, 'apercu');
  });

  Future<void> ceremonie(WidgetTester t, CeremonyState etat, _Urne urne) async {
    await t.pumpWidget(appli(
      _e(const SeasonCeremonyPage()),
      reglages: [
        ceremonyStateProvider.overrideWith((ref) async => etat),
        ceremonyResultsProvider.overrideWith((ref) async => _resultats),
        ceremonyRepositoryProvider.overrideWithValue(urne),
        myArmoireProvider.overrideWith((ref) async => _vide),
      ],
    ));
    await attends(t);
  }

  Future<void> touche(WidgetTester t, String texte) async {
    await t.ensureVisible(find.text(texte));
    await t.pump();
    await t.tap(find.text(texte));
    await attends(t);
  }

  photographie('cérémonie, le vote', (t) async {
    telephone(t);
    final urne = _Urne();
    await ceremonie(t, _etat(), urne);
    await touche(t, 'Voter');
    await touche(t, 'Passer cette catégorie');
    await touche(t, 'Théo');
    await touche(t, 'Valider');
    await photo(t, 'vote');
    await touche(t, 'Corentin');
    await photo(t, 'vote-choisi');
    urne.panne = true;
    await touche(t, 'Valider');
    expect(find.textContaining('pas pu être enregistré'), findsOneWidget);
    await photo(t, 'vote-echec');
    urne.panne = false;
    await touche(t, 'Valider');
    expect(urne.voix, {'espoir': 'th', 'ballon': 'co'});
    await photo(t, 'vote-fini');
  });

  photographie('cérémonie, sans vote', (t) async {
    telephone(t);
    await ceremonie(t, _etat(personne: true), _Urne());
    await touche(t, 'Voter');
    expect(find.text('Aucun candidat dans cette catégorie.'), findsOneWidget);
    await photo(t, 'vote-vide');
    await ceremonie(t, _etat(peut: false), _Urne());
    expect(find.text('Voter'), findsNothing);
    await photo(t, 'vote-reserve');
    await ceremonie(t, const CeremonyState.off(), _Urne());
    await photo(t, 'aucune');
  });

  photographie('cérémonie, les résultats', (t) async {
    telephone(t);
    await ceremonie(t, _etat(phase: 'closed'), _Urne());
    await touche(t, 'Commencer');
    for (final nom in ['gardien', 'egalite', 'gagne']) {
      await touche(t, 'Dévoiler');
      await photo(t, nom);
      if (nom != 'gagne') await touche(t, 'Catégorie suivante');
    }
    expect(find.text('Badge obtenu !'), findsOneWidget);
    expect(find.text('Terminer'), findsOneWidget);
  });
}
