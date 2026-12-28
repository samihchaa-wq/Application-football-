import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_views.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_widgets.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/features/billing/presentation/platform_invoices_section.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/domain/platform_billing.dart';
import 'package:petit_filet/features/platform/domain/platform_cash.dart';
import 'package:petit_filet/features/platform/presentation/platform_billing_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'platform_settings_nuit.dart';

/// Réglages du Gestionnaire : offre commerciale, coordonnées sur les
/// factures, état de Stripe.
class PlatformSettingsSection extends StatelessWidget {
  const PlatformSettingsSection({super.key});

  @override
  Widget build(BuildContext context) => const _ReglagesNuit();
}

Future<void> _editOffer(
  BuildContext context,
  WidgetRef ref,
  PlatformBillingSettings value,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final saved = await nuitFenetre<bool>(
    context,
    (_) => _OfferDialog(
      initial: value,
      repository: ref.read(platformBillingRepositoryProvider),
    ),
  );
  if (saved == true) container.invalidate(platformBillingSettingsProvider);
}

class _OfferDialog extends StatefulWidget {
  const _OfferDialog({required this.initial, required this.repository});

  final PlatformBillingSettings initial;
  final PlatformBillingRepository repository;

  @override
  State<_OfferDialog> createState() => _OfferDialogState();
}

class _OfferDialogState extends State<_OfferDialog> {
  late final _price =
      TextEditingController(text: centsToInput(widget.initial.basePriceCents));
  late final _trial =
      TextEditingController(text: '${widget.initial.trialDays}');
  bool _saving = false;
  String? _error;

  /// [_error] vise un champ, pas le serveur.
  bool _faute = false;

  @override
  void dispose() {
    for (final controller in [_price, _trial]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final price = parseEurosToCents(_price.text);
    final trial = int.tryParse(_trial.text.trim());
    if (price == null || trial == null || trial < 0 || trial > 365) {
      setState(() {
        _faute = true;
        _error = 'Valeurs invalides : prix à saisir en euros, '
            'essai de 0 à 365 jours.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _faute = false;
      _error = null;
    });
    try {
      await widget.repository.saveSettings(
        basePriceCents: price,
        trialDays: trial,
      );
      if (mounted) closeWindow(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = humanizeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => _nuit();
}
