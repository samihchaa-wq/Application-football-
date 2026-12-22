import 'dart:convert';

import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Téléphone du membre. Visible par lui-même et par les administrateurs de
/// son club.
class PrivateDetails {
  const PrivateDetails({this.phone});

  factory PrivateDetails.fromJson(Map<String, dynamic> json) {
    final phone = json['phone']?.toString().trim() ?? '';
    return PrivateDetails(phone: phone.isEmpty ? null : phone);
  }

  final String? phone;
}

/// Format accepté pour un numéro de téléphone (le serveur fait le même
/// contrôle) : chiffres, espaces, points, tirets, parenthèses, « + » initial.
final RegExp phoneNumberPattern = RegExp(r'^\+?[0-9][0-9 .()-]{5,24}$');

/// Le téléphone seul, ou null s'il n'y en a pas.
String? describeContact(PrivateDetails? details) => details?.phone;

/// Droits du membre sur ses données : les télécharger, supprimer son compte.
class PersonalDataRepository {
  PersonalDataRepository(this._client);

  final SupabaseClient _client;

  /// Téléphone du membre connecté.
  Future<PrivateDetails> fetchPrivateDetails() async {
    final result = await _client.rpc('get_my_private_details');
    if (result is! Map) return const PrivateDetails();
    return PrivateDetails.fromJson(Map<String, dynamic>.from(result));
  }

  /// Enregistre (ou efface, si vide) le téléphone du membre connecté.
  Future<PrivateDetails> savePrivateDetails(PrivateDetails details) async {
    final result = await _client.rpc(
      'set_my_private_details',
      params: {'p_phone': details.phone},
    );
    if (result is! Map) {
      throw StateError('Le téléphone n’a pas pu être enregistré.');
    }
    return PrivateDetails.fromJson(Map<String, dynamic>.from(result));
  }

  /// Toutes les données du membre connecté, en JSON lisible.
  Future<String> exportMyData() async {
    final result = await _client.rpc('export_my_data');
    return const JsonEncoder.withIndent('  ').convert(result);
  }

  /// Enregistre l'accord du membre connecté à la version [version] des CGU et
  /// de la politique de confidentialité.
  Future<void> acceptTerms({
    required String version,
    required String ageConfirmation,
  }) async {
    await _client.rpc(
      'accept_terms',
      params: {'p_version': version, 'p_age_confirmation': ageConfirmation},
    );
  }

  /// Supprime définitivement le compte du membre connecté.
  Future<void> deleteMyAccount() async {
    final FunctionResponse response;
    try {
      response = await _client.functions.invoke(
        'manage-user',
        body: {'action': 'delete-self'},
      );
    } on FunctionsHttpException catch (error) {
      throw functionHttpError(
        error,
        fallback: 'La suppression du compte a échoué.',
      );
    }
    final data = response.data;
    if (response.status < 200 ||
        response.status >= 300 ||
        data is! Map ||
        data['deleted'] != true) {
      final message = data is Map ? data['error'] as String? : null;
      throw StateError(message ?? 'La suppression du compte a échoué.');
    }
  }
}

final personalDataRepositoryProvider = Provider<PersonalDataRepository>((ref) {
  return PersonalDataRepository(ref.watch(supabaseClientProvider));
});
