import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_slides.dart';

Future<void> _show(WidgetTester tester, Widget slide) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(home: Scaffold(body: slide)),
    ),
  );
  await tester.pump(const Duration(seconds: 3));
}

List<Widget> _slides(Map<String, dynamic> overrides) => buildWrappedSlides(
      wrapped: demoSeasonWrapped('2026', overrides: overrides),
      playerName: 'Samih',
      onShare: () {},
    );

void main() {
  test('les ex æquo sont séparés en noms et en photos', () {
    expect(splitTiedNames('Flo C.'), ['Flo C.']);
    expect(splitTiedNames('Flo C. et Hakim B.'), ['Flo C.', 'Hakim B.']);
    expect(
      splitTiedNames('Flo C., Hakim B. et Luka M.'),
      ['Flo C.', 'Hakim B.', 'Luka M.'],
    );
    expect(splitTiedPhotos('a|'), ['a', null]);
    expect(splitTiedNames(null), isEmpty);
  });

  testWidgets('un seul fan : phrase au singulier, période indiquée',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final texts = <String>[];
    for (final slide in _slides({'vote_matches': 10})) {
      await _show(tester, slide);
      texts.addAll(
        tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? ''),
      );
    }
    expect(
      texts.any((t) => t.contains(
          'Il a voté 4 fois pour toi, sur les 10 matchs avec vote. Un vrai.')),
      isTrue,
    );
    expect(
        texts.any((t) => t.contains(', sur les 10 matchs avec vote')), isTrue);
  });

  testWidgets('deux fans ex æquo : phrase au pluriel, les deux noms',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final texts = <String>[];
    for (final slide in _slides({
      'fan_name': 'Flo C. et Hakim B.',
      'fan_photo': '|',
      'fan_count': 3,
      'voted_name': 'Milan D. et Luka M.',
      'voted_photo': '|',
      'voted_count': 4,
      'vote_matches': 10,
    })) {
      await _show(tester, slide);
      texts.addAll(
        tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? ''),
      );
    }
    expect(texts, contains('TES PREMIERS SUPPORTERS'));
    expect(
        texts.any((t) => t.contains(
            'Chacun a voté 3 fois pour toi, sur les 10 matchs avec vote. Des vrais.')),
        isTrue);
    expect(texts.any((t) => t.contains('FLO C.\nET HAKIM B.')), isTrue);
    expect(texts, contains('TES HOMMES DU MATCH'));
    expect(
      texts.any(
          (t) => t.contains('4 fois chacun, sur les 10 matchs avec vote.')),
      isTrue,
    );
  });
}
