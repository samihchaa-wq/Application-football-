import 'dart:async';
import 'dart:typed_data';

import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Le calendrier déjà affiché ne disparaît pas pendant une relecture : tirer
/// pour rafraîchir hors ligne, annuler ou supprimer un match gardent la liste.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  late ProviderContainer container;
  late _Repo repository;

  setUp(() async {
    repository = _Repo();
    container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith((ref) => _AdminAuthController()),
        matchesRepositoryProvider.overrideWithValue(repository),
      ],
    );
    await container.read(matchesControllerProvider.notifier).load();
  });

  tearDown(() => container.dispose());

  MatchesState state() => container.read(matchesControllerProvider);

  test('hors ligne, tirer pour rafraîchir garde les matchs', () async {
    expect(state().matches, hasLength(1));
    repository.offline = true;

    await container
        .read(matchesControllerProvider.notifier)
        .load(seasonId: 's1', forceRefresh: true);

    expect(state().matches, hasLength(1));
    expect(state().error, isNull);
    expect(state().isLoading, isFalse);
  });

  test('annuler un match ne remplace pas la liste par des cases grises',
      () async {
    final seen = <bool>[];
    container.listen(
      matchesControllerProvider,
      (_, next) => seen.add(next.isLoading),
    );

    final failure = await container
        .read(matchesControllerProvider.notifier)
        .cancelMatch('m1');

    expect(failure, isNull);
    expect(seen, everyElement(isFalse));
    expect(state().matches, hasLength(1));
  });

  test('supprimer un match ne remplace pas la liste par des cases grises',
      () async {
    final seen = <bool>[];
    container.listen(
      matchesControllerProvider,
      (_, next) => seen.add(next.isLoading),
    );

    final failure = await container
        .read(matchesControllerProvider.notifier)
        .deleteMatch('m1');

    expect(failure, isNull);
    expect(seen, everyElement(isFalse));
  });
}

class _Repo implements MatchesRepository {
  bool offline = false;

  @override
  Future<List<MatchModel>> fetchMatches({String? seasonId}) async {
    if (offline) throw Exception('offline');
    return [
      MatchModel(
        id: 'm1',
        seasonId: 's1',
        opponentId: 'o1',
        kickoffAt: DateTime(2026, 12, 30, 20),
        isHome: true,
        plannedDurationMinutes: 90,
        status: 'a_venir',
        ownScore: null,
        opponentScore: null,
      ),
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> fetchSeasons() async {
    if (offline) throw Exception('offline');
    return [
      {'id': 's1', 'status': 'open'},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> fetchOpponents() async => [];

  @override
  Future<void> cancelMatch(String id) async {}

  @override
  Future<void> deleteMatch(String id) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AdminAuthController extends AuthController {
  _AdminAuthController() : super(_FakeAuthRepository()) {
    state = const AuthState(
      isLoading: false,
      isAuthenticated: true,
      hasSession: true,
      profile: AuthProfile(
        id: 'admin',
        firstName: 'Admin',
        lastName: 'Test',
        role: AuthRole.admin,
        isGoalkeeper: false,
        isActive: true,
        mustChangePassword: false,
      ),
    );
  }
}

class _FakeAuthRepository implements AuthRepository {
  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  @override
  ({String firstName, String lastName}) get suggestedNames =>
      (firstName: '', lastName: '');

  final StreamController<supabase.AuthState> _events =
      StreamController<supabase.AuthState>.broadcast();

  @override
  Stream<supabase.AuthState> get authStateChanges => _events.stream;

  @override
  bool get hasSession => true;

  @override
  Future<AuthProfile?> fetchProfile({bool retryAfterSignIn = false}) =>
      Completer<AuthProfile?>().future;

  @override
  Future<void> signInWithUsername({
    required String username,
    required String password,
  }) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> verifyCurrentPassword(String password) async {}

  @override
  Future<void> updatePassword(String password) async {}

  @override
  Future<AuthProfile> updateProfile({
    required String firstName,
    required String lastName,
    String? surnom,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<AuthProfile> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileExt,
    PlayerPhotoMode mode = PlayerPhotoMode.player,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<String> registerAccount({
    required String firstName,
    required String lastName,
    required String password,
  }) async {
    return 'test-user';
  }
}
