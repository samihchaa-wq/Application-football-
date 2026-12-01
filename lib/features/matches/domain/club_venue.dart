/// Stade connu du club : un nom et une adresse (adresse obligatoire).
class ClubVenue {
  const ClubVenue(
      {required this.id, required this.name, required this.address});

  factory ClubVenue.fromJson(Map<String, dynamic> json) => ClubVenue(
        id: json['id'].toString(),
        name: json['name'].toString(),
        address: json['address'].toString(),
      );

  final String id;
  final String name;
  final String address;

  /// Vrai si le texte cherché apparaît dans le nom ou l'adresse.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return name.toLowerCase().contains(q) || address.toLowerCase().contains(q);
  }
}
