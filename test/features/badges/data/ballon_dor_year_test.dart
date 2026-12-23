import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_descriptor.dart';

const _badge = BadgeDef(
  code: 'ballondor_c1',
  name: 'Joueur de l’année',
  description: '',
  emoji: '🏆',
  imageUrl: null,
  color: null,
  family: 'joueur',
  kind: 'custom',
  category: 'palmares',
  metric: null,
  threshold: null,
  sortOrder: 1,
  hasStar: true,
);

Armoire _armoire({Set<String> featured = const {}, bool earned = true}) =>
    buildArmoire(
      catalog: const [_badge],
      earnedAt: earned ? {_badge.code: DateTime(2027, 1, 2)} : const {},
      featuredCodes: featured,
      seenCodes: const {},
      metrics: const {},
      displayMetrics: const {},
      starCounts: const {},
      wonYears: const {'ballondor_c1': 2026},
    );

void main() {
  test('le badge du Ballon d’or porte l’année gagnée, pas l’année en cours',
      () {
    final descriptor = badgeDescriptorFor(
      code: _badge.code,
      name: _badge.name,
      year: 2026,
    );
    expect(descriptor.label, 'JOUEUR DE L’ANNÉE');
    expect(descriptor.period, '2026');
  });

  test('année inconnue : le badge n’en invente pas', () {
    final descriptor = badgeDescriptorFor(code: _badge.code, name: _badge.name);
    expect(descriptor.label, 'JOUEUR DE L’ANNÉE');
    expect(descriptor.period, isNull);
  });

  test('l’armoire retient l’année gagnée, badge arboré ou non', () {
    expect(_armoire().ballonDor.single.wonYear, 2026);
    expect(
      _armoire(featured: {_badge.code}, earned: false).ballonDor.single.wonYear,
      2026,
    );
  });
}
