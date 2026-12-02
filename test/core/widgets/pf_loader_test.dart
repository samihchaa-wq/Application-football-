import 'dart:async';

import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/pf_skeleton.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_loading_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

void main() {
  testWidgets('post-startup loading screen shows no loader before 400 ms',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            (ref) => AuthController(_LoadingAuthRepository()),
          ),
        ],
        child: const MaterialApp(home: AuthLoadingPage()),
      ),
    );

    final loader = find.byType(PfLoader);
    expect(loader, findsOneWidget);
    expect(
      find.descendant(
        of: loader,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: loader,
        matching: find.byType(LinearProgressIndicator),
      ),
      findsNothing,
    );
  });

  testWidgets('determinate statistic rings stay visible', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              Expanded(child: PfProgressIndicator(value: 0)),
              Expanded(child: PfProgressIndicator(value: .5)),
              Expanded(child: PfProgressIndicator(value: 1)),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsNWidgets(3));
    final values = tester
        .widgetList<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        )
        .map((indicator) => indicator.value)
        .toList();
    expect(values, [0, .5, 1]);
  });

  testWidgets('indeterminate progress indicator shows nothing before 400 ms',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: PfProgressIndicator()),
        ),
      ),
    );

    final loader = find.byType(PfProgressIndicator);
    expect(loader, findsOneWidget);
    expect(
      find.descendant(
        of: loader,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: loader,
        matching: find.byType(LinearProgressIndicator),
      ),
      findsNothing,
    );
  });

  testWidgets('loader page shows a thin bar after 400 ms', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home:
            Scaffold(body: Center(child: PfLoader.page(message: 'Un instant'))),
      ),
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 399));
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 2));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Un instant'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          )
          .minHeight,
      3,
    );
  });

  testWidgets('button loader shows at once', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Center(child: PfLoader.button()))),
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('skeleton rows appear after 400 ms', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: PfSkeleton.rows(itemCount: 3)),
      ),
    );
    expect(find.byType(Container), findsNothing);
    await tester.pump(const Duration(milliseconds: 401));
    expect(find.byType(Container), findsNWidgets(3));
  });

  testWidgets('startup progress bar is the only indeterminate loader visual',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: PfStartupProgressBar()),
      ),
    );

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    final indicator = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(indicator.value, isNull);
  });
}

class _LoadingAuthRepository implements AuthRepository {
  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  final Completer<AuthProfile?> _profile = Completer<AuthProfile?>();

  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();

  @override
  Future<AuthProfile?> fetchProfile({bool retryAfterSignIn = false}) =>
      _profile.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
