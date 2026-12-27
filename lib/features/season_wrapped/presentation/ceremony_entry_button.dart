import 'package:petit_filet/core/nuit/nuit.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/ballon_dor_icon.dart';

/// Entrée vers la cérémonie Ballon d'or, à gauche du bouton du récap. Elle
/// n'existe que si le club a activé la cérémonie et créé au moins une
/// catégorie.
///
/// L'état est relu au retour dans l'appli et toutes les 5 minutes : une appli
/// restée ouverte en arrière-plan doit voir la cérémonie dès son ouverture.
class CeremonyEntryButton extends ConsumerStatefulWidget {
  const CeremonyEntryButton({super.key});

  @override
  ConsumerState<CeremonyEntryButton> createState() =>
      _CeremonyEntryButtonState();
}

class _CeremonyEntryButtonState extends ConsumerState<CeremonyEntryButton>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 5), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() {
    if (mounted) ref.invalidate(ceremonyStateProvider);
  }

  @override
  Widget build(BuildContext context) {
    final ceremony = ref.watch(ceremonyStateProvider).valueOrNull;
    if (ceremony == null || !ceremony.enabled || ceremony.categories.isEmpty) {
      return const SizedBox.shrink();
    }
    if (NouveauDesign.actif) {
      return NuitIcone(
        key: const ValueKey('ceremony-button'),
        NuitIcones.trophy,
        nom: ceremony.isClosed ? 'Résultats de la cérémonie' : 'Cérémonie',
        onTap: () => context.push('/wrapped/ceremony'),
      );
    }
    return IconButton(
      key: const ValueKey('ceremony-button'),
      tooltip: ceremony.isClosed ? 'Résultats de la cérémonie' : 'Cérémonie',
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(4),
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      style: IconButton.styleFrom(
        foregroundColor: AppTheme.accent,
        backgroundColor: AppTheme.accent.withValues(alpha: .08),
        side: BorderSide(color: AppTheme.accent.withValues(alpha: .18)),
      ),
      icon: const BallonDorIcon(size: 28),
      onPressed: () => context.push('/wrapped/ceremony'),
    );
  }
}
