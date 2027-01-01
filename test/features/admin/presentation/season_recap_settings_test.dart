import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/features/admin/presentation/season_recap_settings.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';

class _FakeRepository implements ClubRepository {
  final Map<String, int> values = {
    'year_wrapped_open_now': 0,
    'wrapped_music': 1,
    'wrapped_stats_mask': 65535,
  };

  List<ClubRule> _rules() => [
        for (final entry in values.entries)
          ClubRule(
            key: entry.key,
            label: entry.key,
            description: 'description',
            unit: entry.key == 'wrapped_stats_mask' ? 'mask' : 'bool',
            group: 'Bilan de saison',
            defaultValue: 0,
            min: 0,
            max: 65535,
            value: entry.value,
          ),
      ];

  @override
  Future<List<ClubRule>> fetchRules() async => _rules();

  @override
  Future<List<ClubRule>> setRule(String key, int? value) async {
    values[key] = value ?? 0;
    return _rules();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRepository repository;

  setUp(() {
    repository = _FakeRepository();
    ClubRules.reset();
  });
  tearDown(ClubRules.reset);

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clubRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(body: SeasonRecapSettingsCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('l’interrupteur ouvre le récap', (tester) async {
    await pump(tester);
    final finder =
        find.byKey(const ValueKey('club-rule-year_wrapped_open_now'));
    expect(tester.widget<NuitInterrupteur>(finder).valeur, isFalse);
    expect(
        find.text('Sinon, il s’ouvre du 20 au 31 décembre.'), findsOneWidget);
    await tester.tap(finder);
    await tester.pumpAndSettle();
    expect(repository.values['year_wrapped_open_now'], 1);
    expect(tester.widget<NuitInterrupteur>(finder).valeur, isTrue);
  });

  testWidgets('l’admin choisit les statistiques du récap', (tester) async {
    await pump(tester);
    await tester
        .tap(find.byKey(const ValueKey('club-rule-wrapped_stats_mask')));
    await tester.pumpAndSettle();
    final goals = find.byKey(const ValueKey('wrapped-stat-goals'));
    await tester.ensureVisible(goals);
    await tester.tap(goals);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(repository.values['wrapped_stats_mask'], 65527);
    expect(ClubRules.wrappedStatsMask, 65527);
  });
}
