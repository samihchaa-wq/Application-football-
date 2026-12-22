import 'dart:typed_data';

import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/billing/domain/invoice.dart';
import 'package:petit_filet/features/billing/presentation/club_invoices_list.dart';
import 'package:petit_filet/features/billing/presentation/platform_invoices_section.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/domain/platform_cash.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Invoice invoice({
  String id = 'inv-1',
  String? number = 'PF-2027-0001',
  String? blocker,
}) =>
    Invoice.fromJson({
      'id': id,
      'club_id': 'club-a',
      'status': number == null ? 'pending' : 'issued',
      'number': number,
      'issued_on': number == null ? null : '2027-01-05',
      'amount_cents': 7900,
      'payment_method': 'cheque',
      'received_on': '2027-01-04',
      'period_start': '2027-01-04',
      'period_end': '2028-01-04',
      'description': 'Abonnement annuel',
      'seller': {'name': 'Vendeur EI', 'siret': '12345678900012'},
      'buyer_name': 'Club Alpha',
      'buyer_address': number == null ? null : '2 place du Stade',
      'blocker': blocker,
    });

class _Saved {
  final files = <String>[];
  Future<void> call(Uint8List bytes, String name, String mime) async =>
      files.add(name);
}

void main() {
  testWidgets('l’admin du club télécharge sa facture', (tester) async {
    final saved = _Saved();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubSubscriptionProvider.overrideWith((ref) async => null),
          clubInvoicesProvider.overrideWith((ref) async => [invoice()]),
          clubCreditNotesProvider
              .overrideWith((ref) async => const <CreditNote>[]),
        ],
        child: MaterialApp(
          home: Scaffold(body: ClubInvoicesList(save: saved.call)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('PF-2027-0001 · 79,00 €'), findsOneWidget);
    await tester.tap(find.byTooltip('Télécharger la facture'));
    await tester.runAsync(() => Future<void>.delayed(
          const Duration(milliseconds: 500),
        ));
    await tester.pumpAndSettle();
    expect(saved.files, ['facture-PF-2027-0001.pdf']);
  });

  testWidgets('un club remboursé trouve son avoir sous ses factures',
      (tester) async {
    final saved = _Saved();
    final calls = <String>[];
    final repository = InvoiceRepository(
      rpc: (name, params) async {
        calls.add(name);
        return [
          {
            'id': 'av-1',
            'number': 'AV-2027-0001',
            'issued_on': '2027-02-01',
            'refunded_on': '2027-02-01',
            'amount_cents': 7900,
            'method': 'carte',
            'reason': 'Geste commercial',
            'invoice_number': 'PF-2027-0001',
            'buyer_name': 'Club Alpha',
            'buyer_address': '2 place du Stade',
            'seller': {'name': 'Vendeur EI', 'siret': '12345678900012'},
          },
        ];
      },
      selectClubInvoices: () async => const [],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          invoiceRepositoryProvider.overrideWithValue(repository),
          clubSubscriptionProvider.overrideWith((ref) async => null),
          clubInvoicesProvider.overrideWith((ref) async => [invoice()]),
        ],
        child: MaterialApp(
          home: Scaffold(body: ClubInvoicesList(save: saved.call)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, ['get_my_club_credit_notes']);
    expect(find.text('Avoir AV-2027-0001 · 79,00 €'), findsOneWidget);
    expect(
      find.text('Remboursement du 01/02/2027, facture PF-2027-0001'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Télécharger l’avoir'));
    await tester.runAsync(() => Future<void>.delayed(
          const Duration(milliseconds: 500),
        ));
    await tester.pumpAndSettle();
    expect(saved.files, ['avoir-AV-2027-0001.pdf']);
  });

  testWidgets('avoirs injoignables : les factures restent lisibles',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubSubscriptionProvider.overrideWith((ref) async => null),
          clubInvoicesProvider.overrideWith((ref) async => [invoice()]),
          clubCreditNotesProvider.overrideWith(
            (ref) async => throw StateError('coupure'),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: ClubInvoicesList())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('PF-2027-0001 · 79,00 €'), findsOneWidget);
    expect(
      find.text('Impossible de charger les avoirs pour le moment.'),
      findsOneWidget,
    );
  });

  testWidgets('sans facture, le club voit une explication', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubSubscriptionProvider.overrideWith((ref) async => null),
          clubInvoicesProvider.overrideWith((ref) async => []),
          clubCreditNotesProvider
              .overrideWith((ref) async => const <CreditNote>[]),
        ],
        child: const MaterialApp(home: Scaffold(body: ClubInvoicesList())),
      ),
    );
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Aucune facture pour l’instant'), findsOneWidget);
  });

  testWidgets('payé sans adresse : on la demande, sans « Aucune facture »',
      (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: ClubInvoicesList()),
        ),
        GoRoute(
          path: '/admin/club',
          builder: (_, state) =>
              Scaffold(body: Text('Réglages ${state.uri.queryParameters}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubSubscriptionProvider.overrideWith(
            (ref) async => ClubSubscription.fromJson({
              'state': 'active',
              'invoice_needs_address': true,
            }),
          ),
          clubInvoicesProvider.overrideWith((ref) async => []),
          clubCreditNotesProvider
              .overrideWith((ref) async => const <CreditNote>[]),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('il manque l’adresse postale du club'),
        findsOneWidget);
    expect(find.textContaining('Aucune facture'), findsNothing);

    await tester.tap(find.byKey(const Key('club-invoice-add-address')));
    await tester.pumpAndSettle();
    expect(find.text('Réglages {rubrique: contact}'), findsOneWidget);
  });

  testWidgets(
      'l’éditeur voit ses factures en attente, saisit l’adresse et exporte',
      (tester) async {
    final calls = <String>[];
    final saved = _Saved();
    final repository = InvoiceRepository(
      rpc: (name, params) async {
        calls.add(name);
        return null;
      },
      selectClubInvoices: () async => const [],
    );
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          invoiceRepositoryProvider.overrideWithValue(repository),
          platformInvoiceSettingsProvider.overrideWith(
            (ref) async => const InvoiceSettings(
              sellerName: '',
              sellerAddress: '',
              siret: '',
              contactEmail: '',
              ready: false,
            ),
          ),
          platformInvoicesProvider.overrideWith(
            (ref) async => [
              invoice(id: 'p1', number: null, blocker: 'buyer_address'),
              invoice(),
            ],
          ),
          platformCreditNotesProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlatformInvoicesSection(save: saved.call),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Incomplètes'), findsOneWidget);
    expect(find.text('En attente (1)'), findsOneWidget);
    expect(
        find.textContaining('En attente de l’adresse du club'), findsOneWidget);
    // Rien n'est prêt : pas de bouton d'émission.
    expect(find.byKey(const Key('platform-invoices-issue')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('platform-invoice-buyer-p1')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('platform-invoice-buyer-address')),
      '2 place du Stade, 31150 Bruguières',
    );
    await tester.tap(find.byKey(const Key('platform-invoice-buyer-save')));
    await tester.pumpAndSettle();
    expect(calls, contains('platform_set_club_billing_details'));

    await tester.tap(find.byKey(const Key('platform-invoices-export')));
    await tester.pumpAndSettle();
    expect(saved.files, ['livre-des-recettes.csv']);
  });

  testWidgets('livre des recettes : jamais sans les remboursements',
      (tester) async {
    final saved = _Saved();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          platformInvoicesProvider.overrideWith((ref) async => [invoice()]),
          platformCreditNotesProvider
              .overrideWith((ref) async => throw Exception('panne')),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlatformInvoicesSection(
                save: saved.call,
                showSeller: false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('platform-invoices-export')));
    await tester.pumpAndSettle();
    expect(saved.files, isEmpty);
    expect(find.text('L’export n’a pas pu être préparé.'), findsOneWidget);
  });
}
