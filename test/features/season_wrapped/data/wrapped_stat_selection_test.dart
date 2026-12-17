import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/domain/wrapped_stat_selection.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_slides.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final wrapped = demoSeasonWrapped('2026-2027');

  test('toutes les statistiques restent affichées par défaut', () {
    // 11 écrans de base + série, duo, vote donné et vote reçu.
    expect(
        wrappedSlideSkins(wrapped, WrappedStatOption.allMask), hasLength(16));
    expect(wrapped.sheetsForMask(WrappedStatOption.allMask), hasLength(3));
    expect(wrapped.statsForMask(WrappedStatOption.allMask), hasLength(10));
  });

  test('la fiche finale reprend aussi série, duo, votes et onze type', () {
    final labels = wrapped
        .ficheStatsForMask(WrappedStatOption.allMask)
        .map((stat) => stat.label)
        .toList();
    expect(
        labels,
        containsAll([
          'Plus longue série',
          'Duo gagnant',
          'Ton Homme du match',
          'Ton premier supporter',
          'Onze type',
        ]));
    // Un réglage du club masque aussi série, duo, votes et onze type.
    final only = wrapped.ficheStatsForMask(8).map((stat) => stat.label);
    expect(only, contains('Buts'));
    expect(only, isNot(contains('Plus longue série')));
    expect(only, isNot(contains('Duo gagnant')));
    expect(only, isNot(contains('Onze type')));
  });

  test('le réglage buts garde uniquement la page et le partage concernés', () {
    const mask = 8;
    // Ouverture, buts, clôture : tout le reste est masqué.
    expect(wrappedSlideSkins(wrapped, mask), hasLength(3));
    expect(wrapped.statsForMask(mask).map((stat) => stat.label), ['Buts']);
    final sheets = wrapped.sheetsForMask(mask);
    expect(sheets, hasLength(1));
    expect(sheets.single.title, 'Mon apport');
    expect(sheets.single.stats.single.label, 'Buts');
  });

  test('postes et polyvalence restent groupés dans un choix unique', () {
    const mask = 64;
    expect(wrappedSlideSkins(wrapped, mask), hasLength(3));
    expect(wrapped.statsForMask(mask).map((stat) => stat.label),
        ['Poste le plus joué', 'Polyvalence']);
  });

  test('masquer les badges masque aussi leur total dans les partages', () {
    const mask = WrappedStatOption.allMask ^ 256;
    expect(wrappedSlideSkins(wrapped, mask), hasLength(15));
    expect(
      wrapped
          .statsForMask(mask)
          .any((stat) => stat.label == 'Badges décrochés'),
      isFalse,
    );
  });

  test('série, duo, votes, supporter et onze type se masquent un par un', () {
    for (final entry in {
      WrappedStatOption.streak: WrappedSlideKind.streak,
      WrappedStatOption.duo: WrappedSlideKind.duo,
      WrappedStatOption.votedFor: WrappedSlideKind.votedFor,
      WrappedStatOption.fan: WrappedSlideKind.fan,
      WrappedStatOption.xi: WrappedSlideKind.xi,
    }.entries) {
      final mask = WrappedStatOption.allMask ^ entry.key.bit;
      expect(wrappedSlidePlan(wrapped, WrappedStatOption.allMask),
          contains(entry.value));
      expect(wrappedSlidePlan(wrapped, mask), isNot(contains(entry.value)));
    }
  });

  test('passes et pronostics restent masqués tant que l’année est incomplète',
      () {
    final y2026 = demoSeasonWrapped('2026');
    final y2027 = demoSeasonWrapped('2027');
    final kinds2026 = wrappedSlidePlan(y2026, WrappedStatOption.allMask);
    final kinds2027 = wrappedSlidePlan(y2027, WrappedStatOption.allMask);
    expect(kinds2026, isNot(contains(WrappedSlideKind.assists)));
    expect(kinds2026, isNot(contains(WrappedSlideKind.predictions)));
    expect(kinds2027, contains(WrappedSlideKind.assists));
    expect(kinds2027, contains(WrappedSlideKind.predictions));
    // La série, le duo et les votes restent dans les deux cas.
    for (final kind in [
      WrappedSlideKind.streak,
      WrappedSlideKind.duo,
      WrappedSlideKind.votedFor,
      WrappedSlideKind.fan,
    ]) {
      expect(kinds2026, contains(kind));
    }
  });
}
