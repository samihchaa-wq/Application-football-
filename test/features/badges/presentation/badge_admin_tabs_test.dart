import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_admin_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/nuit/gestes_nuit.dart';

const _commonBadge = BadgeDef(
  code: 'goals_all_time__1',
  name: 'Buteur',
  description: 'Badge commun',
  emoji: '⚽',
  imageUrl: null,
  color: '#123456',
  family: 'joueur',
  kind: 'tier',
  category: 'all_time',
  metric: 'goals_all_time',
  threshold: 1,
  sortOrder: 1,
);

const _roleBadge = BadgeDef(
  code: 'role_goalkeeper',
  name: 'Gardien',
  description: 'Badge de rôle visible',
  emoji: '🧤',
  imageUrl: null,
  color: '#123456',
  family: 'joueur',
  kind: 'custom',
  category: 'all_time',
  metric: null,
  threshold: null,
  sortOrder: 2,
);

const _mysteryBadge = BadgeDef(
  code: 'custom_clutch_1',
  name: 'Clutch',
  description: 'Badge mystère',
  emoji: '🏅',
  imageUrl: null,
  color: '#F97316',
  family: 'joueur',
  kind: 'custom',
  category: 'faits_de_jeu',
  metric: null,
  threshold: null,
  sortOrder: 3,
  autoRule: 'clutch',
);

const _manualMysteryBadge = BadgeDef(
  code: 'custom_la_glissade_1',
  name: 'La glissade',
  description: 'Badge mystère manuel',
  emoji: '🏅',
  imageUrl: null,
  color: '#F97316',
  family: 'joueur',
  kind: 'custom',
  category: 'faits_de_jeu',
  metric: null,
  threshold: null,
  sortOrder: 5,
);

const _secretBadge = BadgeDef(
  code: 'secret_test',
  name: 'Secret',
  description: 'Badge secret',
  emoji: '❓',
  imageUrl: null,
  color: '#F97316',
  family: 'joueur',
  kind: 'tier',
  category: 'faits_de_jeu',
  metric: 'secret_metric',
  threshold: 1,
  sortOrder: 4,
  secret: true,
  auto: true,
);

void main() {
  testWidgets('le menu badges est séparé en trois sections', (tester) async {
    tester.view.physicalSize = const Size(1200, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          badgeCatalogProvider.overrideWith(
            (ref) async => const [
              _commonBadge,
              _roleBadge,
              _mysteryBadge,
              _secretBadge,
              _manualMysteryBadge,
            ],
          ),
        ],
        child: const MaterialApp(home: BadgeAdminPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mystères'), findsOneWidget);
    expect(find.text('Communs'), findsOneWidget);
    expect(find.text('Créer'), findsOneWidget);

    // L'onglet Mystères est volontairement le premier et donc sélectionné
    // au chargement : ceux qu'on décerne soi-même, puis les automatiques.
    double haut(String mot) => tester.getTopLeft(find.text(mot)).dy;
    final auto = haut('Décernés automatiquement');
    expect(haut('À décerner toi-même'), lessThan(haut('La glissade')));
    expect(haut('La glissade'), lessThan(auto));
    expect(haut('Clutch'), greaterThan(auto));
    expect(haut('Secret'), greaterThan(auto));
    expect(find.text('Buteur'), findsNothing);
    expect(find.text('Gardien'), findsNothing);

    await tester.tap(find.text('Communs'));
    await tester.pumpAndSettle();

    expect(find.text('Buteur'), findsOneWidget);
    expect(find.text('Gardien'), findsOneWidget);
    expect(find.text('Clutch'), findsNothing);
    expect(find.text('Secret'), findsNothing);
    expect(find.text('La glissade'), findsNothing);
    expect(find.text('À décerner toi-même'), findsNothing);

    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();

    expect(find.text('Image'), findsOneWidget);
    expect(find.text('Texte'), findsOneWidget);
    expect(find.text('Nom du badge'), findsOneWidget);
    expect(find.text('Description'), findsOneWidget);
    expect(find.text('Créer le badge'), findsOneWidget);

    // Un badge commencé ne se perd pas sans prévenir, même vu un autre onglet.
    await tester.enterText(
      champ('Nom du badge'),
      'Fair-play',
    );
    await tester.tap(find.text('Communs'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans créer le badge\u00A0?'), findsOneWidget);
  });

  testWidgets('lecteur d’écran : les onglets sont nommés, le choisi est dit',
      (tester) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(1200, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          badgeCatalogProvider.overrideWith(
            (ref) async => const [_manualMysteryBadge],
          ),
        ],
        child: const MaterialApp(home: BadgeAdminPage()),
      ),
    );
    await tester.pumpAndSettle();

    for (final (mot, choisi) in [
      ('Mystères', true),
      ('Communs', false),
      ('Créer', false),
    ]) {
      expect(
        tester.getSemantics(find.text(mot)),
        isSemantics(isButton: true, isSelected: choisi),
        reason: mot,
      );
    }
    semantics.dispose();
  });
}
