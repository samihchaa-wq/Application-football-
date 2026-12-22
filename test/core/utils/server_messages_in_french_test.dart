import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('aucun message anglais du serveur ne s’affiche', () {
    final raised = RegExp(
      "raise\\s+exception\\s+'((?:[^']|'')*)'",
      caseSensitive: false,
    );
    final messages = <String>{
      for (final file
          in Directory('supabase/migrations').listSync().whereType<File>())
        for (final match in raised.allMatches(file.readAsStringSync()))
          match.group(1)!.replaceAll("''", "'"),
    };
    expect(messages.length, greaterThan(300));

    final shown = {
      for (final message in messages)
        message: humanizeError(
          PostgrestException(message: message, code: 'P0001'),
        ),
    }..removeWhere((_, text) => looksFrench(text));
    expect(shown, isEmpty);
  });

  test('l’admin sait quoi faire quand l’effectif a bougé', () {
    for (final message in [
      'Composition zones conflict with presence or convocation decisions',
      'Every eligible participant must appear exactly once',
    ]) {
      expect(
        humanizeError(PostgrestException(message: message, code: '22023')),
        startsWith('L’effectif a changé entre-temps.'),
      );
    }
  });

  test('un message court en français reste affiché tel quel', () {
    for (final message in [
      'Compte introuvable.',
      'Club inconnu.',
      'Connexion requise.',
      'Match annulé.',
    ]) {
      expect(humanizeError(PostgrestException(message: message)), message);
    }
  });
}
