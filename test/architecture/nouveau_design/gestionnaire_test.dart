// Les photos d'aujourd'hui : l'espace du gestionnaire de Petit Filet.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/data/platform_repository.dart';
import 'package:petit_filet/features/platform/data/platform_services_repository.dart';
import 'package:petit_filet/features/platform/domain/platform_services.dart';
import 'package:petit_filet/features/platform/domain/platform_snapshot.dart';
import 'package:petit_filet/features/platform/presentation/platform_control_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'package:petit_filet/core/nuit/nuit.dart';

import 'accueil_outils.dart' show onEst;
import 'photo_outils.dart';

class _Controller extends AuthController {
  _Controller() : super(_Repository()) {
    state = const AuthState(
      isLoading: false,
      hasSession: true,
      needsClub: true,
    );
  }
}

class _Repository implements AuthRepository {
  @override
  bool get hasSession => true;
  @override
  bool get currentUserHasNoClub => true;

  @override
  Future<bool> isPlatformOperator() async => false;
  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();
  @override
  Future<AuthProfile?> fetchProfile({bool retryAfterSignIn = false}) async =>
      null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _la = DateTime.utc(2026, 12, 24, 9, 30);
DateTime _j(int n) => _la.add(Duration(days: n));

PlatformTeam _abonne(
        String id, String nom, int du, int joueurs, double v, int matchs) =>
    PlatformTeam(
        id: id,
        name: nom,
        status: 'active',
        subscriptionStatus: 'active',
        createdAt: _j(-400),
        currentPeriodEnd: _j(du),
        nextDueAt: _j(du),
        members: joueurs + 4,
        players: joueurs,
        matches: matchs,
        visitsPerDay: v,
        visits30d: (v * 30).round(),
        people7d: 9,
        lastVisitOn: _j(-1),
        lastPaymentOn: _j(du - 365),
        basePriceCents: 7900,
        amountDueCents: 7900,
        paidCents: 7900);

final _instantane = PlatformSnapshot(
  fetchedAt: _la,
  teams: [
    PlatformTeam(
        id: 'essai',
        name: 'AS Montcornu',
        status: 'active',
        subscriptionStatus: 'trialing',
        createdAt: _j(-25),
        trialEndsAt: _j(5),
        nextDueAt: _j(5),
        members: 22,
        players: 18,
        matches: 4,
        paidCents: 0,
        visitsPerDay: 6.5,
        visits30d: 160,
        people7d: 15,
        lastVisitOn: _la,
        basePriceCents: 7900,
        amountDueCents: 7900),
    _abonne('esv', 'Étoile Sportive de Valbrume-Tilleuls', 22, 25, 8.2, 31),
    _abonne('fc', 'FC Hautefeuille', 200, 21, 2.1, 22),
    PlatformTeam(
        id: 'us',
        name: 'US Brèvecombe',
        status: 'suspended',
        subscriptionStatus: 'past_due',
        createdAt: _j(-500),
        members: 16,
        players: 14,
        matches: 19,
        visitsPerDay: 0,
        visits30d: 0,
        people7d: 0,
        basePriceCents: 7900,
        amountDueCents: 7900,
        paidCents: 7900),
  ],
  totals: const PlatformTotals(
      clubs: 4,
      trialing: 1,
      paying: 2,
      suspended: 1,
      new30d: 1,
      trialsEnding7d: 1,
      due30d: 2,
      due30dCents: 15800,
      members: 92,
      players: 78,
      visitsToday: 12,
      people7d: 33,
      collectedTotalCents: 23700,
      toDelete90d: 0),
  health: PlatformHealth(
      checkedAt: _la,
      failedJobs: 0,
      failedPush: 0,
      sentPush: 14,
      databaseBytes: 48 * 1048576,
      storageBytes: 210 * 1048576,
      lastBackupAt: _la.subtract(const Duration(hours: 6))),
);

ServiceReport _ok(Map<String, dynamic> d) =>
    ServiceReport(status: ServiceStatus.ok, data: d);

final _services = PlatformServices(fetchedAt: _la, reports: {
  'brevo': _ok({
    'sent_today': 12,
    'daily_limit': 300,
    'sent_14d': 86,
    'delivered_14d': 84,
    'hard_bounces_14d': 2,
    'soft_bounces_14d': 0,
    'spam_14d': 0,
    'plan_type': 'free'
  }),
  'site': _ok({'http_status': 200, 'latency_ms': 120}),
  'cloudflare': _ok({
    'zone_status': 'active',
    'plan': 'Free',
    'certificate_expires_at': '2027-02-16T13:31:04Z',
    'dmarc_policy': 'none',
    'dmarc_checked': true
  }),
  'domain': _ok({'expires_at': '2027-11-18T11:43:30Z'}),
  'stripe': _ok({
    'live': true,
    'failed_payments': 0,
    'pending_cents': 7764,
    'available_cents': 0,
    'active_subscriptions': 2,
    'disputes': 0
  }),
  'github': _ok({
    'last_commit_at': '2026-12-24T07:30:00Z',
    'last_commit_message': 'Correction du calendrier',
    'open_pulls': 1
  }),
  'gmail': const ServiceReport(
      status: ServiceStatus.notConfigured, message: 'Gmail : pas encore relié'),
});

/// Un jour où tout est réglé : un seul club, à jour.
final _calme = PlatformSnapshot(
  fetchedAt: _la,
  teams: [_instantane.teams[2]],
  totals: const PlatformTotals(
      clubs: 4,
      trialing: 0,
      paying: 4,
      suspended: 0,
      trialsEnding7d: 0,
      due30d: 0,
      due30dCents: 0,
      members: 92,
      players: 78,
      visitsToday: 12,
      people7d: 33),
  health: _instantane.health,
);

Future<dynamic> _rpcCalme(String nom, Map<String, dynamic> p) async =>
    nom == 'platform_payment_alerts'
        ? {
            'alerts': const [],
            'stripe': {'events_7d': 3, 'failures_7d': 0},
            'card_payments_7d': const [],
            'pending_invoices': 0,
            'pending_credit_notes': 0,
          }
        : _rpc(nom, p);

Future<dynamic> _rpc(String nom, Map<String, dynamic> p) async => switch (nom) {
      'platform_club_billing' when p.containsValue('essai') => {
          'base_price_cents': 7900,
          'amount_due_cents': 7900,
          'subscription_status': 'trialing',
          'trial_ends_at': '2026-12-29T10:00:00Z',
          'suspension_on': '2026-12-29T00:00:00Z',
        },
      'platform_club_billing' when p.containsValue('us') => {
          'base_price_cents': 7900,
          'amount_due_cents': 7900,
          'subscription_status': 'past_due',
          'auto_suspended_at': '2026-09-20T00:00:00Z',
          'contact': {'name': 'Yanis Costa', 'email': 'contact@example.com'},
          'admins': [
            {'name': 'Yanis Costa', 'email': 'contact@example.com'}
          ],
          'payments': [
            {
              'id': 'p3',
              'amount_cents': 7900,
              'method': 'virement',
              'received_on': '2025-09-20',
              'invoice_number': 'PF-2025-0002',
              'invoice_status': 'issued'
            }
          ],
        },
      'platform_club_billing' => {
          'base_price_cents': 7900,
          'amount_due_cents': 7900,
          'subscription_status': 'active',
          'current_period_end': '2027-01-15T10:00:00Z',
          'suspension_on': '2027-01-15T00:00:00Z',
          'contact': {
            'name': 'Franck Morel',
            'email': 'contact@example.com',
            'phone': '01 23 45 67 89'
          },
          'admins': [
            {'name': 'Franck Morel', 'email': 'contact@example.com'}
          ],
          'payments': [
            {
              'id': 'p1',
              'amount_cents': 7900,
              'method': 'carte',
              'received_on': '2026-01-15',
              'period_end': '2027-01-15T10:00:00Z',
              'stripe_fee_cents': 136,
              'stripe_receipt_url': 'https://example.com/recu',
              'refundable_by_card': true,
              'invoice_number': 'PF-2026-0001',
              'invoice_status': 'issued'
            }
          ],
        },
      'platform_payment_alerts' => {
          'alerts': [
            {
              'id': 'a1',
              'kind': 'payment_failed',
              'club_name': 'US Brèvecombe',
              'amount_cents': 7900,
              'message': 'La carte a été refusée.'
            }
          ],
          'stripe': {
            'events_7d': 3,
            'failures_7d': 0,
            'last_event_at': '2026-12-22T10:00:00Z',
            'last_livemode': true
          },
          'card_payments_7d': const [],
          'pending_invoices': 1,
          'pending_credit_notes': 0
        },
      'platform_ledger' => {
          'from': p['p_from'],
          'to': p['p_to'],
          'entries': [
            {
              'kind': 'payment',
              'id': 'p2',
              'day': '2026-12-12',
              'club_id': 'fc',
              'club_name': 'FC Hautefeuille',
              'amount_cents': 7900,
              'method': 'carte',
              'fee_cents': 136,
              'refunded_cents': 0,
              'document_status': 'pending'
            },
            {
              'kind': 'gift',
              'id': 'g1',
              'day': '2026-12-03',
              'club_id': 'essai',
              'club_name': 'AS Montcornu',
              'amount_cents': 0,
              'label': 'club pilote',
              'period_label': '15 j d’essai en plus, jusqu’au 29/12/2026'
            }
          ],
          'totals': {
            'collected_cents': 7900,
            'refunded_cents': 0,
            'fees_cents': 136,
            'net_cents': 7764,
            'payments': 1,
            'refunds': 0,
            'gifts': 1,
            'by_method': {'carte': 7900}
          }
        },
      'platform_billing_settings' => {
          'base_price_cents': 7900,
          'trial_days': 30
        },
      'platform_list_invoices' when NouveauDesign.actif => [
          for (final (id, n, b, club) in [
            ('f1', null, 'buyer_address', 'FC Hautefeuille'),
            (
              'f3',
              'PF-2026-0001',
              null,
              'Étoile Sportive de Valbrume-Tilleuls'
            ),
            ('f4', 'PF-2025-0002', null, 'US Brèvecombe'),
          ])
            {
              'id': id,
              'club_id': 'fc',
              'status': n == null ? 'pending' : 'issued',
              'number': n,
              'issued_on': n == null ? null : '2026-12-13',
              'amount_cents': 7900,
              'received_on': '2026-12-12',
              'buyer_name': club,
              'blocker': b,
            },
        ],
      'platform_invoice_settings' => {'ready': false},
      _ => const [],
    };

/// La police des petits filtres, que l'essai ne trouve pas tout seul.
Widget _police(Widget page) => Builder(
    builder: (c) => ChipTheme(
        data: ChipTheme.of(c)
            .copyWith(labelStyle: Theme.of(c).textTheme.labelLarge),
        child: page));

Future<void> _nouveau(
  WidgetTester t,
  Future<void> Function([double h, _Cas cas]) ouvre,
  Future<void> Function(Finder f) touche,
) async {
  Finder rub(String nom) =>
      find.descendant(of: find.byType(NuitMenu), matching: find.text(nom));
  await ouvre(1900);
  await photo(t, 'gest-accueil');
  await touche(find.text('Paiement en échec'));
  await photo(t, 'gest-alerte');
  expect(
    find.textContaining('elle disparaîtra de la liste.'),
    findsOneWidget,
  );
  await ouvre(1100);
  await touche(rub('Services'));
  await photo(t, 'gest-services');
  await touche(find.byKey(const Key('cockpit-service-mail')));
  await photo(t, 'gest-mails');
  await touche(rub('Clubs'));
  await photo(t, 'gest-clubs');
  await touche(find.text('Trier par'));
  await photo(t, 'gest-tri');
  await ouvre(1100);
  await touche(rub('Risques'));
  await photo(t, 'gest-risques');
  await touche(rub('Plus'));
  await photo(t, 'gest-plus');
  await touche(find.text('Réglages'));
  await photo(t, 'gest-reglages');
  await touche(find.text('Modifier l’offre'));
  await photo(t, 'gest-offre');
  await touche(find.text('Annuler').last);
  await touche(find.text('Compléter mes coordonnées'));
  await photo(t, 'gest-coordonnees');
  await ouvre(1900);
  await touche(rub('Plus'));
  await touche(find.text('Caisse'));
  await photo(t, 'gest-caisse');
  await touche(rub('Clubs'));
  await touche(find.text('Étoile Sportive de Valbrume-Tilleuls'));
  await photo(t, 'gest-club');
  for (final (b, n) in [
    ('Noter un paiement reçu', 'gest-paie'),
    ('Offrir une période', 'gest-offrir'),
    ('Tarif et note', 'gest-tarif'),
    ('Adresse de facturation', 'gest-adresse'),
    ('Suspendre l’accès', 'gest-suspendre'),
    ('15 janvier 2026', 'gest-paiement'),
  ]) {
    await touche(find.text(b).last);
    await photo(t, n);
    if (n == 'gest-offrir') feuilleBoutons(t, 399);
    if (n == 'gest-tarif' || n == 'gest-adresse') feuilleBoutons(t, 341);
    if (n == 'gest-paiement') {
      expect(find.textContaining('le 15 janvier 2026.'), findsOneWidget);
      expect(find.text('Reçu de la carte'), findsOneWidget);
      await touche(find.text('Rembourser'));
      await photo(t, 'gest-rembourse');
      expect(find.text('Autre'), findsNothing);
      await t.enterText(find.byType(EditableText).first, '500');
      await touche(find.text('Rembourser').last);
      await photo(t, 'gest-rembourse-trop');
    }
    await touche(find.text('Annuler').last);
  }
  for (final (club, n) in [
    ('AS Montcornu', 'gest-essai'),
    ('US Brèvecombe', 'gest-suspendu'),
  ]) {
    await ouvre(1900);
    await touche(rub('Clubs'));
    await touche(find.text(club));
    await photo(t, n);
    final essai = n == 'gest-essai';
    await touche(
      find.text(essai ? 'Prolonger l’essai' : 'Rouvrir l’accès').last,
    );
    await photo(t, essai ? 'gest-prolonger' : 'gest-rouvrir');
  }
  for (final (cas, n, mot) in [
    (_Cas.calme, 'gest-calme', 'Rien à traiter'),
    (_Cas.muets, 'gest-muets', 'Services'),
    (_Cas.refuse, 'gest-refuse', 'Accès réservé au gestionnaire'),
    (_Cas.panne, 'gest-panne', 'Données indisponibles'),
  ]) {
    await ouvre(cas == _Cas.calme ? 1900 : 845, cas);
    if (cas == _Cas.muets) {
      await touche(rub('Services'));
      // Jamais de faux chiffre : seule la base répond encore.
      expect(find.text('Indisponible'), findsNWidgets(5));
    }
    expect(find.text(mot), findsWidgets);
    await photo(t, n);
  }
}

/// Ce que répond le serveur.
enum _Cas { normal, calme, muets, refuse, panne }

void main() {
  photographie('gestionnaire', (t) async {
    onEst(_la);
    Future<void> ouvre([double h = 845, _Cas cas = _Cas.normal]) async {
      final rpc = cas == _Cas.calme ? _rpcCalme : _rpc;
      telephone(t, h);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(appli(_police(const PlatformControlPage()), reglages: [
        authControllerProvider.overrideWith((ref) => _Controller()),
        platformSnapshotProvider.overrideWith(
          (ref) async => switch (cas) {
            _Cas.refuse => throw const PlatformAccessDenied(),
            _Cas.panne => throw Exception('panne'),
            _Cas.calme => _calme,
            _ => _instantane,
          },
        ),
        platformServicesProvider.overrideWith(
          (ref) async => cas == _Cas.muets
              ? PlatformServices(fetchedAt: _la, reports: const {})
              : _services,
        ),
        platformBillingRepositoryProvider
            .overrideWithValue(PlatformBillingRepository(rpc)),
        invoiceRepositoryProvider.overrideWithValue(InvoiceRepository(
            rpc: rpc, selectClubInvoices: () async => const [])),
      ]));
      await attends(t);
    }

    Future<void> touche(Finder f) async {
      await t.ensureVisible(f);
      await attends(t, 2);
      await t.tap(f);
      await attends(t);
    }

    if (NouveauDesign.actif) return _nouveau(t, ouvre, touche);
    await ouvre();
    await photo(t, 'gest-accueil');
    await ouvre(3000);
    await photo(t, 'gest-accueil-long');
    await ouvre(1500);
    await touche(find.byIcon(Icons.widgets_outlined));
    await photo(t, 'gest-services');
    await touche(find.byKey(const Key('cockpit-service-mail')));
    await photo(t, 'gest-mails');
    await touche(find.byIcon(Icons.groups_outlined));
    await photo(t, 'gest-clubs');
    await touche(find.byIcon(Icons.warning_amber_outlined));
    await photo(t, 'gest-risques');
    await touche(find.byIcon(Icons.more_horiz));
    await photo(t, 'gest-plus');
    await touche(find.byKey(const Key('cockpit-more-cash')));
    await photo(t, 'gest-caisse');
    await touche(find.byIcon(Icons.more_horiz));
    await touche(find.byKey(const Key('cockpit-more-settings')));
    await photo(t, 'gest-reglages');
    await ouvre(2600);
    await touche(find.byIcon(Icons.groups_outlined));
    await touche(find.text('Étoile Sportive de Valbrume-Tilleuls'));
    await photo(t, 'gest-club');
  });
}
