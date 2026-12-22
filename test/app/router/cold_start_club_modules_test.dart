import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/app/router/app_router.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';

/// Lien ouvert appli fermée (notification « Nouveau badge », pronostic…).
///
/// Sans compte, les options valent « tout coupé », et Riverpod garde cette
/// valeur pendant la première lecture du club : le lien partait ailleurs.
void main() {
  testWidgets('les options du club ne comptent qu’une fois reçues', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final signedIn = StateProvider<bool>((_) => false);
    final repository = _ClubRepository();
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith((ref) => _Player()),
        clubSessionIdentityProvider.overrideWith(
          (ref) => ref.watch(signedIn) ? 'joueur' : null,
        ),
        clubRepositoryProvider.overrideWithValue(repository),
        sportsManagementRoutingStateProvider.overrideWithValue(true),
      ],
    );
    final router = container.read(appRouterProvider);
    String? open(String location) {
      final configuration = router.configuration;
      final matches = configuration.findMatch(Uri.parse(location));
      return configuration.topRedirect(
        context,
        matches.last.buildState(configuration, matches),
      ) as String?;
    }

    const links = ['/stats', '/matches/m1/prediction', '/matches/m1/vote'];
    container.read(clubModulesProvider);
    container.read(signedIn.notifier).state = true;
    await tester.pump();

    for (final link in links) {
      expect(open(link), isNull, reason: link);
    }
    expect(open('/armoire'), startsWith('/auth/loading?redirect='));

    repository.answer.complete(const ClubModules.allEnabled());
    await tester.pump();
    for (final link in [...links, '/armoire']) {
      expect(open(link), isNull, reason: link);
    }

    repository.answer = Completer()..complete(const ClubModules.allDisabled());
    container.invalidate(clubModulesProvider);
    await container.read(clubModulesProvider.future);
    await tester.pump(const Duration(milliseconds: 1));
    expect(open('/stats'), '/accueil');
    expect(open('/matches/m1/prediction'), '/matches/m1');
    expect(open('/armoire'), '/more');

    container.dispose();
    await tester.pump(const Duration(milliseconds: 1));
  });
}

class _ClubRepository extends Fake implements ClubRepository {
  Completer<ClubModules> answer = Completer();

  @override
  Future<ClubModules> fetchModules() => answer.future;
}

class _Player extends StateNotifier<AuthState> implements AuthController {
  _Player()
      : super(
          const AuthState(
            isLoading: false,
            isAuthenticated: true,
            hasSession: true,
            profile: AuthProfile(
              id: 'joueur',
              firstName: 'Lucas',
              lastName: 'Blanc',
              role: AuthRole.pronostiqueur,
              isGoalkeeper: false,
              isActive: true,
              mustChangePassword: false,
            ),
          ),
        );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
