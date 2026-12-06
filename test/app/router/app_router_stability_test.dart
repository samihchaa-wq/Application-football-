import 'dart:async';
import 'dart:typed_data';

import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/app/router/app_router.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

void main() {
  test(
    'keeps the same GoRouter instance across authentication changes',
    () async {
      final controller = _TestAuthController();
      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith((ref) => controller),
        ],
      );
      addTearDown(container.dispose);

      await Future<void>.delayed(Duration.zero);
      final initialRouter = container.read(appRouterProvider);

      controller.emit(
        const AuthState(
          isLoading: false,
          isAuthenticated: true,
          hasSession: true,
          profile: AuthProfile(
            id: 'admin',
            firstName: 'Admin',
            lastName: 'User',
            role: AuthRole.admin,
            isGoalkeeper: false,
            isActive: true,
            mustChangePassword: false,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(container.read(appRouterProvider), same(initialRouter));

      controller.emit(const AuthState(isLoading: false));
      await Future<void>.delayed(Duration.zero);

      expect(container.read(appRouterProvider), same(initialRouter));
    },
  );
}

class _TestAuthController extends AuthController {
  _TestAuthController() : super(_FakeAuthRepository());

  void emit(AuthState value) => state = value;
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
  bool get hasSession => false;

  @override
  Future<AuthProfile?> fetchProfile({bool retryAfterSignIn = false}) async =>
      null;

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
