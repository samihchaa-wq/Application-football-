import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/core/widgets/kit_portrait.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';

const _base = 'https://exemple.test';
const _defaut =
    '$_base/storage/v1/object/public/profile-photos/leo/avatar_1.png';

void main() {
  tearDown(() {
    KitPhotos.reset();
    ClubKits.reset();
  });

  const photos = {
    'leo': {'orange': 'leo/avatar_other_2.jpg'},
    'season/fiche': {'orange': 'season/fiche/avatar_other_3.jpg'},
  };

  test('chaque joueur a la photo du maillot porté, sinon la sienne', () {
    KitPhotos.setFromJson({'mode': 'per_kit', 'photos': photos});
    String? vers(String? photo, JerseyOption? slot) =>
        KitPhotos.resolve(photo, slot: slot);

    expect(vers('leo/avatar_1.png', JerseyOption.orange),
        'leo/avatar_other_2.jpg');
    expect(vers(_defaut, JerseyOption.orange), 'leo/avatar_other_2.jpg');
    expect(vers('season/fiche/avatar_1.png', JerseyOption.orange),
        'season/fiche/avatar_other_3.jpg');
    // Pas de photo pour ce maillot, hors match, autre joueur, invité.
    expect(vers('leo/avatar_1.png', JerseyOption.blue), 'leo/avatar_1.png');
    expect(vers('leo/avatar_1.png', null), 'leo/avatar_1.png');
    expect(vers('max/avatar_1.png', JerseyOption.orange), 'max/avatar_1.png');
    expect(vers('guest/x/a.png', JerseyOption.orange), 'guest/x/a.png');
    expect(vers(null, JerseyOption.orange), isNull);
  });

  test('les deux autres choix ignorent les photos par maillot', () {
    for (final mode in ['single', 'drawn_kit', 'inconnu', null]) {
      KitPhotos.setFromJson({'mode': mode, 'photos': photos});
      expect(
        KitPhotos.resolve('leo/avatar_1.png', slot: JerseyOption.orange),
        'leo/avatar_1.png',
      );
    }
    expect(KitPhotos.mode, ClubPhotoMode.single);
  });

  testWidgets('le maillot dessiné ne se met que si le club l’a choisi',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: CompositionKitScope(
        kit: ClubKits.all.first,
        child: const PlayerAvatar(photoUrl: '$_base/avatar_player_1.png'),
      ),
    ));
    Widget rendu() => tester.widget<Image>(find.byType(Image)).frameBuilder!(
        tester.element(find.byType(PlayerAvatar)), const SizedBox(), 0, false);

    expect(rendu(), isNot(isA<KitPortrait>()));
    KitPhotos.setFromJson({'mode': 'drawn_kit'});
    await tester.pump();
    expect(rendu(), isA<KitPortrait>());
  });
}
