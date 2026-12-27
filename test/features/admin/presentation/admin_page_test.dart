import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:petit_filet/features/admin/presentation/admin_page.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/players/data/member_contacts_repository.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Écran Administration, avec un faux dépôt : les comptes rangés par statut,
/// les actions sur un compte et leur confirmation, la saison ouverte.
void main() {
  late _FakeAdminRepository repository;
  late _FakeRosterRepository roster;
  late _FakeMemberContacts contacts;
  late _FakeInbox inbox;

  setUp(() {
    inbox = _FakeInbox();
    repository = _FakeAdminRepository();
    roster = _FakeRosterRepository();
    contacts = _FakeMemberContacts();
  });

  Future<void> pumpAdmin(
    WidgetTester tester, {
    Widget home = const AdminPage(),
  }) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            (ref) => _SignedInAdminController(_FakeAuthRepository()),
          ),
          adminRepositoryProvider.overrideWithValue(repository),
          clubRepositoryProvider.overrideWithValue(_FakeClubRepository()),
          rosterRepositoryProvider.overrideWithValue(roster),
          memberContactsRepositoryProvider.overrideWithValue(contacts),
          notificationInboxRepositoryProvider.overrideWithValue(inbox),
        ],
        child: MaterialApp(home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> confirmDialog(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Confirmer'));
    await tester.pumpAndSettle();
  }

  testWidgets('range les comptes validés et ceux en attente', (tester) async {
    repository.profiles = [
      _profile('admin-1', 'Samih', status: 'active', role: 'admin'),
      _profile('p-1', 'Karim', status: 'active'),
      _profile('p-2', 'Maxime', status: 'pending'),
    ];

    await pumpAdmin(tester);

    // Des inscriptions attendent : l'écran s'ouvre sur « En attente ».
    expect(find.text('Maxime Test'), findsOneWidget);
    expect(find.text('Karim'), findsNothing);
    expect(find.text('Valider ce compte'), findsOneWidget);

    await tester.tap(find.text('Validés'));
    await tester.pumpAndSettle();

    expect(find.text('Karim'), findsOneWidget);
    expect(find.text('Samih'), findsOneWidget);
    expect(find.text('Maxime'), findsNothing);
  });

  testWidgets(
      '« Nouveau compte en attente » devient lu ici, et à chaque compte',
      (tester) async {
    repository.profiles = [_profile('p-2', 'Maxime', status: 'pending')];
    await pumpAdmin(tester);
    expect(inbox.marked, [
      ['admin_pending_signup'],
    ]);

    // Compte validé (ou autre inscription reçue) pendant que la page est
    // ouverte : la notification arrivée entre-temps est lue elle aussi.
    repository.profiles = [_profile('p-2', 'Maxime', status: 'active')];
    ProviderScope.containerOf(tester.element(find.byType(AdminPage)))
        .invalidate(adminDashboardProvider);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1));
    expect(inbox.marked, hasLength(2));
  });

  testWidgets('sans inscription en attente, l’écran s’ouvre sur les validés',
      (tester) async {
    repository.profiles = [_profile('p-1', 'Karim', status: 'active')];

    await pumpAdmin(tester);

    expect(find.text('Karim'), findsOneWidget);
    expect(find.text('En attente'), findsOneWidget);
  });

  testWidgets('lecteur d’écran : « Valider » et « Refuser » disent quel compte',
      (tester) async {
    final semantics = tester.ensureSemantics();
    repository.profiles = [_profile('p-2', 'Maxime', status: 'pending')];

    await pumpAdmin(tester);
    await tester.tap(find.textContaining('En attente'));
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(find.text('Valider ce compte')),
      matchesSemantics(
        label: 'Valider le compte de Maxime Test',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
        // Annoncé aussi quand on y arrive avec Tab.
        isFocusable: true,
        hasFocusAction: true,
      ),
    );
    expect(
      find.bySemanticsLabel('Refuser et supprimer le compte de Maxime Test'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets(
      'deux comptes en attente au même prénom se distinguent par leur nom',
      (tester) async {
    repository.profiles = [
      _profile('p-2', 'Lina', status: 'pending', lastName: 'Martin'),
      _profile('p-3', 'Lina', status: 'pending', lastName: 'Durand'),
    ];

    await pumpAdmin(tester);
    await tester.tap(find.textContaining('En attente'));
    await tester.pumpAndSettle();

    expect(find.text('Lina Martin'), findsOneWidget);
    expect(find.text('Lina Durand'), findsOneWidget);
  });

  testWidgets('l’administration retrouve les deux onglets d’AS Grinta',
      (tester) async {
    repository.profiles = [
      _profile('p-1', 'Karim', status: 'active'),
      _profile('p-2', 'Maxime', status: 'pending'),
    ];

    await pumpAdmin(tester);

    expect(find.text('Effectif'), findsOneWidget);
    expect(find.text('Validés'), findsOneWidget);
    expect(find.text('En attente (1)'), findsOneWidget);
    expect(find.text('Membres'), findsNothing);
    expect(find.text('Comptes'), findsNothing);
  });

  testWidgets('une fiche de compte reprend les actions visibles d’AS Grinta',
      (tester) async {
    repository.profiles = [_profile('p-1', 'Karim', status: 'active')];
    roster.seasonId = 's-1';
    await pumpAdmin(tester);

    // Une fiche repliée ne présente que le nom et le portrait.
    expect(find.text('Karim'), findsOneWidget);
    expect(find.text('Rôle'), findsNothing);
    await tester.tap(find.text('Karim'));
    await tester.pumpAndSettle();

    for (final label in [
      'Prénom',
      'Identifiant',
      'Rattachement',
      'Rôle',
      'Photo',
      'Mot de passe',
      'Archiver',
      'Supprimer',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    for (final role in [
      'role-effectif',
      'role-admin',
      'role-gardien',
      'role-coach',
    ]) {
      expect(find.byKey(ValueKey(role)), findsOneWidget);
    }
  });

  testWidgets('l’admin saisit le téléphone d’un membre', (tester) async {
    repository.profiles = [_profile('p-1', 'Karim', status: 'active')];
    roster.seasonId = 's-1';
    contacts.byProfile['p-1'] = const PrivateDetails(phone: '0611223344');
    await pumpAdmin(tester);

    await tester.tap(find.text('Karim'));
    await tester.pumpAndSettle();
    expect(find.text('Coordonnées'), findsOneWidget);
    expect(find.text('0611223344'), findsOneWidget);

    final row = find.ancestor(
      of: find.text('Coordonnées'),
      matching: find.byType(Row),
    );
    final edit = find.descendant(
      of: row.first,
      matching: find.widgetWithText(FilledButton, 'Modifier'),
    );
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.text('Coordonnées de Karim'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('member-contact-phone')),
      '07 00 00 00 01',
    );
    await tester.tap(find.byKey(const Key('member-contact-save')));
    await tester.pumpAndSettle();

    expect(contacts.saved, [('p-1', '07 00 00 00 01')]);
    expect(find.text('07 00 00 00 01'), findsOneWidget);
  });

  testWidgets('annonce l’absence de compte en attente', (tester) async {
    repository.profiles = [_profile('p-1', 'Karim', status: 'active')];

    await pumpAdmin(tester);
    await tester.tap(find.textContaining('En attente'));
    await tester.pumpAndSettle();

    expect(find.text('Aucun compte en attente.'), findsOneWidget);
  });

  testWidgets('archiver un compte demande confirmation puis l’enregistre',
      (tester) async {
    repository.profiles = [_profile('p-1', 'Karim', status: 'active')];

    await pumpAdmin(tester);
    await tester.tap(find.text('Karim'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Archiver'));
    await tester.pumpAndSettle();
    expect(find.text('Archiver ce compte\u00A0?'), findsOneWidget);

    // Annuler ne change rien.
    await tester.tap(find.widgetWithText(TextButton, 'Annuler'));
    await tester.pumpAndSettle();
    expect(repository.statusChanges, isEmpty);

    await tester.tap(find.text('Archiver'));
    await confirmDialog(tester);

    expect(repository.statusChanges, [('p-1', 'archived')]);
    expect(find.text('Compte archivé.'), findsOneWidget);
    // Le tableau est relu après l'action.
    expect(repository.dashboardLoads, 2);
  });

  testWidgets('refuser un compte en attente le supprime après confirmation',
      (tester) async {
    repository.profiles = [_profile('p-2', 'Maxime', status: 'pending')];

    await pumpAdmin(tester);
    await tester.tap(find.textContaining('En attente'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Refuser et supprimer'));
    await tester.pumpAndSettle();
    expect(find.text('Refuser et supprimer ce compte\u00A0?'), findsOneWidget);
    await confirmDialog(tester);

    expect(repository.deletedAccounts, ['p-2']);
    expect(find.text('Compte supprimé.'), findsOneWidget);
  });

  group('valider un membre déjà saisi dans l’effectif', () {
    RosterPlayer fiche(String id, String firstName, [String lastName = '']) =>
        RosterPlayer(
          id: id,
          firstName: firstName,
          lastName: lastName,
          isGoalkeeper: false,
          isCoach: false,
          isActive: true,
          linkedProfileId: null,
          linkedProfileName: null,
          linkedProfileUsername: null,
        );

    Future<void> openDialog(
        WidgetTester tester, List<RosterPlayer> players) async {
      repository.profiles = [
        _profile('p-2', 'Kévin', lastName: 'Petit', status: 'pending'),
      ];
      roster
        ..seasonId = 's-1'
        ..players = players;
      await pumpAdmin(tester);
      await tester.tap(find.textContaining('En attente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Valider ce compte'));
      await tester.pumpAndSettle();
    }

    testWidgets('sa fiche est déjà choisie : pas de doublon', (tester) async {
      await openDialog(tester, [fiche('f-1', 'kevin'), fiche('f-2', 'Hugo')]);
      expect(find.textContaining('vérifie que c’est la bonne personne'),
          findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Valider'));
      await tester.pumpAndSettle();
      expect(repository.validations, [('p-2', 'f-1')]);
    });

    testWidgets('deux fiches possibles ou un autre nom : rien n’est choisi',
        (tester) async {
      for (final players in [
        [fiche('f-1', 'Kévin'), fiche('f-2', 'Kévin')],
        [fiche('f-1', 'Kévin', 'Martin')],
        [fiche('f-1', 'Hugo')],
      ]) {
        repository.validations.clear();
        await openDialog(tester, players);
        expect(find.text('Aucune : nouvelle fiche'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Valider'));
        await tester.pumpAndSettle();
        expect(repository.validations, [('p-2', null)]);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('un joueur retiré de l’effectif a sa propre rubrique',
      (tester) async {
    RosterPlayer fiche(String name, {required bool isActive}) => RosterPlayer(
          id: name,
          firstName: name,
          lastName: '',
          isGoalkeeper: false,
          isCoach: false,
          isActive: isActive,
          linkedProfileId: null,
          linkedProfileName: null,
          linkedProfileUsername: null,
        );
    roster
      ..seasonId = 's-1'
      ..players = [
        fiche('Nino', isActive: false),
        fiche('Paul', isActive: true),
      ];

    await pumpAdmin(tester);

    final tops = [
      for (final text in [
        'Dans l’effectif, sans compte',
        'Paul',
        'Hors effectif, sans compte',
        'Nino',
      ])
        tester.getTopLeft(find.text(text)).dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('une action refusée par le serveur est signalée', (tester) async {
    repository.profiles = [_profile('p-1', 'Karim', status: 'active')];
    repository.failStatusChange = true;

    await pumpAdmin(tester);
    await tester.tap(find.text('Karim'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archiver'));
    await confirmDialog(tester);

    expect(repository.statusChanges, [('p-1', 'archived')]);
    expect(find.text('Compte archivé.'), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('son propre compte ne propose aucune action', (tester) async {
    repository.profiles = [
      _profile('admin-1', 'Samih', status: 'active', role: 'admin'),
    ];

    await pumpAdmin(tester);
    await tester.tap(find.text('Samih'));
    await tester.pumpAndSettle();

    expect(find.text('Toi'), findsNothing);
    expect(find.text('Archiver'), findsNothing);
    expect(find.text('Supprimer'), findsNothing);
  });

  testWidgets('un échec de chargement propose de réessayer', (tester) async {
    repository.failDashboard = true;

    await pumpAdmin(tester);
    expect(
      find.textContaining('Impossible de charger l’administration'),
      findsOneWidget,
    );

    repository.failDashboard = false;
    repository.profiles = [_profile('p-1', 'Karim', status: 'active')];
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();

    expect(find.text('Karim'), findsOneWidget);
  });

  testWidgets('le lien d’inscription est copié pour être partagé',
      (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await pumpAdmin(tester);
    await tester.tap(find.text('Lien d’inscription'));
    await tester.pumpAndSettle();

    expect(copied, isNotNull);
    // Le lien mène à l'inscription, avec le code du club déjà rempli.
    expect(copied, endsWith('#/auth/register?code=ABCDEFGH'));
    expect(copied, isNot(contains('AS-Grinta')));
    expect(
      find.textContaining('Lien d’inscription copié'),
      findsOneWidget,
    );
    // La copie du lien est visible dans le presse-papiers, sans révéler
    // l'invitation du club dans le bandeau.
    expect(find.textContaining('ABCDEFGH'), findsNothing);
  });

  testWidgets('la page Saison distincte montre la saison ouverte',
      (tester) async {
    repository.seasons = const [
      AdminSeasonItem(id: 's-1', name: '2025-2026', status: 'archived'),
      AdminSeasonItem(id: 's-2', name: '2026-2027', status: 'open'),
    ];

    await pumpAdmin(tester, home: const AdminSeasonPage());

    expect(find.text('Saison 2026-2027'), findsOneWidget);
    expect(find.text('Finir la saison'), findsOneWidget);
    expect(find.text('Créer une saison'), findsNothing);
  });

  testWidgets('sans saison ouverte, la page Saison propose d’en créer une',
      (tester) async {
    repository.seasons = const [
      AdminSeasonItem(id: 's-1', name: '2025-2026', status: 'archived'),
    ];

    await pumpAdmin(tester, home: const AdminSeasonPage());

    expect(find.text('Créer une saison'), findsOneWidget);
    expect(find.text('Finir la saison'), findsNothing);
  });

  group('cycle de la saison', () {
    const open = [
      AdminSeasonItem(id: 's-2', name: '2026-2027', status: 'open'),
    ];

    testWidgets('finir la saison demande une confirmation puis l’archive',
        (tester) async {
      repository.seasons = open;
      await pumpAdmin(tester, home: const AdminSeasonPage());

      await tester.tap(find.widgetWithText(OutlinedButton, 'Finir la saison'));
      await tester.pumpAndSettle();
      expect(find.text('Finir la saison\u00A0?'), findsOneWidget);
      expect(repository.seasonStatusChanges, isEmpty);

      await tester.tap(find.widgetWithText(FilledButton, 'Finir la saison'));
      await tester.pumpAndSettle();

      expect(repository.seasonStatusChanges, [('s-2', 'archived')]);
    });

    testWidgets('match pas terminé : bouton grisé avec la raison',
        (tester) async {
      repository.seasons = open;
      repository.seasonMatchStates = [
        {'status': 'a_venir', 'result_validated_at': null},
      ];
      await pumpAdmin(tester, home: const AdminSeasonPage());

      final button = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Finir la saison'),
      );
      expect(button.onPressed, isNull);
      expect(
          find.byKey(const ValueKey('season-archive-blocker')), findsOneWidget);
    });

    testWidgets('annuler la confirmation laisse la saison ouverte',
        (tester) async {
      repository.seasons = open;
      await pumpAdmin(tester, home: const AdminSeasonPage());

      await tester.tap(find.widgetWithText(OutlinedButton, 'Finir la saison'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect(repository.seasonStatusChanges, isEmpty);
      expect(find.text('Saison 2026-2027'), findsOneWidget);
    });

    testWidgets('un refus du serveur est signalé et la saison reste ouverte',
        (tester) async {
      repository.seasons = open;
      repository.failSeasonChange = true;
      await pumpAdmin(tester, home: const AdminSeasonPage());

      await tester.tap(find.widgetWithText(OutlinedButton, 'Finir la saison'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Finir la saison'));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Saison 2026-2027'), findsOneWidget);
    });
  });

  group('nouveau design', () {
    setUp(() => NouveauDesign.regle(actif: true));
    tearDown(() => NouveauDesign.regle(actif: false));

    testWidgets('chaque membre a sa page, et la quitte s’il est supprimé',
        (tester) async {
      repository.profiles = [
        _profile('p-1', 'Karim', status: 'active'),
        _profile('p-2', 'Émile', status: 'active'),
      ];
      roster.seasonId = 's-1';
      contacts.byProfile['p-1'] = const PrivateDetails(phone: '0611223344');
      await pumpAdmin(tester);

      await tester.enterText(find.byType(TextField), 'emi');
      await tester.pump();
      expect(find.text('Émile'), findsOneWidget);
      expect(find.text('Karim'), findsNothing);
      await tester.enterText(find.byType(TextField), '');
      await tester.pump();

      await tester.tap(find.text('Karim'));
      await tester.pumpAndSettle();
      expect(find.text('Appeler'), findsOneWidget);

      await tester.tap(find.text('Téléphone'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('member-contact-phone')),
        '07 00 00 00 01',
      );
      await tester.tap(find.byKey(const Key('member-contact-save')));
      await tester.pumpAndSettle();
      expect(contacts.saved, [('p-1', '07 00 00 00 01')]);

      await tester.tap(find.text('Archiver le compte'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NuitBouton, 'Annuler'));
      await tester.pumpAndSettle();
      expect(repository.statusChanges, isEmpty);

      await tester.tap(find.text('Supprimer le compte'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NuitBouton, 'Supprimer le compte'));
      await tester.pumpAndSettle();
      expect(repository.deletedAccounts, ['p-1']);
      expect(find.text('Chercher un joueur'), findsOneWidget);
    });

    testWidgets('refuser une demande la supprime après confirmation',
        (tester) async {
      repository.profiles = [_profile('p-2', 'Maxime', status: 'pending')];
      await pumpAdmin(tester);
      await tester.tap(find.text('Refuser et supprimer'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Refuser et supprimer'),
        ),
      );
      await tester.pumpAndSettle();
      expect(repository.deletedAccounts, ['p-2']);
    });

    testWidgets('un joueur sans compte a sa page lui aussi', (tester) async {
      repository.profiles = [_profile('p-1', 'Karim', status: 'active')];
      roster
        ..seasonId = 's-1'
        ..players = const [
          RosterPlayer(
            id: 'f-1',
            firstName: 'Samba',
            lastName: '',
            isGoalkeeper: true,
            isCoach: false,
            isActive: true,
            linkedProfileId: null,
            linkedProfileName: null,
            linkedProfileUsername: null,
          ),
        ];
      await pumpAdmin(tester);
      expect(find.text('Dans l’effectif, sans compte'), findsOneWidget);
      expect(find.text('Hors de l’effectif'), findsOneWidget);
      await tester.tap(find.text('Samba'));
      await tester.pumpAndSettle();
      expect(find.text('Relier à un compte'), findsOneWidget);
      expect(find.byKey(const ValueKey('role-admin')), findsNothing);
    });
  });
}

AdminProfileItem _profile(
  String id,
  String firstName, {
  required String status,
  String role = 'pronostiqueur',
  String lastName = 'Test',
}) =>
    AdminProfileItem(
      id: id,
      firstName: firstName,
      lastName: lastName,
      surnom: '',
      username: firstName.toLowerCase(),
      passwordSet: true,
      role: role,
      status: status,
    );

class _FakeRosterRepository implements RosterRepository {
  String? seasonId;
  List<RosterPlayer> players = const [];

  @override
  Future<String?> openSeasonId() async => seasonId;

  @override
  Future<List<RosterPlayer>> fetchRoster(String seasonId) async => players;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeInbox implements NotificationInboxRepository {
  final marked = <List<String>>[];

  @override
  Future<int> markReadFor(List<String> kinds, {String? matchId}) async {
    marked.add(kinds);
    return 1;
  }

  @override
  Future<int> unreadCount() async => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAdminRepository implements AdminRepository {
  List<AdminProfileItem> profiles = const [];
  List<AdminSeasonItem> seasons = const [];
  bool failDashboard = false;
  bool failStatusChange = false;
  int dashboardLoads = 0;
  final statusChanges = <(String, String)>[];
  final deletedAccounts = <String>[];
  final validations = <(String, String?)>[];
  final seasonStatusChanges = <(String, String)>[];
  bool failSeasonChange = false;
  List<Map<String, dynamic>> seasonMatchStates = const [];

  @override
  Future<List<Map<String, dynamic>>> fetchSeasonMatchStates(
    String seasonId,
  ) async =>
      seasonMatchStates;

  @override
  Future<void> setSeasonStatus(String seasonId, String status) async {
    seasonStatusChanges.add((seasonId, status));
    if (failSeasonChange) throw StateError('refus du serveur');
  }

  @override
  Future<void> validateProfile(
    String profileId, {
    String? seasonPlayerId,
  }) async =>
      validations.add((profileId, seasonPlayerId));

  @override
  Future<AdminDashboardData> fetchDashboard() async {
    dashboardLoads += 1;
    if (failDashboard) throw StateError('réseau indisponible');
    final open = seasons.where((season) => season.status == 'open');
    return AdminDashboardData(
      profiles: profiles,
      seasons: seasons,
      openSeasonId: open.isEmpty ? null : open.first.id,
    );
  }

  @override
  Future<List<AdminHistoricalPlayer>> fetchHistoricalPlayers() async =>
      const [];

  @override
  Future<void> updateProfileStatus(String profileId, String status) async {
    statusChanges.add((profileId, status));
    if (failStatusChange) throw StateError('refus du serveur');
  }

  @override
  Future<void> deleteAccount(String userId) async {
    deletedAccounts.add(userId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SignedInAdminController extends AuthController {
  _SignedInAdminController(super.repository) {
    state = const AuthState(
      isLoading: false,
      isAuthenticated: true,
      hasSession: true,
      profile: AuthProfile(
        id: 'admin-1',
        firstName: 'Samih',
        lastName: 'Test',
        role: AuthRole.admin,
        isGoalkeeper: false,
        isActive: true,
        mustChangePassword: false,
      ),
    );
  }
}

class _FakeAuthRepository implements AuthRepository {
  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  final _events = StreamController<supabase.AuthState>.broadcast();

  @override
  Stream<supabase.AuthState> get authStateChanges => _events.stream;

  @override
  bool get hasSession => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeClubRepository implements ClubRepository {
  @override
  Future<Club> fetchMyClub() async => const Club(
        id: 'club-1',
        name: 'FC Tests',
        shortName: 'FCT',
        inviteCode: 'ABCDEFGH',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMemberContacts implements MemberContactsRepository {
  final byProfile = <String, PrivateDetails>{};
  final saved = <(String, String?)>[];

  @override
  Future<Map<String, PrivateDetails>> fetchClubContacts() async =>
      Map.of(byProfile);

  @override
  Future<PrivateDetails> saveForMember(
    String profileId,
    PrivateDetails details,
  ) async {
    saved.add((profileId, details.phone));
    byProfile[profileId] = details;
    return details;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
