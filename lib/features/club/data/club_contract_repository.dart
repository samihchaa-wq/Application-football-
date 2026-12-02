import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Version du contrat (conditions d'abonnement + accord sur les données)
/// acceptée par le club, et export des données du club.
class ClubContract {
  const ClubContract({this.acceptedVersion, this.acceptedAt});

  factory ClubContract.fromJson(Map<String, dynamic> json) => ClubContract(
        acceptedVersion: json['accepted_version'] as String?,
        acceptedAt: DateTime.tryParse('${json['accepted_at'] ?? ''}'),
      );

  final String? acceptedVersion;
  final DateTime? acceptedAt;
}

class ClubContractRepository {
  ClubContractRepository(this._client);

  final SupabaseClient _client;

  Future<ClubContract> fetch() async {
    final result = await _client.rpc('admin_get_club_contract');
    if (result is! Map) throw const FormatException('Contrat illisible');
    return ClubContract.fromJson(Map<String, dynamic>.from(result));
  }

  Future<ClubContract> accept(String version) async {
    final result = await _client.rpc(
      'admin_accept_club_contract',
      params: {'p_version': version},
    );
    if (result is! Map) throw const FormatException('Contrat illisible');
    return ClubContract.fromJson(Map<String, dynamic>.from(result));
  }

  /// Toutes les données du club, en JSON lisible.
  Future<String> exportClubData() async {
    final result = await _client.rpc('admin_export_club_data');
    return const JsonEncoder.withIndent('  ').convert(result);
  }
}

final clubContractRepositoryProvider = Provider<ClubContractRepository>((ref) {
  return ClubContractRepository(ref.watch(supabaseClientProvider));
});

final clubContractProvider = FutureProvider.autoDispose<ClubContract>((ref) {
  return ref.watch(clubContractRepositoryProvider).fetch();
});
