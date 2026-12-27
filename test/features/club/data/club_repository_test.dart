import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('fonctionnalités reçues du serveur', () {
    test('une réponse absente, partielle ou mal typée est refusée', () {
      for (final value in <Object?>[
        null,
        [],
        {},
        {'badges': true},
        {for (final module in ClubModule.values) module.key: 'true'},
      ]) {
        expect(() => ClubModules.fromJson(value), throwsFormatException);
      }
    });

    test('les sept réglages sont lus sans réactiver ceux coupés', () {
      final values = {
        for (final module in ClubModule.values)
          module.key: module != ClubModule.predictions,
      };
      final modules = ClubModules.fromJson(values);
      expect(modules.isEnabled(ClubModule.predictions), isFalse);
      expect(modules.isEnabled(ClubModule.badges), isTrue);
    });

    test('l’état de remplacement ne rend aucune option disponible', () {
      const modules = ClubModules.allDisabled();
      for (final module in ClubModule.values) {
        expect(modules.isEnabled(module), isFalse);
      }
    });
  });
  group('code d’invitation', () {
    test('les espaces, tirets et minuscules sont tolérés à la saisie', () {
      expect(normalizeInviteCode(' abcd-efgh '), 'ABCDEFGH');
      expect(normalizeInviteCode('ab cd ef gh'), 'ABCDEFGH');
    });

    test('seuls 8 caractères sans 0, 1, I ni O sont acceptés', () {
      expect(inviteCodePattern.hasMatch('ABCDEFGH'), isTrue);
      expect(inviteCodePattern.hasMatch('AB23CD45'), isTrue);
      expect(inviteCodePattern.hasMatch('ABCDEFG'), isFalse);
      expect(inviteCodePattern.hasMatch('ABCDEFG0'), isFalse);
      expect(inviteCodePattern.hasMatch('ABCDEFG1'), isFalse);
    });
  });

  group('lien d’inscription', () {
    test('il ouvre la page d’inscription avec le code du club', () {
      expect(
        buildInviteLink('ABCDEFGH', publicAppUrl: 'https://exemple.test/app/'),
        'https://exemple.test/app/#/auth/register?code=ABCDEFGH',
      );
    });

    test('une adresse sans barre finale donne le même lien', () {
      expect(
        buildInviteLink('ABCDEFGH', publicAppUrl: 'https://exemple.test/app'),
        'https://exemple.test/app/#/auth/register?code=ABCDEFGH',
      );
    });
  });

  test('un code dont la date est passée est reconnu comme expiré', () {
    Club club(String? end) => Club.fromJson({
          'id': 'c1',
          'name': 'FC Test',
          'invite_code': 'ABCD2345',
          'invite_code_expires_at': end,
        });
    final now = DateTime.utc(2026, 12, 22, 12);
    expect(club('2026-12-21T12:00:00Z').inviteCodeIsExpired(now), isTrue);
    expect(club('2026-12-23T12:00:00Z').inviteCodeIsExpired(now), isFalse);
    expect(club(null).inviteCodeIsExpired(now), isFalse);
  });

  test('un téléphone mal réglé ne décide pas de la fin du code', () {
    addTearDown(ServerClock.reset);
    final telephone = DateTime.now();
    // Le téléphone a deux jours de retard sur le serveur.
    ServerClock.calibrate(
      serverNow: telephone.add(const Duration(days: 2)),
      sentAt: telephone,
      receivedAt: telephone,
    );
    final club = Club.fromJson({
      'id': 'c1',
      'name': 'FC Test',
      'invite_code': 'ABCD2345',
      'invite_code_expires_at':
          telephone.add(const Duration(days: 1)).toUtc().toIso8601String(),
    });
    expect(club.inviteCodeIsExpired(), isTrue);
  });
}
