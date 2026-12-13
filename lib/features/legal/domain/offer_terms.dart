/// Chiffres de l'offre commerciale affichés dans les conditions
/// d'abonnement. Valeurs par défaut = réglages d'origine, utilisées tant que
/// les vrais réglages n'ont pas pu être lus.
class OfferTerms {
  const OfferTerms({
    this.basePriceCents = 7900,
    this.trialDays = 30,
  });

  factory OfferTerms.fromJson(Map<String, dynamic> json) {
    int read(String key, int fallback) {
      final value = json[key];
      return value is num ? value.toInt() : fallback;
    }

    const d = OfferTerms();
    return OfferTerms(
      basePriceCents: read('base_price_cents', d.basePriceCents),
      trialDays: read('trial_days', d.trialDays),
    );
  }

  final int basePriceCents;
  final int trialDays;

  String get _price {
    final euros = basePriceCents ~/ 100;
    final cents = basePriceCents % 100;
    return cents == 0
        ? '$euros €'
        : '$euros,${cents.toString().padLeft(2, '0')} €';
  }

  /// Remplace les repères `{prix}` et `{essai}` d'un texte légal.
  String apply(String text) => text
      .replaceAll('{prix}', _price)
      .replaceAll('{essai}', '$trialDays jours');
}
