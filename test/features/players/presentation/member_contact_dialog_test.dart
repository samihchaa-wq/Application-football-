import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/players/presentation/member_contact_dialog.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';

Future<void> _open(WidgetTester tester, PrivateDetails initial) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showMemberContactDialog(
            context,
            memberName: 'Hugo',
            initial: initial,
          ),
          child: const Text('ouvrir'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la saisie ne propose que le téléphone', (tester) async {
    await _open(tester, const PrivateDetails(phone: '0611223344'));
    expect(find.byKey(const Key('member-contact-phone')), findsOneWidget);
    expect(find.textContaining('naissance'), findsNothing);
    // Même promesse que sur le profil du membre.
    expect(find.textContaining('Visible seulement par'), findsOneWidget);
  });
}
