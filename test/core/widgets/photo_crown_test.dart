import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _motm = MatchCompositionEntry(
  participantId: 'p1',
  seasonPlayerId: 's1',
  displayName: 'Alban',
  isGoalkeeper: false,
  zone: MatchCompositionZone.field,
  sortOrder: 0,
  availabilityStatus: 'available',
  convocationStatus: 'not_applicable',
  selectionStatus: 'selected',
  isMotm: true,
);

/// Place de la couronne par rapport à la photo, en fractions de son côté.
typedef _CrownPlacement = ({double top, double width, double centerShift});

_CrownPlacement _placement(Rect crown, Rect photo) => (
      top: (crown.top - photo.top) / photo.width,
      width: crown.width / photo.width,
      centerShift: (crown.center.dx - photo.center.dx) / photo.width,
    );

Future<_CrownPlacement> _pitchCrown(
  WidgetTester tester, {
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const Scaffold(
        body: Center(child: CompositionPlayerTile(entry: _motm)),
      ),
    ),
  );
  return _placement(
    tester.getRect(find.descendant(
      of: find.byType(CompositionPlayerTile),
      matching: find.text('👑'),
    )),
    tester.getRect(find.descendant(
      of: find.byType(CompositionPlayerTile),
      matching: find.byType(PlayerAvatar),
    )),
  );
}

void main() {
  testWidgets(
    'la couronne du terrain ne grandit pas avec la taille du texte',
    (tester) async {
      final normal = await _pitchCrown(tester, textScale: 1.1);
      final large = await _pitchCrown(tester, textScale: 1.6);

      expect(large, normal);
    },
  );
}
