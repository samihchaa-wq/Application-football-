import 'package:petit_filet/features/legal/domain/legal_documents.dart';
import 'package:petit_filet/features/club/data/club_contract_repository.dart';
import 'package:petit_filet/features/admin/presentation/club_contract_section.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'dart:async';

import 'package:petit_filet/features/admin/presentation/club_subscription_section.dart';
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/billing/presentation/club_invoices_list.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Retour de la page de paiement Stripe (`?paiement=merci` ou `annule`).
enum PaymentReturn { none, paid, canceled }

PaymentReturn paymentReturnFrom(String? value) => switch (value) {
      'merci' => PaymentReturn.paid,
      'annule' => PaymentReturn.canceled,
      _ => PaymentReturn.none,
    };

/// Abonnement du club, ouvert depuis Paramètres : essai ou forfait, paiement
/// par carte, espace photos et factures. Réservé aux
/// administrateurs (route `/admin/...`).
class ClubSubscriptionPage extends ConsumerStatefulWidget {
  const ClubSubscriptionPage({
    super.key,
    this.paymentReturn = PaymentReturn.none,
    this.checkoutId,
  });

  final PaymentReturn paymentReturn;
  final String? checkoutId;

  @override
  ConsumerState<ClubSubscriptionPage> createState() =>
      _ClubSubscriptionPageState();
}

class _ClubSubscriptionPageState extends ConsumerState<ClubSubscriptionPage> {
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _scheduleRefresh();
  }

  @override
  void didUpdateWidget(ClubSubscriptionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.checkoutId != oldWidget.checkoutId ||
        widget.paymentReturn != oldWidget.paymentReturn) {
      _scheduleRefresh();
    }
  }

  void _scheduleRefresh() {
    _refresh?.cancel();
    if (widget.paymentReturn == PaymentReturn.paid) {
      _refresh = Timer(const Duration(seconds: 4), _reload);
    }
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    ref.invalidate(clubSubscriptionProvider);
    ref.invalidate(clubInvoicesProvider);
    ref.invalidate(clubCreditNotesProvider);
    ref.invalidate(myClubAccessProvider);
  }

  @override
  Widget build(BuildContext context) {
    final abonnement = ref.watch(clubSubscriptionProvider);
    final accepte = ref.watch(clubContractProvider.select(
      (c) => c.valueOrNull?.acceptedVersion == clubContractVersion,
    ));
    if (abonnement.hasError && !abonnement.hasValue) {
      return NuitPage(
        titre: 'Abonnement',
        centre: true,
        enfants: [
          NuitSeule(
            icone: NuitIcones.erreur,
            ton: NuitTon.petit,
            ecart: 34,
            titre: 'Impossible de charger l’abonnement',
            texte: 'Vérifie ta connexion, puis réessaie.',
            bouton: NuitBouton.rouge(
              'Réessayer',
              occupe: abonnement.isLoading,
              onTap: _reload,
            ),
          ),
        ],
      );
    }
    // Le retour de Checkout invite à relire le serveur. Seul le rapprochement
    // de cette opération avec le club confirme la réception du paiement.
    final retour = widget.paymentReturn == PaymentReturn.paid;
    final confirme = retour &&
        abonnement.valueOrNull?.confirmsCheckout(widget.checkoutId) == true;
    final attente = retour && !confirme;
    final message = confirme
        ? 'Merci\u00A0! Ton paiement est reçu.'
        : attente
            ? 'Paiement à vérifier. Actualise dans quelques instants.'
            : 'Tu as quitté le paiement.';
    const contrat = ClubContractSection(partie: ClubContractPart.contrat);
    return NuitPage(
      titre: 'Abonnement',
      surTire: () async => _reload(),
      enfants: [
        if (widget.paymentReturn != PaymentReturn.none)
          NuitBulle(
            key: const Key('club-payment-return'),
            teinte: confirme ? NuitTeinte.vert : NuitTeinte.ardoise,
            child: Semantics(
              liveRegion: true,
              child: Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(14, 12, attente ? 66 : 14, 12),
                    child: Row(
                      children: [
                        Icon(
                          confirme ? NuitIcones.valide : NuitIcones.info,
                          size: 26,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(message, style: NuitTexte.texte),
                        ),
                      ],
                    ),
                  ),
                  if (attente)
                    Positioned(
                      top: 0,
                      right: 8,
                      bottom: 0,
                      child: Center(
                        child: NuitIcone(
                          NuitIcones.recharger,
                          nom: 'Actualiser',
                          onTap: _reload,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ClubSubscriptionSection(paiementEnAttente: attente),
        if (!accepte) contrat,
        const ClubInvoicesList(),
        if (accepte) contrat,
        const ClubStorageCard(),
        const ClubContractSection(partie: ClubContractPart.donnees),
      ],
    );
  }
}
