import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/home/presentation/home_page.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';

MatchModel _m(String id, DateTime at, String status) => MatchModel(
      id: id,
      seasonId: 's',
      opponentId: 'o',
      kickoffAt: at,
      isHome: true,
      plannedDurationMinutes: 90,
      status: status,
      ownScore: status == 'termine' ? 1 : null,
      opponentScore: status == 'termine' ? 0 : null,
    );

void main() {
  final now = DateTime(2026, 11, 28, 12);

  test('précédent = dernier terminé, puis le prochain et le suivant', () {
    final trio = pickHomeMatches([
      _m('a', DateTime(2026, 11, 7, 15), 'termine'),
      _m('b', DateTime(2026, 11, 21, 15), 'termine'),
      _m('c', DateTime(2026, 12, 5, 15), 'a_venir'),
      _m('d', DateTime(2026, 12, 12, 15), 'a_venir'),
      _m('e', DateTime(2026, 12, 19, 15), 'a_venir'),
    ], now: now);
    expect(trio.previous?.id, 'b');
    expect(trio.current?.id, 'c');
    expect(trio.future?.id, 'd');
  });

  test('un match annulé à venir reste affiché, un annulé passé non', () {
    final trio = pickHomeMatches([
      _m('old', DateTime(2026, 11, 10, 15), 'annule'),
      _m('x', DateTime(2026, 12, 5, 15), 'annule'),
    ], now: now);
    expect(trio.previous, isNull);
    expect(trio.current?.id, 'x');
  });

  test('aucun match : trio vide', () {
    expect(pickHomeMatches(const [], now: now).isEmpty, isTrue);
  });
}
