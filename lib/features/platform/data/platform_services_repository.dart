import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/platform/domain/platform_services.dart';

/// Lit l'état des services tiers via la fonction serveur `platform-services`.
/// Les clés secrètes restent côté serveur ; l'application n'envoie que son
/// jeton de connexion, vérifié par la fonction et par la base.
final platformServicesProvider =
    FutureProvider.autoDispose<PlatformServices>((ref) async {
  final auth = ref.watch(authControllerProvider);
  if (!auth.hasSession || auth.isLoading) {
    throw StateError('Connexion requise.');
  }
  final client = ref.watch(supabaseClientProvider);
  final response = await client.functions
      .invoke('platform-services')
      .timeout(const Duration(seconds: 30));
  final data = response.data;
  if (data is! Map) throw const FormatException('Invalid services response');
  return PlatformServices.fromJson(Map<String, dynamic>.from(data));
});
