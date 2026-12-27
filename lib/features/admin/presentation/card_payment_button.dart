import 'package:petit_filet/core/nuit/nuit.dart';
import 'dart:async';

import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Ouvre la page de paiement sécurisée de Stripe. Remplaçable dans les tests.
typedef OpenPaymentPage = Future<bool> Function(Uri url);

Future<bool> _openInSamePage(Uri url) {
  // Sur le web, « _self » remplace la page : pas de fenêtre bloquée par
  // l'iPhone, et Stripe renvoie ensuite vers l'écran Abonnement.
  return kIsWeb
      ? launchUrl(url, webOnlyWindowName: '_self')
      : launchUrl(url, mode: LaunchMode.externalApplication);
}

final openPaymentPageProvider = Provider<OpenPaymentPage>(
  (ref) => _openInSamePage,
);

/// « Payer par carte » (avec le montant s'il est connu).
class CardPaymentButton extends ConsumerStatefulWidget {
  const CardPaymentButton({super.key, this.amountCents});

  /// Montant à payer s'il est connu (sinon libellé sans montant).
  final int? amountCents;

  @override
  ConsumerState<CardPaymentButton> createState() => _CardPaymentButtonState();
}

class _CardPaymentButtonState extends ConsumerState<CardPaymentButton> {
  bool _busy = false;

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pay() async {
    setState(() => _busy = true);
    try {
      final url =
          await ref.read(clubSubscriptionRepositoryProvider).startCardPayment();
      final opened = await ref.read(openPaymentPageProvider)(url);
      if (!opened) _show('La page de paiement n’a pas pu s’ouvrir.');
    } catch (error) {
      _show(humanizeError(error));
      if (!mounted) return;
      // Refusé parce qu'un autre administrateur vient de payer : l'écran
      // relit l'état du club au lieu de reproposer de payer.
      ref.invalidate(clubSubscriptionProvider);
      ref.invalidate(myClubAccessProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final amount = widget.amountCents;
    if (NouveauDesign.actif) {
      return NuitBouton.rouge(
        amount == null
            ? 'Payer par carte'
            : 'Payer ${formatEuros(amount)} par carte',
        key: const Key('club-pay-by-card'),
        occupe: _busy,
        onTap: () => unawaited(_pay()),
      );
    }
    return FilledButton(
      key: const Key('club-pay-by-card'),
      onPressed: _busy ? null : () => unawaited(_pay()),
      child: Text(
        _busy
            ? 'Ouverture du paiement…'
            : amount == null
                ? 'Payer par carte'
                : 'Payer ${formatEuros(amount)} par carte',
      ),
    );
  }
}
