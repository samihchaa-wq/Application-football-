import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

SeasonWrapped _wrapped() => SeasonWrapped.fromJson({
      'season_name': '2026',
      'roster_size': 14,
      'matches_played': 12,
      'matches_played_rank': 4,
      'wins': 7,
      'draws': 2,
      'losses': 3,
      'win_pct': 58.33,
      'win_pct_rank': 2,
      'win_pct_pool': 9,
      // Cinq heures et demie : le cas qui fait défiler heures puis minutes.
      'avg_response_hours': 5.5,
      'avg_response_rank': 1,
      'avg_response_pool': 9,
      'goals': 5,
      'goals_rank': 1,
      'motm': 0,
      'motm_rank': 8,
      'clean_matches': 6,
      'clean_matches_rank': 2,
      'versatility': 2,
      'versatility_rank': 1,
      'badge_count': 2,
      'badges': [
        {'code': 'a', 'name': 'Fidèle', 'emoji': '📅'},
        {'code': 'b', 'name': 'Mur', 'emoji': '🧱'},
      ],
      'top_position': 'Milieu',
      'position_shares': [
        {'position': 'Milieu', 'share': 60},
        {'position': 'Milieu défensif', 'share': 40},
      ],
    });

List<Override> _storyOverrides({List<ArmoireBadge> armoire = const []}) => [
      mySeasonWrappedProvider.overrideWith((ref) async => _wrapped()),
      wrappedPlayerNameProvider.overrideWithValue('Samih'),
      wrappedPlayerPhotoProvider.overrideWithValue(null),
      // Sans cette surcharge l'armoire tenterait de joindre la base : l'écran
      // des badges retomberait sur son affichage de secours sans le dire.
      myArmoireProvider.overrideWith(
        (ref) async => Armoire(
          validated: armoire,
          inProgress: const [],
          locked: const [],
        ),
      ),
    ];

/// Les écrans du récap ne doivent jamais déborder, même sur un petit
/// téléphone ou avec un texte très agrandi (l'appli force au moins ×1,1).
void main() {
  const cas = [
    // Le pire cas : très petit téléphone, texte au maximum de l'appli.
    (Size(320, 568), 1.6),
    (Size(360, 640), 1.1),
    (Size(360, 640), 1.3),
    (Size(360, 740), 1.3),
    (Size(390, 844), 1.3),
  ];
  for (final (size, scale) in cas) {
    testWidgets(
      'aucun écran du récap ne déborde à ${size.width.toInt()}×'
      '${size.height.toInt()}, texte ×$scale',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final debordements = <String>[];
        final ancien = FlutterError.onError;
        FlutterError.onError = (details) {
          final message = details.exceptionAsString();
          if (message.contains('overflowed')) {
            debordements.add(message.split('\n').first);
          } else {
            ancien?.call(details);
          }
        };
        addTearDown(() => FlutterError.onError = ancien);

        await tester.pumpWidget(
          ProviderScope(
            overrides: _storyOverrides(),
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  disableAnimations: true,
                  textScaler: TextScaler.linear(scale),
                ),
                child: const SeasonWrappedPage(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        // Onze écrans : on appuie à droite pour passer de l'un à l'autre.
        for (var i = 0; i < 11; i += 1) {
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tapAt(Offset(size.width * .8, size.height * .5));
          await tester.pump();
          await tester.pump();
        }

        FlutterError.onError = ancien;
        expect(debordements, isEmpty);
      },
    );
  }
}
