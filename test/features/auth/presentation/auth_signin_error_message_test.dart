import 'dart:async';

import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

void main() {
  test('invalid_credentials code keeps the credential-specific message', () {
    expect(
      authSignInErrorMessage(
        const supabase.AuthException(
          'Invalid login credentials',
          statusCode: '400',
          code: 'invalid_credentials',
        ),
      ),
      'Connexion impossible. Vérifie ton identifiant et ton mot de passe.',
    );
  });

  test('legacy invalid-login message is recognized even without a code', () {
    expect(
      authSignInErrorMessage(
        const supabase.AuthException(
          'Invalid login credentials',
          statusCode: '400',
        ),
      ),
      'Connexion impossible. Vérifie ton identifiant et ton mot de passe.',
    );
  });

  test('timeout is reported as a temporary connection problem', () {
    expect(
      authSignInErrorMessage(TimeoutException('auth timed out')),
      'Connexion temporairement indisponible. Vérifie ta connexion et réessaie.',
    );
  });

  test('trop d’essais : on le dit, sans parler de panne réseau', () {
    final message = authSignInErrorMessage(
      const supabase.AuthException(
        'Too many requests',
        statusCode: '429',
        code: 'over_request_rate_limit',
      ),
    );
    expect(message, contains('Trop d’essais'));
  });

  test('e-mail non confirmé et captcha ont leur propre message', () {
    expect(
      authSignInErrorMessage(
        const supabase.AuthException(
          'Email not confirmed',
          statusCode: '400',
          code: 'email_not_confirmed',
        ),
      ),
      contains('pas encore confirmée'),
    );
    expect(
      authSignInErrorMessage(
        const supabase.AuthException(
          'captcha verification process failed',
          statusCode: '400',
          code: 'captcha_failed',
        ),
      ),
      contains('anti-robot'),
    );
  });

  test(
      'mauvais identifiants saisis avec une adresse e-mail : indice sur la confirmation',
      () {
    final message = authSignInErrorMessage(
      const supabase.AuthException(
        'Invalid login credentials',
        statusCode: '400',
        code: 'invalid_credentials',
      ),
      usedEmail: true,
    );
    expect(message, contains('une fois confirmée'));
  });

  test('changement de mot de passe : la vraie cause est dite', () {
    expect(
      passwordChangeErrorMessage(
        const supabase.AuthException(
          'Password is known to be weak and easy to guess',
          statusCode: '422',
          code: 'weak_password',
        ),
      ),
      contains('fuites'),
    );
    expect(
      passwordChangeErrorMessage(
        const supabase.AuthException(
          'AAL2 session is required',
          statusCode: '401',
          code: 'insufficient_aal',
        ),
      ),
      contains('double authentification'),
    );
    expect(
      passwordChangeErrorMessage(
        const supabase.AuthException(
          'Too many requests',
          statusCode: '429',
          code: 'over_request_rate_limit',
        ),
      ),
      contains('Trop d’essais'),
    );
    expect(
      passwordChangeErrorMessage(TimeoutException('x')),
      contains('ne répond pas'),
    );
  });

  test('ancien mot de passe : « incorrect » seulement si c’est vrai', () {
    expect(
      currentPasswordErrorMessage(
        const supabase.AuthException(
          'Invalid login credentials',
          statusCode: '400',
          code: 'invalid_credentials',
        ),
      ),
      'Mot de passe actuel incorrect.',
    );
    expect(
      currentPasswordErrorMessage(TimeoutException('x')),
      isNot('Mot de passe actuel incorrect.'),
    );
  });
}
