import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';

/// Une équipe adverse de la bibliothèque du club, avec son stade et son
/// adresse (facultatifs).
class OpponentStadium {
  const OpponentStadium({
    required this.id,
    required this.name,
    this.stadiumName,
    this.address,
  });

  factory OpponentStadium.fromJson(Map<String, dynamic> json) {
    return OpponentStadium(
      id: json['id'].toString(),
      name: json['name']?.toString() ?? '',
      stadiumName: nullableTrim(json['stadium_name']?.toString() ?? ''),
      address: nullableTrim(json['address']?.toString() ?? ''),
    );
  }

  final String id;
  final String name;
  final String? stadiumName;
  final String? address;
}

String? nullableTrim(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Accès base de la bibliothèque « Équipes & stades ».
abstract interface class OpponentStadiumRepository {
  /// Toutes les équipes du club, triées par nom sans tenir compte des
  /// majuscules.
  Future<List<OpponentStadium>> fetchAll();

  /// Crée l'équipe (`id` nul) ou la met à jour.
  Future<void> save({
    String? id,
    required String name,
    String? stadiumName,
    String? address,
  });

  /// Supprime une équipe qui n'est liée à aucun match ; la base refuse sinon.
  Future<void> deleteUnused(String id);
}

class SupabaseOpponentStadiumRepository implements OpponentStadiumRepository {
  const SupabaseOpponentStadiumRepository(this._ref);

  final Ref _ref;

  @override
  Future<List<OpponentStadium>> fetchAll() async {
    final rows = await _ref
        .read(supabaseClientProvider)
        .from('opponents')
        .select('id, name, stadium_name, address')
        .order('name');
    final items = (rows as List)
        .map(
          (row) => OpponentStadium.fromJson(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList(growable: false);
    items.sort((a, b) => compareNames(a.name, b.name));
    return items;
  }

  @override
  Future<void> save({
    String? id,
    required String name,
    String? stadiumName,
    String? address,
  }) async {
    await _ref.read(supabaseClientProvider).rpc(
      'admin_save_opponent_stadium',
      params: {
        'p_opponent_id': id,
        'p_name': name,
        'p_stadium_name': stadiumName,
        'p_address': address,
      },
    );
  }

  @override
  Future<void> deleteUnused(String id) async {
    await _ref.read(supabaseClientProvider).rpc(
      'admin_delete_unused_opponent',
      params: {'p_opponent_id': id},
    );
  }
}

final opponentStadiumRepositoryProvider = Provider<OpponentStadiumRepository>(
  SupabaseOpponentStadiumRepository.new,
);
