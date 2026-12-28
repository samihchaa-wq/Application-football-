import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every team-facing presentation scaffold has a way out', () {
    final featureRoot = Directory('lib/features');
    expect(featureRoot.existsSync(), isTrue);

    final offenders = <String>[];
    final checked = <String>[];

    final dartFiles = featureRoot
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

    for (final file in dartFiles) {
      final path = file.path.replaceAll('\\', '/');

      // Authentication screens deliberately stay outside this contract:
      // /matches is not a usable home destination before authentication.
      if (path.contains('/features/auth/')) continue;

      // The operator console is deliberately outside the team application.
      // Operators may have no team, so /matches is not a valid home for them.
      // Its own home navigation is exercised in platform_control_page_test.
      if (path ==
              'lib/features/platform/presentation/platform_control_page.dart' ||
          path ==
              'lib/features/platform/presentation/platform_control_nuit.dart') {
        continue;
      }

      // Only presentation-layer widgets that own a Scaffold are full-screen
      // surfaces. Embedded tabs/panels inherit the parent page header.
      if (!path.contains('/presentation/')) continue;

      final source = file.readAsStringSync();
      if (!source.contains('Scaffold(')) continue;

      checked.add(path);
      // La barre commune, la page ou la fiche de match : elles portent la
      // flèche retour. Le bilan et la cérémonie, en plein écran, ont leur croix.
      final sort = const [
        'PfAppBar(',
        'NuitPage(',
        'FicheNuit(',
        "context.go('/')",
        'maybePop()',
      ].any(source.contains);
      if (!sort) {
        offenders.add(path);
      }
    }

    expect(
      checked,
      isNotEmpty,
      reason: 'Le contrat doit réellement inspecter les pages de présentation.',
    );
    expect(
      offenders,
      isEmpty,
      reason: 'Toute page authentifiée qui possède son propre Scaffold doit '
          'permettre d’en sortir (flèche retour ou croix). '
          'Pages non conformes: '
          '${offenders.join(', ')}',
    );
  });
}
