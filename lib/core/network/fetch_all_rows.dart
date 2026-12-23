import 'package:supabase_flutter/supabase_flutter.dart';

/// Lit toutes les lignes d'une liste, page après page.
///
/// Le serveur renvoie 1 000 lignes au plus par lecture et ne dit pas qu'il en
/// manque : un club de plus de 80 comptes perdait une partie de sa liste.
/// [page] doit être triée sur une clé unique, sinon deux pages pourraient se
/// recouvrir.
Future<PostgrestList> fetchAllRows(
  PostgrestTransformBuilder<PostgrestList> Function() page, {
  int pageSize = 1000,
}) async {
  final rows = <PostgrestMap>[];
  while (true) {
    final batch = await page().range(rows.length, rows.length + pageSize - 1);
    rows.addAll(batch);
    if (batch.length < pageSize) return rows;
  }
}
