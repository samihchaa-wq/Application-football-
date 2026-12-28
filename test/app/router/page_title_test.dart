import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/router/page_title.dart';

void main() {
  test('chaque page publique a son titre', () {
    expect(pageTitleForPath('/auth/sign-in'), 'Connexion · Petit Filet');
    expect(pageTitleForPath('/auth/register'), 'Inscription · Petit Filet');
    expect(
        pageTitleForPath('/legal/mentions'), 'Mentions légales · Petit Filet');
    expect(pageTitleForPath('/legal/confidentialite'),
        'Politique de confidentialité · Petit Filet');
    expect(pageTitleForPath('/more'), 'Paramètres · Petit Filet');
  });

  test('les pages du club ont un titre', () {
    expect(pageTitleForPath('/matches'), 'Calendrier · Petit Filet');
    expect(pageTitleForPath('/matches/42'), 'Match · Petit Filet');
    expect(pageTitleForPath('/matches/42/vote'), 'Vote · Petit Filet');
    expect(pageTitleForPath('/admin/waitlist'), 'Administration · Petit Filet');
  });

  test('adresse inconnue : le nom de l’appli seul', () {
    expect(pageTitleForPath('/'), 'Petit Filet');
    expect(pageTitleForPath('/zzz'), 'Petit Filet');
    expect(pageTitleForPath('/legal/inconnu'), 'Petit Filet');
  });

  testWidgets('un écran ouvert par-dessus un autre donne sa propre adresse',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/accueil',
      routes: [
        ShellRoute(
          builder: (_, __, child) => child,
          routes: [
            GoRoute(path: '/accueil', builder: (_, __) => const Text('A')),
          ],
        ),
        GoRoute(
          path: '/wrapped/ceremony',
          builder: (_, __) => const Text('C'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Router.withConfig(config: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(currentRoutePath(router), '/accueil');

    router.push('/wrapped/ceremony');
    await tester.pumpAndSettle();
    expect(currentRoutePath(router), '/wrapped/ceremony');
    expect(pageTitleForPath(currentRoutePath(router)), startsWith('Cérémonie'));

    router.pop();
    await tester.pumpAndSettle();
    expect(currentRoutePath(router), '/accueil');

    router.go('/inconnu');
    await tester.pumpAndSettle();
    expect(currentRoutePath(router), '/inconnu');
  });
}
