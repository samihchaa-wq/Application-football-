import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_views.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_widgets.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/features/billing/presentation/platform_invoices_section.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/domain/platform_billing.dart';
import 'package:petit_filet/features/platform/domain/platform_cash.dart';
import 'package:petit_filet/features/platform/presentation/platform_billing_panel.dart';
import 'package:petit_filet/features/profile/presentation/two_factor_page.dart';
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

class _OfferCard extends ConsumerWidget {
  const _OfferCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(platformBillingSettingsProvider);
    return Card(
      key: const Key('platform-offer'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: settings.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.cloud_off_outlined),
            title: const Text('Offre indisponible'),
            trailing: IconButton(
              tooltip: 'Réessayer',
              icon: const Icon(Icons.refresh),
              onPressed: () => ref.invalidate(platformBillingSettingsProvider),
            ),
          ),
          data: (value) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Offre', style: TextStyle(fontSize: 18)),
              const SizedBox(height: 8),
              Text(
                'Tarif des nouveaux clubs : ${formatEuros(value.basePriceCents)} '
                'par an\n'
                'Essai gratuit : ${value.trialDays} jours',
                key: const Key('platform-offer-summary'),
              ),
              const SizedBox(height: 8),
              Text(
                'Les clubs existants gardent leur tarif (modifiable dans leur '
                'fiche).',
                style: TextStyle(fontSize: 12, color: AppTheme.textFaint),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const Key('platform-offer-edit'),
                onPressed: () => _editOffer(context, ref, value),
                child: const Text('Modifier'),
              ),
            ],
          ),
        ),
      ),
    );
  }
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

class _StripeCard extends ConsumerWidget {
  const _StripeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(platformAlertsProvider);
    final stripe = alerts.valueOrNull?.stripe;
    return Card(
      key: const Key('platform-stripe'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Stripe (paiement par carte)',
                style: TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            if (alerts.isLoading && stripe == null)
              const LinearProgressIndicator()
            else if (stripe == null)
              const Text('État indisponible. Réessaie dans un instant.')
            else ...[
              Text(
                stripe.lastEventAt == null
                    ? 'Aucune confirmation reçue de Stripe pour l’instant.'
                    : 'Dernière confirmation le ${platformDay(stripe.lastEventAt)} '
                        '· mode ${stripe.lastLivemode == true ? 'réel' : 'test'}\n'
                        '${AppFormats.counted(stripe.events7d, 'confirmation')} cette semaine, '
                        '${stripe.failures7d} en échec',
                key: const Key('platform-stripe-status'),
              ),
              if (stripe.lastFailureError != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Dernier échec (${stripe.lastFailureType}) : '
                  '${stripe.lastFailureError}',
                  style: const TextStyle(color: AppTheme.warning),
                ),
              ],
            ],
            const SizedBox(height: 8),
            Text(
              'Stripe prévient aussi par e-mail en cas de contestation ou '
              'd’échec de livraison. Clés et point de terminaison : voir '
              'docs/STRIPE.md.',
              style: TextStyle(fontSize: 12, color: AppTheme.textFaint),
            ),
          ],
        ),
      ),
    );
  }
}
