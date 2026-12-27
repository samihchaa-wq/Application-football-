import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/features/admin/presentation/club_kits_page.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _FakeClubRepository repository;

  setUp(() => repository = _FakeClubRepository());
  tearDown(ClubKits.reset);

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clubRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: ClubKitsPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('l’administrateur renomme, recolore et retire un maillot',
      (tester) async {
    await pumpPage(tester);

    expect(find.text('Maillot 1'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('kit-label-france')),
      'Rouge et noir',
    );
    await tester.tap(find.byKey(const ValueKey('kit-body-france-#D62828')));
    await tester.tap(find.byKey(const ValueKey('club-kits-add')));
    await tester.pumpAndSettle();
    expect(find.text('Maillot 2'), findsOneWidget);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('club-kits-save')));
    await tester.pumpAndSettle();

    final saved = repository.saved!;
    expect(saved.first.label, 'Rouge et noir');
    expect(saved.first.toJson()['body'], '#D62828');
    expect(saved, hasLength(2));
    expect(saved.last.enabled, isTrue);
    expect(JerseyOption.france.label, 'Rouge et noir');
    expect(ClubKits.enabled, hasLength(2));
    expect(find.text('Maillots enregistrés.'), findsOneWidget);
  });

  testWidgets('l’admin peut choisir et enregistrer la couleur du gardien',
      (tester) async {
    await pumpPage(tester);
    await tester.tap(
      find.byKey(const ValueKey('kit-goalkeeper-body-france-#000000')),
    );
    // Une action d'utilisateur par frame : reconstruire les callbacks
    // de la deuxième couleur sur le maillot déjà modifié.
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('kit-goalkeeper-trim-france-#FBE80C')),
    );
    await tester.tap(find.byKey(const ValueKey('club-kits-save')));
    await tester.pumpAndSettle();

    final kit = repository.saved!.first;
    expect(kit.toJson()['goalkeeper_body'], '#000000');
    expect(kit.toJson()['goalkeeper_trim'], '#FBE80C');
    expect(kit.toJson()['body'], colorToHex(kit.body));
    expect(ClubKits.of(JerseyOption.france).goalkeeperBody, kit.goalkeeperBody);
  });

  testWidgets('quitter sans enregistrer demande une confirmation',
      (tester) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clubRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ClubKitsPage()),
              ),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
    );
    Future<void> open() async {
      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();
    }

    Future<void> back() async {
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await open();
    await back();
    expect(find.text('Ouvrir'), findsOneWidget, reason: 'rien à perdre');

    await open();
    await tester.tap(find.byKey(const ValueKey('kit-body-france-#D62828')));
    await back();
    expect(find.text('Quitter sans enregistrer\u00A0?'), findsOneWidget);
    await tester.tap(find.text('Continuer la saisie'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('club-kits-save')));
    await tester.pumpAndSettle();
    await back();
    expect(find.text('Ouvrir'), findsOneWidget, reason: 'tout est enregistré');
  });

  testWidgets('les couleurs ont un nom pour un lecteur d’écran',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPage(tester);
    expect(find.bySemanticsLabel('Couleur du maillot : rouge'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('#')), findsNothing);
    handle.dispose();
  });

  testWidgets('la tenue sur les photos est toujours automatique',
      (tester) async {
    await pumpPage(tester);
    // L'explication n'est plus affichée en permanence : elle est derrière le « i ».
    expect(find.textContaining('s’ajoute automatiquement'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('kits-info')));
    await tester.pumpAndSettle();
    expect(find.textContaining('s’ajoute automatiquement'), findsOneWidget);
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dress-players')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('kit-pattern-france')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rayures verticales').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('club-kits-save')));
    await tester.tap(find.byKey(const ValueKey('club-kits-save')));
    await tester.pumpAndSettle();
    // La colonne de compatibilité peut rester false en base : l'affichage
    // automatique du maillot ne dépend plus de ce réglage historique.
    expect(repository.saved!.first.pattern, KitPattern.stripes);
    expect(repository.saved!.first.goalkeeperPattern, KitPattern.plain);
  });

  testWidgets('au moins un maillot doit rester proposé', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const ValueKey('kit-enabled-france')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('club-kits-save')));
    await tester.pumpAndSettle();

    expect(repository.saved, isNull);
    expect(find.text('Au moins un maillot doit être proposé.'), findsOneWidget);
  });
  testWidgets('ajout et suppression conservent une tenue archivée',
      (tester) async {
    await pumpPage(tester);
    expect(find.byKey(const ValueKey('kit-label-france')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('club-kits-add')));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.tap(find.text('Supprimer ce maillot').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('club-kits-save')));
    await tester.pumpAndSettle();

    expect(repository.saved, hasLength(2));
    expect(repository.saved!.last.archived, isTrue);
    expect(repository.saved!.last.enabled, isFalse);
    expect(ClubKits.enabled, hasLength(1));
    expect(find.text('Maillots archivés'), findsOneWidget);
  });
}

class _FakeClubRepository implements ClubRepository {
  List<ClubKit>? saved;

  @override
  Future<List<ClubKit>> updateKits(List<ClubKit> kits) async {
    saved = kits;
    return kits;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
