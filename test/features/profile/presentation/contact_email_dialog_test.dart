import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/auth/data/account_email_repository.dart';
import 'package:petit_filet/features/profile/presentation/profile_page.dart';

import '../../../core/nuit/gestes_nuit.dart';

/// L'adresse e-mail permet de reprendre le compte : pour la choisir, il faut
/// le mot de passe actuel, pas seulement un téléphone resté connecté.
void main() {
  late _FakeAccountEmail repository;

  setUp(() => repository = _FakeAccountEmail());

  Future<void> pumpDialog(
    WidgetTester tester, {
    String? confirmed,
    String? pending,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountEmailRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          home: const Scaffold(body: SizedBox()),
        ),
      ),
    );
    // Ouverte comme dans l'appli : elle se ferme une fois le lien parti.
    showDialog<void>(
      context: tester.element(find.byType(SizedBox).first),
      builder: (_) => Material(
        child: ContactEmailDialog(
          confirmedEmail: confirmed,
          pendingEmail: pending,
        ),
      ),
    ).ignore();
    await tester.pumpAndSettle();
  }

  final email = champ('Adresse e-mail');
  final password = find.byKey(const Key('contact-email-password'));

  Future<void> send(WidgetTester tester) async {
    await tester.tap(find.textContaining('nvoyer le lien'));
    await tester.pumpAndSettle();
  }

  testWidgets('première adresse : rien ne part sans le mot de passe actuel',
      (tester) async {
    await pumpDialog(tester);
    await tester.enterText(email, 'karim@exemple.fr');
    await send(tester);
    expect(find.text('Saisis ton mot de passe actuel.'), findsOneWidget);
    expect(repository.requests, isEmpty);

    await tester.enterText(password, 'MonMotDePasse1');
    await send(tester);
    expect(repository.requests, [('karim@exemple.fr', 'MonMotDePasse1')]);
    expect(find.byType(ContactEmailDialog), findsNothing);
  });

  testWidgets('lien perdu : renvoyé à l’adresse en attente sans rien demander',
      (tester) async {
    await pumpDialog(tester, pending: 'karim@exemple.fr');
    expect(password, findsNothing);
    await send(tester);
    expect(repository.requests, [('karim@exemple.fr', null)]);
  });

  testWidgets('corriger l’adresse en attente redemande le mot de passe',
      (tester) async {
    await pumpDialog(tester, pending: 'karin@exemple.fr');
    await tester.enterText(email, 'karim@exemple.fr');
    await tester.pump();
    expect(password, findsOneWidget);
  });

  testWidgets('même adresse que celle du compte : le dire au lieu d’envoyer',
      (tester) async {
    await pumpDialog(tester, confirmed: 'karim@exemple.fr');
    await tester.enterText(email, ' Karim@Exemple.fr ');
    await tester.enterText(password, 'MonMotDePasse1');
    await send(tester);
    expect(find.text('C’est déjà l’adresse de ton compte.'), findsOneWidget);
    expect(repository.requests, isEmpty);
  });

  testWidgets('mauvais mot de passe : dit sous le bon champ', (tester) async {
    repository.error = UserFacingError('Mot de passe actuel incorrect.');
    await pumpDialog(tester, confirmed: 'karim@exemple.fr');
    await tester.enterText(email, 'autre@exemple.fr');
    await tester.enterText(password, 'Faux');
    await send(tester);
    expect(find.text('Mot de passe actuel incorrect.'), findsOneWidget);
    expect(find.text('Envoyer le lien'), findsOneWidget);
  });
}

class _FakeAccountEmail implements AccountEmailRepository {
  final requests = <(String, String?)>[];
  Object? error;

  @override
  Future<void> requestConfirmation(
    String email, {
    String? currentPassword,
  }) async {
    if (error != null) throw error!;
    requests.add((email, currentPassword));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
