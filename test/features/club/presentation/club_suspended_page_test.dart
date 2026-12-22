import 'package:petit_filet/core/widgets/support_contact.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/club/presentation/club_suspended_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(
  WidgetTester tester, {
  required bool admin,
  bool unpaid = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        isRealAdminProvider.overrideWithValue(admin),
        myClubAccessProvider.overrideWith(
          (ref) async => ClubAccess(suspended: true, unpaid: unpaid),
        ),
      ],
      child: const MaterialApp(home: ClubSuspendedPage()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('club suspendu : l’adresse pour régler l’abonnement est visible',
      (tester) async {
    await _pump(tester, admin: false);

    expect(find.byKey(const Key('club-suspended-title')), findsOneWidget);
    expect(
        find.text('Les données du club sont conservées. L’accès revient dès '
            'que l’abonnement est réglé.'),
        findsOneWidget);
    expect(find.text('contact@petitfilet.fr'), findsOneWidget);
    expect(find.byKey(const Key('support-contact-button')), findsOneWidget);
  });

  testWidgets('un joueur ne voit pas le bouton de paiement', (tester) async {
    await _pump(tester, admin: false);
    expect(find.byKey(const Key('club-pay-by-card')), findsNothing);
    // Il peut quand même vérifier si le club a rouvert.
    expect(find.text('Actualiser'), findsOneWidget);
  });

  testWidgets('l’admin d’un club suspendu peut payer par carte pour rouvrir',
      (tester) async {
    await _pump(tester, admin: true);
    expect(find.byKey(const Key('club-pay-by-card')), findsOneWidget);
    expect(find.byKey(const Key('club-suspended-refresh')), findsOneWidget);
  });

  testWidgets('club fermé par l’éditeur : payer n’est pas proposé',
      (tester) async {
    await _pump(tester, admin: true, unpaid: false);
    expect(find.byKey(const Key('club-pay-by-card')), findsNothing);
    expect(find.textContaining('abonnement'), findsNothing);
    expect(find.text('Écris-nous pour en savoir plus.'), findsOneWidget);
    expect(find.text('contact@petitfilet.fr'), findsOneWidget);
  });

  test('le lien d’écriture vise l’adresse de contact avec un objet', () {
    final uri = SupportContact.mailtoUri('Club suspendu : régler l’abonnement');
    expect(uri.scheme, 'mailto');
    expect(uri.path, 'contact@petitfilet.fr');
    expect(Uri.decodeComponent(uri.query),
        'subject=Club suspendu : régler l’abonnement');
  });
}
