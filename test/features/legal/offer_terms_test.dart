import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/legal/domain/legal_documents.dart';
import 'package:petit_filet/features/legal/domain/offer_terms.dart';

void main() {
  test('les conditions d’abonnement reprennent les chiffres de l’offre', () {
    const terms = OfferTerms(
      basePriceCents: 9950,
      trialDays: 45,
      referralRatePercent: 10,
      referralCapPercent: 50,
    );
    final text = clubSalesTerms.sections
        .expand((s) => s.paragraphs)
        .map(terms.apply)
        .join('\n');
    expect(text, contains('99,50 €'));
    expect(text, contains('45 jours'));
    expect(text, contains('10 %'));
    expect(text, contains('50 %'));
    expect(text, isNot(contains('{')));
  });

  test('valeurs par défaut = offre d’origine', () {
    final text = clubSalesTerms.sections
        .expand((s) => s.paragraphs)
        .map(const OfferTerms().apply)
        .join('\n');
    expect(text, contains('79 €'));
    expect(text, contains('30 jours'));
    expect(text, contains('20 filleuls'));
  });
}
