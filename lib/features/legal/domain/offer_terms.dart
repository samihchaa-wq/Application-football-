/// Chiffres de l'offre commerciale affichés dans les conditions
/// d'abonnement. Valeurs par défaut = réglages d'origine, utilisées tant que
/// les vrais réglages n'ont pas pu être lus.
class OfferTerms {
  const OfferTerms({
    this.basePriceCents = 7900,
    this.trialDays = 30,
    this.referralRatePercent = 5,
    this.referralCapPercent = 100,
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
      referralRatePercent: read('referral_rate_percent', d.referralRatePercent),
      referralCapPercent: read('referral_cap_percent', d.referralCapPercent),
    );
  }

  final int basePriceCents;
  final int trialDays;
  final int referralRatePercent;
  final int referralCapPercent;

  String get _price {
    final euros = basePriceCents ~/ 100;
    final cents = basePriceCents % 100;
    return cents == 0
        ? '$euros €'
        : '$euros,${cents.toString().padLeft(2, '0')} €';
  }

  /// Nombre de filleuls qu'il faut pour atteindre le plafond.
  int get _referralsToCap => referralRatePercent <= 0
      ? 0
      : (referralCapPercent / referralRatePercent).ceil();

  /// Remplace les repères `{prix}`, `{essai}`, `{taux}`, `{plafond}` et
  /// `{filleuls}` d'un texte légal.
  String apply(String text) => text
      .replaceAll('{prix}', _price)
      .replaceAll('{essai}', '$trialDays jours')
      .replaceAll('{taux}', '$referralRatePercent %')
      .replaceAll('{plafond}', '$referralCapPercent %')
      .replaceAll('{filleuls}', '$_referralsToCap');
}
