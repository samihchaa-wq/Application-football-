import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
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

  /// La page du maillot du club, déjà enregistré.
  Future<void> ouvre(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('kit-row-france')));
    await tester.pumpAndSettle();
  }

  Future<void> enregistre(WidgetTester tester) async {
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('club-kits-save')));
    await tester.pumpAndSettle();
  }

  testWidgets('l’administrateur renomme, recolore et ajoute un maillot',
      (tester) async {
    await pumpPage(tester);

    expect(find.text('Maillot 1'), findsOneWidget);
    await ouvre(tester);
    await tester.enterText(
      find.byKey(const ValueKey('kit-label-france')),
      'Rouge et noir',
    );
    await tester.tap(find.byKey(const ValueKey('kit-color-#D62828')));
    await enregistre(tester);
    expect(find.text('Maillot enregistré.'), findsOneWidget);
    // Le mot passe au-dessus du bouton du bas : on attend qu'il parte.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('club-kits-add')));
    await tester.pumpAndSettle();
    await enregistre(tester);
    expect(find.text('Maillot 2'), findsOneWidget);

    final saved = repository.saved!;
    expect(saved.first.label, 'Rouge et noir');
    expect(saved.first.toJson()['body'], '#D62828');
    expect(saved, hasLength(2));
    expect(saved.last.enabled, isTrue);
    expect(JerseyOption.france.label, 'Rouge et noir');
    expect(ClubKits.enabled, hasLength(2));
  });

  testWidgets('l’admin choisit le maillot par défaut', (tester) async {
    final base = ClubKits.defaultsFor().first.toJson();
    ClubKits.setFromJson([
      base,
      {...base, 'slot': 'kit_ext', 'label': 'Extérieur'},
    ]);
    await pumpPage(tester);
    NuitLigne ligne(String slot) =>
        tester.widget<NuitLigne>(find.byKey(ValueKey('kit-row-$slot')));
    expect(ligne('france').dit, 'Maillot par défaut');

    // Celui qui l'est déjà ne propose pas de le devenir.
    await ouvre(tester);
    expect(find.text('Mettre par défaut'), findsNothing);
    await tester.tap(find.byTooltip('Retour').last);
    await tester.pumpAndSettle();

    Future<void> met(String slot) async {
      await tester.tap(find.byKey(ValueKey('kit-row-$slot')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mettre par défaut'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    }

    await met('kit_ext');
    expect(
        [for (final k in repository.saved!) k.slot.id], ['kit_ext', 'france']);
    expect([for (final k in repository.saved!) k.label],
        ['Extérieur', base['label']]);
    expect(ClubKits.enabled.first.slot.id, 'kit_ext');
    expect(ligne('kit_ext').dit, 'Maillot par défaut');
    expect(ligne('france').dit, 'Proposé pour les matchs');
  });

  testWidgets('proposer de nouveau un maillot ne change pas celui par défaut',
      (tester) async {
    final base = ClubKits.defaultsFor().first.toJson();
    ClubKits.setFromJson([
      {...base, 'enabled': false},
      {...base, 'slot': 'kit_ext', 'label': 'Extérieur'},
    ]);
    await pumpPage(tester);
    await tester.tap(find.byKey(const ValueKey('kit-row-france')));
    await tester.pumpAndSettle();
    await tester
        .ensureVisible(find.byKey(const ValueKey('kit-enabled-france')));
    await tester.tap(find.byKey(const ValueKey('kit-enabled-france')));
    await tester.pumpAndSettle();
    await enregistre(tester);
    expect(ClubKits.enabled, hasLength(2));
    expect(ClubKits.enabled.first.slot.id, 'kit_ext');
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('l’admin peut choisir et enregistrer la couleur du gardien',
      (tester) async {
    await pumpPage(tester);
    await ouvre(tester);
    await tester.tap(find.byKey(const ValueKey('kit-goalkeeper')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('kit-color-#000000')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manches et col'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('kit-color-#FBE80C')));
    await enregistre(tester);

    final kit = repository.saved!.first;
    expect(kit.toJson()['goalkeeper_body'], '#000000');
    expect(kit.toJson()['goalkeeper_trim'], '#FBE80C');
    expect(kit.toJson()['body'], colorToHex(kit.body));
    expect(ClubKits.of(JerseyOption.france).goalkeeperBody, kit.goalkeeperBody);
  });

  testWidgets('quitter sans enregistrer demande une confirmation',
      (tester) async {
    await pumpPage(tester);
    final liste = find.text('Ajouter un maillot');
    Future<void> back() async {
      await tester.tap(find.byTooltip('Retour').last);
      await tester.pumpAndSettle();
    }

    await ouvre(tester);
    await back();
    expect(liste, findsOneWidget, reason: 'rien à perdre');

    await ouvre(tester);
    await tester.tap(find.byKey(const ValueKey('kit-color-#D62828')));
    await back();
    expect(find.text('Quitter sans enregistrer\u00A0?'), findsOneWidget);
    await tester.tap(find.text('Rester'));
    await tester.pumpAndSettle();
    await enregistre(tester);
    expect(liste, findsOneWidget, reason: 'tout est enregistré');
    expect(repository.saved!.first.toJson()['body'], '#D62828');
  });

  group('identité', () {
    const club = Club(
      id: 'club-1',
      name: 'FC Tests',
      shortName: 'FCT',
      inviteCode: 'ABCDEFGH',
      logoPath: 'club-logos/club-1/1.png',
    );
    final save = find.widgetWithText(NuitBouton, 'Enregistrer');

    setUp(() => repository.club = club);
    tearDown(ClubIdentity.reset);

    testWidgets('le nom du club est enregistré, le nom court est gardé',
        (tester) async {
      await pumpPage(tester);
      expect(save, findsNothing, reason: 'rien de modifié');
      await tester.enterText(
        find.byKey(const Key('club-settings-name')),
        'FC Renommé',
      );
      await tester.pump();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(repository.club!.name, 'FC Renommé');
      expect(repository.club!.shortName, 'FCT');
      expect(find.text('Nom du club enregistré.'), findsOneWidget);
    });

    testWidgets('un nom trop court est refusé sans appel au serveur',
        (tester) async {
      await pumpPage(tester);
      await tester.enterText(find.byKey(const Key('club-settings-name')), 'X');
      await tester.pump();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(repository.club!.name, 'FC Tests');
      expect(find.textContaining('ntre 2 et 80'), findsOneWidget);
    });

    testWidgets('retirer le logo rétablit l’écusson neutre', (tester) async {
      await pumpPage(tester);
      await tester.tap(find.byKey(const Key('club-logo-remove')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retirer l’écusson'));
      await tester.pumpAndSettle();
      expect(repository.club!.logoPath, isNull);
      expect(ClubIdentity.logoUrl, isNull);
      expect(find.byKey(const Key('club-logo-remove')), findsNothing);
    });

    testWidgets('aucun choix de couleur de club n’est proposé', (tester) async {
      await pumpPage(tester);
      expect(find.text('Couleur principale'), findsNothing);
      expect(find.text('Couleur secondaire'), findsNothing);
      expect(AppTheme.primary, AppTheme.defaultPrimary);
    });
  });

  testWidgets('les couleurs ont un nom pour un lecteur d’écran',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPage(tester);
    await ouvre(tester);
    expect(find.bySemanticsLabel('Rouge'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('#')), findsNothing);
    handle.dispose();
  });

  testWidgets('le modèle des joueurs ne change pas celui du gardien',
      (tester) async {
    await pumpPage(tester);
    await ouvre(tester);
    await tester.tap(find.byKey(const ValueKey('kit-pattern-stripes')));
    await tester.pumpAndSettle();
    await enregistre(tester);
    expect(repository.saved!.first.pattern, KitPattern.stripes);
    expect(repository.saved!.first.goalkeeperPattern, KitPattern.plain);
  });

  testWidgets('au moins un maillot doit rester proposé', (tester) async {
    await pumpPage(tester);
    await ouvre(tester);
    await tester.tap(find.byKey(const ValueKey('kit-enabled-france')));
    await tester.pumpAndSettle();
    expect(find.text('Garde au moins un maillot proposé.'), findsOneWidget);
    expect(repository.saved, isNull);
  });
  testWidgets('ajout et suppression conservent une tenue archivée',
      (tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const ValueKey('club-kits-add')));
    await tester.pumpAndSettle();
    await enregistre(tester);
    await tester.tap(find.text('Maillot 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer ce maillot'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer le maillot'));
    await tester.pumpAndSettle();

    expect(repository.saved, hasLength(2));
    expect(repository.saved!.last.archived, isTrue);
    expect(repository.saved!.last.enabled, isFalse);
    expect(ClubKits.enabled, hasLength(1));
    // Gardé pour les matchs déjà joués, mais plus montré nulle part.
    expect(find.text('Maillot 2'), findsNothing);
    expect(find.text('Maillots supprimés'), findsNothing);
  });
}

class _FakeClubRepository implements ClubRepository {
  List<ClubKit>? saved;
  Club? club;

  @override
  Future<Club> fetchMyClub() async => club ?? (throw StateError('illisible'));

  @override
  Future<Club> updateIdentity({
    required String name,
    required String shortName,
  }) async =>
      club = Club(
        id: club!.id,
        name: name,
        shortName: shortName,
        inviteCode: club!.inviteCode,
        logoPath: club!.logoPath,
      );

  @override
  Future<Club> removeLogo() async => club = Club(
        id: club!.id,
        name: club!.name,
        shortName: club!.shortName,
        inviteCode: club!.inviteCode,
      );

  @override
  String? logoUrl(Club club) =>
      club.logoPath == null ? null : 'https://exemple.test/${club.logoPath}';

  @override
  Future<List<ClubKit>> updateKits(List<ClubKit> kits) async {
    saved = kits;
    return kits;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
