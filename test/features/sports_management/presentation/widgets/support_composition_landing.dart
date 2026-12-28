import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/film_nuit.dart';

/// Fait avancer la vidéo jusqu'à l'instant où le terrain est posé, puis
/// vérifie que chaque joueur de la vidéo couvre exactement le même joueur de
/// la page : invisible quand l'une laisse la place à l'autre.
Future<void> expectLandsOnPage(WidgetTester tester) async {
  final film = tester.state<FilmNuitState>(find.byType(FilmNuit));
  film.arrete(.6);
  await tester.pump();
  film.arrete(film.moments['Durée']! - .0001);
  await tester.pump();
  await tester.pump();
  for (final joueur in film.widget.data.field) {
    if (joueur.isVacant) continue;
    final deux = find.text(joueur.displayName);
    expect(deux, findsNWidgets(2), reason: '${joueur.displayName} : les deux');
    final a = tester.getCenter(deux.at(0));
    final b = tester.getCenter(deux.at(1));
    expect((a - b).distance, lessThan(1), reason: joueur.displayName);
  }
}
