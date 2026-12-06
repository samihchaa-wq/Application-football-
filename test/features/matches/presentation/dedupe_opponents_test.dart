import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final rows = [
    {'id': 'a', 'name': 'ES Trois Chênes'},
    {'id': 'b', 'name': 'es trois  chênes '},
    {'id': 'c', 'name': 'FC Nord'},
  ];

  test('un adversaire en double n’apparaît qu’une fois', () {
    final result = dedupeOpponentsByName(rows);
    expect(result.map((o) => o['id']), ['a', 'c']);
  });

  test('l’adversaire déjà choisi reste, même s’il est le doublon', () {
    final result = dedupeOpponentsByName(rows, keepId: 'b');
    expect(result.map((o) => o['id']), ['b', 'c']);
  });
}
