import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/admin/presentation/ballon_dor_admin.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

class _FakeClub implements ClubRepository {
  @override
  Future<List<ClubRule>> fetchRules() async => const [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCeremony implements CeremonyRepository {
  _FakeCeremony(this.votes);
  final int votes;
  final deleted = <String>[];
  @override
  Future<List<CeremonyCategorySetup>> adminSetup() async => const [
        CeremonyCategorySetup(
          key: 'mvp',
          label: 'Joueur de l’année',
          hint: '',
          kind: 'general',
          auto: false,
          year: 2026,
        ),
      ];
  @override
  Future<Map<String, CeremonyBadge>> adminBadges() async => const {};
  @override
  Future<int> adminCategoryVoteCount(String key) async => votes;
  @override
  Future<void> adminDeleteCategory(String key) async => deleted.add(key);
  @override
  Future<CeremonyNominees> adminNominees(String category) async =>
      const CeremonyNominees(custom: true, players: []);
  @override
  Future<void> adminSetNominees(String category, List<String> ids) async =>
      throw const PostgrestException(
        message: 'Le vote 2026 est terminé : ses nominés ne changent plus.',
        code: '22023',
      );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<void> openSection(WidgetTester tester, _FakeCeremony repo) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubRepositoryProvider.overrideWithValue(_FakeClub()),
          ceremonyRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: BallonDorAdminSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openDeleteDialog(WidgetTester tester, _FakeCeremony repo) async {
    await openSection(tester, repo);
    await tester.tap(find.byKey(const ValueKey('ceremony-category-mvp')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.widgetWithText(TextButton, 'Supprimer'));
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets(
    'suppression : demande confirmation et annonce les votes perdus',
    (tester) async {
      final repo = _FakeCeremony(7);
      await openDeleteDialog(tester, repo);
      expect(find.textContaining('7 votes'), findsOneWidget);
      expect(repo.deleted, isEmpty);
      await tester.tap(find.byKey(const ValueKey('ceremony-confirm-delete')));
      await tester.pumpAndSettle();
      expect(repo.deleted, ['mvp']);
    },
  );

  testWidgets('suppression : Annuler ne supprime rien', (tester) async {
    final repo = _FakeCeremony(2);
    await openDeleteDialog(tester, repo);
    await tester.tap(find.widgetWithText(TextButton, 'Annuler'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.deleted, isEmpty);
  });

  testWidgets(
    'nominés : l’année préparée est écrite, et le refus du serveur expliqué',
    (tester) async {
      await openSection(tester, _FakeCeremony(0));
      await tester.tap(find.widgetWithText(TextButton, 'Nominés'));
      await tester.pumpAndSettle();
      expect(find.text('Nominés 2026 · Joueur de l’année'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Le vote 2026 est terminé'), findsOneWidget);
    },
  );
}
