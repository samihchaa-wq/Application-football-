import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/admin/presentation/club_contract_section.dart';
import 'package:petit_filet/features/club/data/club_contract_repository.dart';
import 'package:petit_filet/features/legal/domain/legal_documents.dart';

void main() {
  Future<void> pump(WidgetTester tester, ClubContract contract) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubContractProvider.overrideWith((ref) async => contract),
        ],
        child: const MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(child: ClubContractSection())),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('version à jour : aucune acceptation demandée', (tester) async {
    await pump(
        tester, const ClubContract(acceptedVersion: clubContractVersion));
    expect(find.byKey(const Key('club-contract-accepted')), findsOneWidget);
    expect(find.byKey(const Key('club-contract-accept')), findsNothing);
    expect(find.byKey(const Key('club-export-data')), findsOneWidget);
  });

  testWidgets('aucune acceptation : case à cocher avant d’accepter', (
    tester,
  ) async {
    await pump(tester, const ClubContract());
    expect(find.byKey(const Key('club-contract-to-accept')), findsOneWidget);
    final button = find.byKey(const Key('club-contract-accept'));
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(find.byKey(const Key('club-contract-agree')));
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
  });
}
