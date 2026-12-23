import 'package:petit_filet/core/widgets/calendar_scoreline.dart';
import 'package:petit_filet/core/widgets/incident_error_view.dart';
import 'package:petit_filet/core/widgets/pf_accessibility_scope.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_labeled_button.dart';
import 'package:petit_filet/core/widgets/pf_status_banner.dart';
import 'package:petit_filet/core/widgets/pf_switch_tile.dart';
import 'package:petit_filet/core/widgets/pf_tap_target.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_notification_bell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lecteur d'écran et clavier : ce que l'arbre d'accessibilité expose pour
/// les composants partagés corrigés à la suite de l'audit du 26/11/2026.
void main() {
  Widget app(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets(
      'interrupteur : nom et état annoncés, bouton d’information à part',
      (tester) async {
    final semantics = tester.ensureSemantics();
    var value = true;
    await tester.pumpWidget(app(StatefulBuilder(
      builder: (context, setState) => PfSwitchTile(
        label: 'Vidéo de la composition',
        value: value,
        onChanged: (next) => setState(() => value = next),
        trailingInfo: IconButton(
          tooltip: 'Informations',
          icon: const Icon(Icons.info_outlined),
          onPressed: () {},
        ),
      ),
    )));

    expect(
      tester.getSemantics(find.byType(Switch)),
      matchesSemantics(
        label: 'Vidéo de la composition',
        hasToggledState: true,
        isToggled: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    // Le libellé visible n'est pas lu une deuxième fois.
    expect(find.bySemanticsLabel('Vidéo de la composition'), findsOneWidget);
    expect(find.byTooltip('Informations'), findsOneWidget);

    // Toucher la ligne bascule toujours l'interrupteur.
    await tester.tap(find.text('Vidéo de la composition'));
    await tester.pump();
    expect(
      tester.getSemantics(find.byType(Switch)),
      matchesSemantics(
        label: 'Vidéo de la composition',
        hasToggledState: true,
        isToggled: false,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('bandeau d’erreur : le message n’est lu qu’une fois',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app(const PfStatusBanner(
      title: 'Connexion impossible',
      message: 'Vérifie ton identifiant et ton mot de passe.',
      tone: PfStatusTone.error,
    )));

    expect(
      tester.getSemantics(find.byType(PfStatusBanner)),
      matchesSemantics(
        label: 'Connexion impossible. '
            'Vérifie ton identifiant et ton mot de passe.',
        isLiveRegion: true,
      ),
    );
    expect(find.bySemanticsLabel(RegExp('Vérifie')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('écran vide, panne, score : chaque texte n’est lu qu’une fois',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app(ListView(
      children: const [
        PfEmptyState(
          icon: Icons.event_busy_outlined,
          title: 'Aucune indisponibilité',
          message: 'Tu ne seras pas convoqué.',
        ),
        CalendarScoreline(
          homeName: 'FC Samatan',
          awayName: 'AS Muret',
          ownIsHome: true,
          homeScore: 2,
          awayScore: 1,
          finished: true,
        ),
        SizedBox(
          height: 400,
          child: IncidentErrorView(
            title: 'Écran indisponible',
            message: 'Réessaie dans un instant.',
            incidentReference: 'AB12',
          ),
        ),
      ],
    )));
    // L'écran vide apparaît en fondu.
    await tester.pumpAndSettle();

    final read = <String>[];
    void visit(SemanticsNode node) {
      read.addAll(node.label.split('\n').where((line) => line.isNotEmpty));
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
    expect(
      read,
      unorderedEquals([
        'Aucune indisponibilité',
        'Tu ne seras pas convoqué.',
        'FC Samatan 2, AS Muret 1, victoire',
        'Écran indisponible',
        'Réessaie dans un instant.',
      ]),
    );
    semantics.dispose();
  });

  testWidgets('bouton d’en-tête nommé : atteignable au clavier',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app(PfLabeledButton(
      label: 'Notifications',
      semanticLabel: 'Notifications, 2 non lues',
      color: Colors.white,
      icon: const Icon(Icons.notifications_outlined),
      onTap: () {},
    )));

    expect(
      tester.getSemantics(find.byType(PfLabeledButton)),
      matchesSemantics(
        label: 'Notifications, 2 non lues',
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets(
      'clavier : Tab passe par les boutons du haut avant la liste, '
      'et un contour bien visible suit le focus', (tester) async {
    final controller = ScrollController(initialScrollOffset: 600);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: PfAccessibilityScope(
        child: Scaffold(
          body: Column(
            children: [
              TextButton(onPressed: () {}, child: const Text('Cloche')),
              TextButton(
                onPressed: () {},
                child: const Text('Nouvel événement'),
              ),
              Expanded(
                child: ListView(
                  controller: controller,
                  // Les cartes au-dessus de la vue restent construites.
                  scrollCacheExtent: const ScrollCacheExtent.pixels(2000),
                  children: [
                    for (var i = 0; i < 20; i++)
                      SizedBox(
                        height: 60,
                        child: TextButton(
                          onPressed: () {},
                          child: Text('Match $i'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    String? focusedText() {
      final focusContext = FocusManager.instance.primaryFocus?.context;
      if (focusContext == null) return null;
      final texts = find.descendant(
        of: find.byWidget(focusContext.widget),
        matching: find.byType(Text),
      );
      return texts.evaluate().isEmpty
          ? null
          : (texts.evaluate().first.widget as Text).data;
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focusedText(), 'Cloche');
    expect(find.byKey(const ValueKey('pf-focus-ring')), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focusedText(), 'Nouvel événement');

    // La liste est déjà descendue de 600 px : on arrive sur la première carte
    // visible, pas sur « Match 0 » construit au-dessus.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focusedText(), 'Match 10');

    // Le contour entoure l'élément ciblé.
    final ring = tester.getRect(find.byKey(const ValueKey('pf-focus-ring')));
    final focused = FocusManager.instance.primaryFocus!.rect;
    expect(ring.contains(focused.center), isTrue);

    // Une fois dans la liste, l'ordre est complet dans les deux sens.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focusedText(), 'Match 11');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    expect(focusedText(), 'Match 9');
  });

  testWidgets('bouton actif sorti de l’écran : ni erreur ni calcul sans fin',
      (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: PfAccessibilityScope(
        child: Scaffold(
          body: ListView.builder(
            controller: controller,
            itemCount: 60,
            itemBuilder: (context, i) => SizedBox(
              height: 80,
              child: TextButton(onPressed: () {}, child: Text('Match $i')),
            ),
          ),
        ),
      ),
    ));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pf-focus-ring')), findsOneWidget);

    // La liste garde le bouton en mémoire, sans plus lui donner de place.
    controller.jumpTo(3000);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Match 0', skipOffstage: false), findsOneWidget);
    expect(find.byKey(const ValueKey('pf-focus-ring')), findsNothing);

    // Il revient à l'écran : son contour aussi.
    controller.jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('pf-focus-ring')), findsOneWidget);
  });

  testWidgets('contour de la bonne taille autour d’un élément agrandi',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: PfAccessibilityScope(
        child: Scaffold(
          body: Center(
            child: Transform.scale(
              scale: 2,
              child: TextButton(onPressed: () {}, child: const Text('Paul')),
            ),
          ),
        ),
      ),
    ));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final focused = FocusManager.instance.primaryFocus!.rect;
    expect(
      tester.getRect(find.byKey(const ValueKey('pf-focus-ring'))),
      rectMoreOrLessEquals(focused.inflate(2), epsilon: .1),
    );
  });

  testWidgets('joueur du terrain et cloche : une seule annonce, avec le focus',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app(Row(
      children: [
        PfTapTarget(
          semanticLabel: 'Lulu Db',
          onTap: () {},
          child: const Column(children: [Text('LD'), Text('Lulu Db')]),
        ),
        const Text('Championnat · J4'),
        NotificationBellButton(
          active: true,
          busy: false,
          label: 'Couper les alertes du direct',
          onPressed: () {},
        ),
      ],
    )));

    expect(
      tester.getSemantics(find.byType(PfTapTarget)),
      matchesSemantics(
        label: 'Lulu Db',
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    // « Activé » reste sur la cloche : il se collait à toute la carte.
    expect(
      tester.getSemantics(find.byType(NotificationBellButton)),
      matchesSemantics(
        tooltip: 'Couper les alertes du direct',
        isButton: true,
        hasToggledState: true,
        isToggled: true,
        isFocusable: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('au toucher, aucun contour de focus', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: PfAccessibilityScope(
        child: Scaffold(
          body: TextButton(onPressed: () {}, child: const Text('Cloche')),
        ),
      ),
    ));
    await tester.tap(find.text('Cloche'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pf-focus-ring')), findsNothing);
  });
  testWidgets('flèches : déplacent le focus, contour discret non jaune',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: PfAccessibilityScope(
        child: Scaffold(
          body: Column(
            children: [
              TextButton(onPressed: () {}, child: const Text('Un')),
              TextButton(onPressed: () {}, child: const Text('Deux')),
            ],
          ),
        ),
      ),
    ));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final first = FocusManager.instance.primaryFocus;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, isNot(same(first)));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, same(first));
    expect(PfFocusRing.color, isNot(const Color(0xFFFFD54F)));
  });

  testWidgets('champ de saisie : pas de contour en plus de sa bordure',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: PfAccessibilityScope(
        child: Scaffold(body: Center(child: TextField())),
      ),
    ));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pf-focus-ring')), findsNothing);
  });

  testWidgets('flèches gauche et droite : atteignent le menu, sans saut',
      (tester) async {
    Widget button(String label) =>
        TextButton(onPressed: () {}, child: Text(label));
    await tester.pumpWidget(MaterialApp(
      home: PfAccessibilityScope(
        child: Scaffold(
          body: Row(
            children: [
              SizedBox(
                width: 120,
                child: Column(children: [button('Menu')]),
              ),
              Expanded(
                child: FocusScope(
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: button('Haut'),
                      ),
                      const SizedBox(height: 200),
                      button('Fiche'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ));
    bool focused(String label) => Focus.of(
          tester.element(find.text(label)),
        ).hasPrimaryFocus;

    Focus.of(tester.element(find.text('Fiche'))).requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(focused('Haut'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(focused('Haut'), isTrue, reason: 'rien à droite : on reste');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(focused('Menu'), isTrue);
  });
}
