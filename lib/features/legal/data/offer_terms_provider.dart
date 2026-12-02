import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/features/legal/domain/offer_terms.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Offre commerciale réelle (lisible sans connexion). Si la lecture échoue,
/// on garde les valeurs d'origine plutôt que de bloquer la lecture des
/// conditions.
final offerTermsProvider = FutureProvider<OfferTerms>((ref) async {
  try {
    final client = ref.watch(supabaseClientProvider);
    final result = await client
        .from('public_offer_terms')
        .select()
        .limit(1)
        .maybeSingle()
        .timeout(const Duration(seconds: 8));
    if (result != null) return OfferTerms.fromJson(result);
  } catch (_) {}
  return const OfferTerms();
});
