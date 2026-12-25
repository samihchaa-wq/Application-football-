import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/inline_match_prediction_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class UpcomingMatchPredictionPage extends ConsumerWidget {
  const UpcomingMatchPredictionPage({super.key, required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Un lien direct vers un match déjà joué ou annulé : le prono n'est plus
    // modifiable, la fiche du match montre le résultat et les pronos.
    ref.listen(inlineMatchPredictionProvider(matchId), (_, next) {
      final status = next.valueOrNull?.status;
      if (status == 'termine' || status == 'archive' || status == 'annule') {
        context.replace('/matches/$matchId');
      }
    });
    if (NouveauDesign.actif) {
      return NuitPage(
        titre: 'Ton prono',
        surRetour: () async {
          final fait = await Navigator.of(context).maybePop();
          if (!fait && context.mounted) context.go('/matches');
        },
        enfants: [InlineMatchPredictionCard(matchId: matchId)],
      );
    }
    return Scaffold(
      appBar: PfAppBar(title: const Text('Ton prono')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenGutter,
          AppSpacing.sectionGap,
          AppSpacing.screenGutter,
          40,
        ),
        children: [InlineMatchPredictionCard(matchId: matchId)],
      ),
    );
  }
}
