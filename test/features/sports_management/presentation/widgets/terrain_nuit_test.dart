import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/formation_pitch_editor.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';

MatchCompositionEntry _joueur(String nom, {FootballFormationSlot? place}) =>
    MatchCompositionEntry(
      participantId: nom,
      seasonPlayerId: nom,
      displayName: nom,
      isGuest: false,
      isGoalkeeper: false,
      zone: place == null
          ? MatchCompositionZone.bench
          : MatchCompositionZone.field,
      x: place?.position.dx,
      y: place?.position.dy,
      slotLabel: place?.label,
      sortOrder: 0,
      availabilityStatus: 'available',
      convocationStatus: 'convoked',
      selectionStatus: 'substitute',
    );

final _places = formationForCode('4-4-2 à plat').slots;

/// Un écran de coach en petit : le terrain, le banc, et le choix en bas.
class _Ecran extends StatefulWidget {
  const _Ecran(this.joueurs);

  final List<MatchCompositionEntry> joueurs;

  @override
  State<_Ecran> createState() => _EcranState();
}

class _EcranState extends State<_Ecran> {
  final choix = ChoixNuit();
  late var joueurs = widget.joueurs;

  String? place(String nom) =>
      joueurs.firstWhere((j) => j.participantId == nom).slotLabel;

  void _pose(MatchCompositionEntry j, FootballFormationSlot? slot) =>
      setState(() {
        final avant = _places.where((s) => s.label == place(j.participantId));
        joueurs = [
          for (final k in joueurs)
            if (k.participantId == j.participantId)
              _joueur(k.participantId, place: slot)
            else if (slot != null && k.slotLabel == slot.label)
              _joueur(k.participantId, place: avant.firstOrNull)
            else
              k,
        ];
      });

  @override
  void dispose() {
    choix.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final equipe = EquipeNuit(
      places: _places,
      onze: formationEntriesBySlot(_places, [
        for (final j in joueurs)
          if (j.slotLabel != null) j,
      ]),
      banc: [
        for (final j in joueurs)
          if (j.slotLabel == null) j,
      ],
      surPlace: _pose,
      surBanc: (j) => _pose(j, null),
    );
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  TerrainNuit(equipe: equipe, choix: choix),
                  BancNuit(equipe: equipe, choix: choix),
                ],
              ),
            ),
          ),
          ListenableBuilder(
            listenable: choix,
            builder: (context, _) => choix.ouvert
                ? ChoixBasNuit(choix: choix, equipe: equipe)
                : const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }
}

Future<_EcranState> _ouvre(
  WidgetTester tester,
  List<MatchCompositionEntry> joueurs,
) async {
  tester.view.physicalSize = const Size(393, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.light, home: _Ecran(joueurs)),
  );
  return tester.state(find.byType(_Ecran));
}

void main() {
  final gardien = _places.firstWhere((s) => s.label == 'GB');
  final gauche = _places.firstWhere((s) => s.label == 'DG');

  Future<void> touche(WidgetTester tester, Finder quoi) async {
    await tester.tap(quoi);
    await tester.pumpAndSettle();
  }

  testWidgets('une place libre se remplit depuis le bas, puis la suivante',
      (tester) async {
    final semantique = tester.ensureSemantics();
    final ecran = await _ouvre(tester, [_joueur('Hugo'), _joueur('Samba')]);
    await touche(tester, find.bySemanticsLabel('GB, poste libre'));
    expect(find.text('Qui joue gardien\u00A0?'), findsOneWidget);
    await touche(tester, find.text('Hugo').last);
    expect(ecran.place('Hugo'), 'GB');
    // La place suivante est déjà proposée.
    expect(ecran.choix.place, isNotNull);
    expect(ecran.choix.place!.label, isNot('GB'));
    semantique.dispose();
  });

  testWidgets('deux joueurs du terrain échangent leur place', (tester) async {
    final ecran = await _ouvre(tester, [
      _joueur('Hugo', place: gardien),
      _joueur('Samba', place: gauche),
    ]);
    await touche(tester, find.text('Hugo'));
    expect(find.text('Touche celui qui prend sa place.'), findsOneWidget);
    await touche(tester, find.text('Samba'));
    expect(ecran.place('Samba'), 'GB');
    expect(ecran.place('Hugo'), 'DG');
    expect(ecran.choix.actif, isFalse);
  });

  for (final (premier, second) in [('Hugo', 'Samba'), ('Samba', 'Hugo')]) {
    testWidgets('$premier puis $second : le remplaçant prend la place',
        (tester) async {
      final ecran = await _ouvre(tester, [
        _joueur('Hugo', place: gardien),
        _joueur('Samba'),
      ]);
      await touche(tester, find.text(premier).last);
      await touche(tester, find.text(second).last);
      expect(ecran.place('Samba'), 'GB');
      expect(ecran.place('Hugo'), isNull);
      expect(ecran.choix.actif, isFalse);
    });
  }

  testWidgets('un joueur du terrain va sur le banc', (tester) async {
    final ecran = await _ouvre(tester, [_joueur('Hugo', place: gardien)]);
    await touche(tester, find.text('Hugo'));
    await touche(tester, find.text('Sur le banc'));
    expect(ecran.place('Hugo'), isNull);
    expect(find.text('Remplaçants 1'), findsOneWidget);
  });

  testWidgets('à la lecture, toucher un joueur ne fait rien', (tester) async {
    tester.view.physicalSize = const Size(393, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: TerrainNuit(
              equipe: EquipeNuit.lecture([_joueur('Hugo', place: gardien)]),
            ),
          ),
        ),
      ),
    );
    await touche(tester, find.text('Hugo'));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('poste libre'), findsNothing);
  });

  // Agrandir les photos ne doit jamais cacher un visage, quel que soit le
  // dispositif et la largeur du terrain.
  for (final (petit, largeur) in [
    (true, 246.0),
    (true, 283.0),
    (false, 373.0)
  ]) {
    test('aucun nom ni voisin sur un visage, terrain de $largeur', () {
      const prenoms = [
        'Samih', 'Amine', 'Julien', 'Poulain', 'Samuel', 'Hakim', //
        'Alyoun', 'Flo', 'Nicolas', 'Pipo', 'Allan',
      ];
      final t = Size(largeur, largeur / TerrainNuit.forme);
      final p = TerrainNuit.photo(largeur);
      for (final f in footballFormations) {
        final noms = TerrainNuit.noms(
          EquipeNuit.lecture([
            for (final (i, s) in f.slots.indexed) _joueur(prenoms[i], place: s),
          ]),
          t,
          // L'écriture des essais est deux fois plus large que la vraie.
          const TextScaler.linear(.5),
          petit: petit,
        );
        for (final MapEntry(key: i, value: a) in noms.entries) {
          final visage = Rect.fromCenter(
            center: a.centre.translate(0, -p * .1),
            width: p * .44,
            height: p * .52,
          );
          for (final MapEntry(key: j, value: b) in noms.entries) {
            if (i == j) continue;
            final epaules = Rect.fromLTRB(
              b.centre.dx - p / 2,
              b.centre.dy + p * .16,
              b.centre.dx + p / 2,
              b.centre.dy + p / 2,
            );
            final quoi = '${f.code} : ${prenoms[j]} sur ${prenoms[i]}';
            expect(b.place.deflate(1).overlaps(visage), isFalse, reason: quoi);
            expect(epaules.deflate(1).overlaps(visage), isFalse, reason: quoi);
          }
        }
      }
    });
  }
}
