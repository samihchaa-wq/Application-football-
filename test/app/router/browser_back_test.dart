import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/router/browser_back.dart';
import 'package:petit_filet/app/shell/app_shell.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';

/// Une saisie en cours ne se perd pas sans prévenir, par la barre du bas ni
/// par le retour du téléphone.
void main() {
  const question = 'Quitter sans enregistrer\u00A0?';
  late GoRouter router;
  late BrowserBackObserver observer;
  final saving = ValueNotifier(false);
  late int forwards;
  late int backs;
  var dirty = false;

  Widget form() => ValueListenableBuilder(
        valueListenable: saving,
        builder: (_, isSaving, child) => UnsavedChangesGuard(
          hasChanges: () => dirty,
          saving: isSaving,
          child: child!,
        ),
        child: Scaffold(
          body: Column(
            children: [
              const Text('formulaire'),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => context.push('/texte'),
                  child: const Text('lire un texte'),
                ),
              ),
            ],
          ),
        ),
      );

  Widget calendar(BuildContext context) => Scaffold(
        body: Column(
          children: [
            const Text('calendrier'),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => form()),
              ),
              child: const Text('nouvel événement'),
            ),
            TextButton(
              onPressed: () => context.push('/match'),
              child: const Text('ouvrir le match'),
            ),
            TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const AlertDialog(title: Text('fenêtre')),
              ),
              child: const Text('ouvrir une fenêtre'),
            ),
          ],
        ),
      );

  Future<void> pump(WidgetTester tester, {required bool unsaved}) async {
    dirty = unsaved;
    saving.value = false;
    forwards = 0;
    backs = 0;
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Page<void> page(GoRouterState state, Widget child) =>
        MaterialPage(key: state.pageKey, child: child);
    router = GoRouter(
      initialLocation: '/matches',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, state, shell) => AppShell(
            location: state.uri.toString(),
            navigationShell: shell,
          ),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/accueil',
                  pageBuilder: (_, state) =>
                      page(state, const Scaffold(body: Text('accueil'))),
                ),
              ],
            ),
            StatefulShellBranch(
              initialLocation: '/matches',
              routes: [
                GoRoute(
                  path: '/matches',
                  pageBuilder: (context, state) =>
                      page(state, Builder(builder: calendar)),
                ),
                GoRoute(
                  path: '/match',
                  pageBuilder: (_, state) => page(state, form()),
                ),
                GoRoute(
                  path: '/texte',
                  pageBuilder: (_, state) =>
                      page(state, const Scaffold(body: Text('texte'))),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/stats',
                  pageBuilder: (_, state) =>
                      page(state, const Scaffold(body: Text('stats'))),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    observer = BrowserBackObserver(
      router,
      goForward: () => forwards++,
      goBack: () => backs++,
    );
    tester.binding.addObserver(observer);
    keepLastPage(router);
    addTearDown(() {
      tester.binding.removeObserver(observer);
      router.dispose();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          myClubAccessProvider.overrideWith((ref) async => const ClubAccess()),
          clubModulesProvider
              .overrideWith((ref) async => const ClubModules.allEnabled()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Ce que le navigateur annonce au retour : l'adresse d'avant, et son état.
  Future<void> browserGoes(
    WidgetTester tester,
    String location, {
    bool link = false,
  }) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(
        MethodCall('pushRouteInformation', {
          'location': location,
          'state': link
              ? null
              : {
                  'location': location,
                  'state': {'codec': 'json', 'encoded': 'null'},
                  'imperativeMatches': <Object>[],
                },
        }),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  // Lecteur d'écran ou téléphone lent : « Annuler » activé deux fois dans la
  // même image fermait la fenêtre puis la page du dessous, écran noir. En test,
  // go_router s'arrête sur une erreur avant ; on part donc de la liste vidée.
  testWidgets('la dernière page fermée par erreur revient', (tester) async {
    await pump(tester, unsaved: false);
    final pages = find.byType(Navigator).first;
    final closed = tester.state(pages);
    router.routerDelegate
      ..currentConfiguration = RouteMatchList.empty
      ..notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('calendrier'), findsOneWidget);
    // Le navigateur qui a fermé la page ne la rouvre pas : il en faut un neuf.
    expect(tester.state(pages), isNot(same(closed)));
    await tap(tester, 'Accueil');
    expect(find.text('accueil'), findsOneWidget);
    // Une adresse inconnue n'est pas une page fermée par erreur.
    await browserGoes(tester, '/inconnue', link: true);
    expect(find.text('accueil'), findsNothing);
  });

  // Un formulaire quitté sur un téléphone lent : le second appui sur
  // « Quitter » refermait aussi la page du dessous, avec toute l'application.
  testWidgets('« Quitter » appuyé deux fois : retour au calendrier',
      (tester) async {
    await pump(tester, unsaved: true);
    await tap(tester, 'ouvrir le match');
    await browserGoes(tester, '/matches');
    final leave = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Quitter'));
    leave.onPressed!();
    await tester.idle();
    leave.onPressed!();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('calendrier'), findsOneWidget);
    expect(find.text('Quitter'), findsNothing);
    await tap(tester, 'Accueil');
    expect(find.text('accueil'), findsOneWidget);
  });

  testWidgets('une page rouverte après une fermeture par erreur se referme',
      (tester) async {
    await pump(tester, unsaved: false);
    await tap(tester, 'ouvrir le match');
    // L'appui en trop : la page répond qu'elle est fermée, et la liste se vide.
    final delegate = router.routerDelegate;
    RouteMatchBase page = delegate.currentConfiguration.matches.last;
    while (page is ShellRouteMatch) {
      page = page.matches.last;
    }
    (page as ImperativeRouteMatch).complete();
    delegate
      ..currentConfiguration = RouteMatchList.empty
      ..notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('calendrier'), findsNothing);
    router.pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('calendrier'), findsOneWidget);
  });

  group('barre du bas', () {
    for (final tab in ['Calendrier', 'Accueil']) {
      testWidgets('$tab demande avant d’effacer', (tester) async {
        await pump(tester, unsaved: true);
        for (final way in ['nouvel événement', 'ouvrir le match']) {
          await tap(tester, way);
          await tap(tester, tab);
          expect(find.text(question), findsOneWidget, reason: way);
          await tap(tester, 'Continuer la saisie');
          expect(find.text('formulaire'), findsOneWidget, reason: way);

          await tap(tester, tab);
          await tap(tester, 'Quitter');
          expect(find.text('formulaire'), findsNothing, reason: way);
          if (tab == 'Accueil') {
            expect(find.text('accueil'), findsOneWidget, reason: way);
            await tap(tester, 'Calendrier');
          }
          expect(find.text(question), findsNothing, reason: way);
          expect(find.text('calendrier'), findsOneWidget, reason: way);
        }
      });
    }

    testWidgets('rien de saisi : le calendrier s’affiche tout de suite', (
      tester,
    ) async {
      await pump(tester, unsaved: false);
      for (final way in ['nouvel événement', 'ouvrir le match']) {
        await tap(tester, way);
        await tap(tester, 'Calendrier');
        expect(find.text('calendrier'), findsOneWidget, reason: way);
        expect(find.text(question), findsNothing, reason: way);
      }
    });
  });

  group('enregistrement en cours', () {
    for (final way in ['nouvel événement', 'ouvrir le match']) {
      testWidgets('$way : l’onglet attend la réponse', (tester) async {
        await pump(tester, unsaved: true);
        await tap(tester, way);
        saving.value = true;
        await tester.pump();
        await tap(tester, 'Calendrier');
        expect(find.text('formulaire'), findsOneWidget);

        // Un autre onglet ne ferme rien ; y revenir attend aussi.
        await tap(tester, 'Accueil');
        expect(find.text('accueil'), findsOneWidget);
        await tap(tester, 'Calendrier');
        expect(find.text('accueil'), findsOneWidget);
        expect(find.text(question), findsNothing);

        saving.value = false;
        dirty = false;
        await tester.pump();
        await tap(tester, 'Calendrier');
        expect(find.text('calendrier'), findsOneWidget);
      });

      testWidgets('$way : une notification ouverte attend la réponse', (
        tester,
      ) async {
        await pump(tester, unsaved: true);
        await tap(tester, way);
        saving.value = true;
        await tester.pump();
        await browserGoes(tester, '/stats', link: true);
        expect(find.text('formulaire'), findsOneWidget);

        saving.value = false;
        dirty = false;
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        expect(find.text('stats'), findsOneWidget);
        expect(find.text(question), findsNothing);
      });
    }
  });

  // Sur un iPhone, le geste du navigateur a déjà montré la page d'avant : elle
  // ne doit pas rejouer son arrivée.
  testWidgets('la page dit si c’est le navigateur qui vient de changer', (
    tester,
  ) async {
    await pump(tester, unsaved: false);
    await tap(tester, 'ouvrir le match');
    expect(observer.browserJustMoved, isFalse);
    await browserGoes(tester, '/matches');
    expect(find.text('calendrier'), findsOneWidget);
    expect(observer.browserJustMoved, isTrue);
  });

  group('retour du téléphone', () {
    testWidgets('ferme la fenêtre, pas la page', (tester) async {
      await pump(tester, unsaved: false);
      await tap(tester, 'ouvrir une fenêtre');
      await browserGoes(tester, '/accueil');
      expect(find.text('fenêtre'), findsNothing);
      expect(find.text('calendrier'), findsOneWidget);
      expect(forwards, 1);

      // L'écho du retour en avant n'est pas un second retour.
      await browserGoes(tester, '/matches');
      expect(find.text('calendrier'), findsOneWidget);

      await browserGoes(tester, '/accueil');
      expect(find.text('accueil'), findsOneWidget);
      expect(forwards, 1);
    });

    testWidgets('demande avant d’effacer une saisie', (tester) async {
      await pump(tester, unsaved: true);
      for (final way in ['nouvel événement', 'ouvrir le match']) {
        await tap(tester, way);
        await browserGoes(tester, '/accueil');
        expect(find.text(question), findsOneWidget, reason: way);
        await browserGoes(tester, '/matches');
        await tap(tester, 'Continuer la saisie');
        expect(find.text('formulaire'), findsOneWidget, reason: way);

        await browserGoes(tester, '/accueil');
        await browserGoes(tester, '/matches');
        await tap(tester, 'Quitter');
        expect(find.text('calendrier'), findsOneWidget, reason: way);
      }
    });

    testWidgets('fermer une page ouverte depuis le formulaire', (tester) async {
      await pump(tester, unsaved: true);
      await tap(tester, 'ouvrir le match');
      await tap(tester, 'lire un texte');
      expect(find.text('texte'), findsOneWidget);
      await browserGoes(tester, '/match');
      expect(find.text(question), findsNothing);
      expect(find.text('formulaire'), findsOneWidget);
      expect(forwards, 0);
    });

    testWidgets('sans saisie, un formulaire se ferme et la page reste', (
      tester,
    ) async {
      await pump(tester, unsaved: false);
      await tap(tester, 'nouvel événement');
      await browserGoes(tester, '/accueil');
      expect(find.text('formulaire'), findsNothing);
      expect(find.text('calendrier'), findsOneWidget);
    });
  });

  group('adresse ouverte (notification du téléphone, lien)', () {
    testWidgets('rien de saisi : ferme ce qui est ouvert et passe', (
      tester,
    ) async {
      await pump(tester, unsaved: false);
      for (final way in [
        'nouvel événement',
        'ouvrir le match',
        'ouvrir une fenêtre',
      ]) {
        await tap(tester, way);
        await browserGoes(tester, '/stats', link: true);
        expect(find.text('stats'), findsOneWidget, reason: way);
        expect(find.text('fenêtre'), findsNothing, reason: way);
        await tap(tester, 'Calendrier');
        expect(find.text('calendrier'), findsOneWidget, reason: way);
      }
      expect(forwards + backs, 0);
    });

    testWidgets('une saisie en cours : demande d’abord', (tester) async {
      await pump(tester, unsaved: true);
      for (final way in ['nouvel événement', 'ouvrir le match']) {
        backs = 0;
        await tap(tester, way);
        await browserGoes(tester, '/stats', link: true);
        expect(find.text(question), findsOneWidget, reason: way);
        await tap(tester, 'Continuer la saisie');
        expect(find.text('formulaire'), findsOneWidget, reason: way);
        // Le navigateur revient sur la page affichée : ce n'est pas un retour.
        expect(backs, 1, reason: way);
        await browserGoes(tester, '/matches');
        expect(find.text(question), findsNothing, reason: way);
        expect(find.text('formulaire'), findsOneWidget, reason: way);

        // Deux notifications de suite : une seule question, la dernière ouvre.
        await browserGoes(tester, '/accueil', link: true);
        await browserGoes(tester, '/stats', link: true);
        expect(find.text(question), findsOneWidget, reason: way);
        await tap(tester, 'Quitter');
        expect(find.text('stats'), findsOneWidget, reason: way);
        expect(backs, 1, reason: way);
        await tap(tester, 'Calendrier');
        expect(find.text('calendrier'), findsOneWidget, reason: way);
      }
    });

    testWidgets('une saisie sous une autre page n’est pas oubliée', (
      tester,
    ) async {
      await pump(tester, unsaved: true);
      await tap(tester, 'ouvrir le match');
      await tap(tester, 'lire un texte');
      await browserGoes(tester, '/stats', link: true);
      expect(find.text(question), findsOneWidget);
      await tap(tester, 'Continuer la saisie');
      expect(find.text('texte'), findsOneWidget);
    });
  });
}
