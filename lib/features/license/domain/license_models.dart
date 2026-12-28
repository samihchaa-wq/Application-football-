/// Une dépense demandée aux joueurs par le club (nom libre).
class LicenseExpense {
  const LicenseExpense({required this.id, required this.label});

  factory LicenseExpense.fromJson(Map<String, dynamic> json) => LicenseExpense(
        id: json['id'].toString(),
        label: (json['label'] ?? '').toString(),
      );

  final String id;
  final String label;
}

/// Les paiements d'une saison.
class SeasonLicenses {
  const SeasonLicenses({this.expensePaid = const {}});

  /// Pour chaque dépense : identifiants des fiches joueur qui l'ont payée.
  final Map<String, Set<String>> expensePaid;

  bool hasPaidExpense(String expenseId, String playerId) =>
      expensePaid[expenseId]?.contains(playerId) ?? false;
}
