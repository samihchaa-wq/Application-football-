import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/formation_pitch_editor.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/nuit/gestes_nuit.dart';

const _longName = 'Jean-Philippe';

final _places = formationForCode('4-2-1-3').slots;

void main() {
  Future<void> pose(
    WidgetTester tester, {
    double largeur = 393,
    Map<String, (String, Color)> passages = const {},
  }) async {
    await vraiePolice(tester);
    tester.view.physicalSize = Size(largeur, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final terrain = _entry(_longName, _places.first.position);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: JeuNuit(
              equipe: EquipeNuit(
                places: _places,
                onze: formationEntriesBySlot(_places, [terrain]),
                banc: [_entry('Abdel Philippe', null), _entry('Samih', null)],
                live: ReperesLive(passages: passages),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('la pastille indique « passage.série », terrain et banc',
      (tester) async {
    await pose(tester, passages: {
      'p-$_longName': ('1.1', Colors.white),
      'p-Samih': ('2.0', Colors.white),
    });
    expect(find.text('1.1'), findsOneWidget);
    expect(find.text('2.0'), findsOneWidget);
  });

  for (final largeur in [320.0, 393.0]) {
    testWidgets('un prénom long n’est pas coupé ($largeur)', (tester) async {
      await pose(tester, largeur: largeur);
      for (final nom in [_longName, 'Abdel Philippe']) {
        final textes = find.textContaining(
          RegExp(nom.replaceAll(RegExp('[- ]'), r'\s?.\s?')),
        );
        expect(textes, findsWidgets, reason: nom);
        for (final e in textes.evaluate()) {
          expect(
            tester
                .renderObject<RenderParagraph>(
                  find.descendant(
                    of: find.byWidget(e.widget),
                    matching: find.byType(RichText),
                  ),
                )
                .didExceedMaxLines,
            isFalse,
            reason: nom,
          );
        }
      }
      expect(tester.takeException(), isNull);
    });
  }
}

MatchCompositionEntry _entry(String name, Offset? place) =>
    MatchCompositionEntry(
      participantId: 'p-$name',
      seasonPlayerId: 'sp-$name',
      displayName: name,
      isGoalkeeper: false,
      zone: place == null
          ? MatchCompositionZone.bench
          : MatchCompositionZone.field,
      x: place?.dx,
      y: place?.dy,
      sortOrder: 0,
      availabilityStatus: 'available',
      convocationStatus: 'convoked',
      selectionStatus: 'starter',
    );
