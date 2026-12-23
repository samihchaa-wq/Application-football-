import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('is completely hidden when the feature flag is disabled', (
    tester,
  ) async {
    final repository = _FakeAvailabilityRepository();
    await tester.pumpWidget(_harness(repository, enabled: false));
    await tester.pumpAndSettle();

    expect(find.text('Présent'), findsNothing);
    expect(find.text('Absent'), findsNothing);
    expect(repository.fetchCount, 0);
  });

  testWidgets('records Present and refreshes the shared server state', (
    tester,
  ) async {
    final repository = _FakeAvailabilityRepository();
    await tester.pumpWidget(_harness(repository));
    await tester.pumpAndSettle();

    expect(find.text('Ta disponibilité'), findsNothing);
    expect(find.textContaining('Mise à jour'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Présent'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Présent'));
    await tester.pumpAndSettle();

    expect(repository.lastStatus, MatchAvailabilityStatus.available);
    expect(find.text('Présent enregistré.'), findsOneWidget);
  });

  testWidgets('records Absent immediately without a private reason', (
    tester,
  ) async {
    final repository = _FakeAvailabilityRepository();
    await tester.pumpWidget(_harness(repository));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, 'Absent'));
    await tester.pumpAndSettle();

    expect(find.text('Signaler ton absence'), findsNothing);
    expect(repository.lastStatus, MatchAvailabilityStatus.absent);
    expect(repository.lastComment, isNull);
    expect(find.text('Absent enregistré.'), findsOneWidget);
  });

  testWidgets('asks for confirmation before changing an existing choice', (
    tester,
  ) async {
    final repository = _FakeAvailabilityRepository();
    await tester.pumpWidget(_harness(repository));
    await tester.pumpAndSettle();

    // Premier choix : aucune confirmation.
    await tester.tap(find.widgetWithText(OutlinedButton, 'Présent'));
    await tester.pumpAndSettle();
    expect(repository.lastStatus, MatchAvailabilityStatus.available);
    expect(
        find.text(
            'Passer de «\u00A0Présent\u00A0» à «\u00A0Absent\u00A0»\u00A0?'),
        findsNothing);

    // Changement Présent -> Absent : confirmation obligatoire.
    await tester.tap(find.widgetWithText(OutlinedButton, 'Absent'));
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Passer de «\u00A0Présent\u00A0» à «\u00A0Absent\u00A0»\u00A0?'),
        findsOneWidget);
    expect(repository.lastStatus, MatchAvailabilityStatus.available);

    await tester.tap(find.widgetWithText(TextButton, 'Annuler'));
    await tester.pumpAndSettle();
    expect(repository.lastStatus, MatchAvailabilityStatus.available);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Absent'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Passer à Absent'));
    await tester.pumpAndSettle();

    expect(repository.lastStatus, MatchAvailabilityStatus.absent);
  });

  testWidgets('la version serrée garde les mêmes réponses et la confirmation', (
    tester,
  ) async {
    final repository = _FakeAvailabilityRepository();
    await tester.pumpWidget(_harness(repository, compact: true));
    await tester.pumpAndSettle();

    // Deux vrais boutons libellés, nommés aussi pour le lecteur d'écran.
    expect(find.text('Présent'), findsOneWidget);
    expect(find.text('Absent'), findsOneWidget);
    expect(find.bySemanticsLabel('Présent'), findsOneWidget);
    expect(find.bySemanticsLabel('Absent'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Présent'));
    await tester.pumpAndSettle();
    expect(repository.lastStatus, MatchAvailabilityStatus.available);

    // Changer de réponse demande toujours confirmation.
    await tester.tap(find.bySemanticsLabel('Absent'));
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Passer de «\u00A0Présent\u00A0» à «\u00A0Absent\u00A0»\u00A0?'),
        findsOneWidget);
    expect(repository.lastStatus, MatchAvailabilityStatus.available);
  });

  testWidgets('une indisponibilité sans raison explique la réponse fermée', (
    tester,
  ) async {
    final repository = _FakeAvailabilityRepository()
      ..closedBy = MatchAvailability.fromRpc({
        'match_id': 'match-1',
        'participant_id': 'participant-1',
        'season_player_id': 'player-1',
        'is_eligible': true,
        'availability_status': 'absent',
        'availability_state': 'open',
        'availability_opens_at': '2026-07-20T08:00:00Z',
        'kickoff_at':
            DateTime.now().add(const Duration(days: 3)).toIso8601String(),
        'can_respond': false,
        'composition_state': 'none',
        'unavailability_reason': null,
        'unavailability_starts_on': '2026-07-24',
        'unavailability_ends_on': '2026-07-28',
      });
    await tester.pumpWidget(_harness(repository));
    await tester.pumpAndSettle();

    expect(find.textContaining('Tu es déclaré indisponible'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Présent'), findsNothing);
  });
}

Widget _harness(
  MatchAvailabilityRepository repository, {
  bool enabled = true,
  bool compact = false,
}) {
  return ProviderScope(
    overrides: [
      sportsManagementEnabledProvider.overrideWithValue(enabled),
      matchAvailabilityRepositoryProvider.overrideWithValue(repository),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: MatchAvailabilitySelector(matchId: 'match-1', compact: compact),
      ),
    ),
  );
}

class _FakeAvailabilityRepository implements MatchAvailabilityRepository {
  MatchAvailabilityStatus? lastStatus;
  String? lastComment;
  int fetchCount = 0;

  /// Réponse fermée par une indisponibilité déclarée, si renseignée.
  MatchAvailability? closedBy;

  MatchAvailability _value({
    MatchAvailabilityStatus status = MatchAvailabilityStatus.noResponse,
    String? privateComment,
  }) {
    return MatchAvailability(
      matchId: 'match-1',
      participantId: 'participant-1',
      seasonPlayerId: 'player-1',
      isEligible: true,
      status: status,
      privateComment: privateComment,
      updatedAt: DateTime.utc(2026, 7, 20, 12),
      availabilityState: 'open',
      opensAt: DateTime.utc(2026, 7, 20, 8),
      kickoffAt: DateTime.utc(2026, 7, 26, 8),
      canRespond: true,
      compositionState: 'none',
    );
  }

  @override
  Future<MatchAvailability> fetchMyAvailability(String matchId) async {
    fetchCount += 1;
    if (closedBy case final closed?) return closed;
    return _value(
      status: lastStatus ?? MatchAvailabilityStatus.noResponse,
      privateComment: lastComment,
    );
  }

  @override
  Future<MatchAvailability> setMyAvailability({
    required String matchId,
    required MatchAvailabilityStatus status,
    String? privateComment,
  }) async {
    lastStatus = status;
    lastComment =
        privateComment?.trim().isEmpty == true ? null : privateComment?.trim();
    return _value(status: status, privateComment: lastComment);
  }
}
