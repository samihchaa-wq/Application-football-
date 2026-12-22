import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/router/app_router.dart';

/// Aller d'un match à un autre sans quitter l'écran (notification, lien) doit
/// ouvrir un écran neuf : réutilisé, il gardait l'effectif et le compte rendu
/// de l'ancien match sous l'adresse du nouveau.
void main() {
  late ProviderContainer container;
  late GoRouter router;

  setUp(() {
    container = ProviderContainer();
    router = container.read(appRouterProvider);
  });
  tearDown(() => container.dispose());

  Iterable<GoRoute> flatten(List<RouteBase> routes) sync* {
    for (final route in routes) {
      if (route is GoRoute) yield route;
      yield* flatten(route.routes);
    }
  }

  Widget screen(BuildContext context, String location) {
    final matches = router.configuration.findMatch(Uri.parse(location));
    final match = matches.last;
    final state = match.buildState(router.configuration, matches);
    final route = match.route;
    if (route.builder != null) return route.builder!(context, state);
    final page = route.pageBuilder!(context, state);
    return switch (page) {
      MaterialPage(:final child) => child,
      NoTransitionPage(:final child) => child,
      _ => throw StateError('Page inattendue : $page'),
    };
  }

  testWidgets('un écran neuf pour chaque match', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final paths = [
      for (final route in flatten(router.configuration.routes))
        if (route.path.contains(':matchId') && route.redirect == null)
          route.path,
    ];
    expect(paths, hasLength(greaterThanOrEqualTo(8)));
    for (final path in paths) {
      final a = screen(context, path.replaceAll(':matchId', 'a'));
      final b = screen(context, path.replaceAll(':matchId', 'b'));
      expect(Widget.canUpdate(a, b), isFalse, reason: path);
      // Changer d'onglet dans le même match garde l'écran et la saisie.
      final tab = screen(
        context,
        '${path.replaceAll(':matchId', 'a')}?section=composition',
      );
      expect(Widget.canUpdate(a, tab), isTrue, reason: path);
    }
  });

  testWidgets('idem pour les fiches, les textes légaux et les liens reçus',
      (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    for (final (a, b) in [
      ('/stats/joueur?nom=Lucas+Blanc', '/stats/joueur?nom=Hugo+Martin'),
      ('/legal/cgu', '/legal/mentions'),
      ('/auth/confirm-email?token=a', '/auth/confirm-email?token=b'),
    ]) {
      expect(
        Widget.canUpdate(screen(context, a), screen(context, b)),
        isFalse,
        reason: a,
      );
    }
  });
}
