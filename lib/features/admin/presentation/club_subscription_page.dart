import 'package:petit_filet/features/legal/domain/legal_documents.dart';
import 'package:petit_filet/features/club/data/club_contract_repository.dart';
import 'package:petit_filet/features/admin/presentation/club_contract_section.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'dart:async';

import 'package:petit_filet/core/widgets/pf_app_bar.dart';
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
  });

  final PaymentReturn paymentReturn;

  @override
  ConsumerState<ClubSubscriptionPage> createState() =>
      _ClubSubscriptionPageState();
}

class _ClubSubscriptionPageState extends ConsumerState<ClubSubscriptionPage> {
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    // La confirmation de Stripe arrive au serveur quelques secondes après le
    // retour : on relit l'abonnement un peu plus tard.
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

  Widget _nuit({required bool upToDate}) {
    final abonnement = ref.watch(clubSubscriptionProvider);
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
    final paye = widget.paymentReturn == PaymentReturn.paid;
    // Un contrat à accepter remonte sous l'abonnement.
    final accepte = ref.watch(clubContractProvider.select(
      (c) => c.valueOrNull?.acceptedVersion == clubContractVersion,
    ));
    const contrat = ClubContractSection(partie: ClubContractPart.contrat);
    return NuitPage(
      titre: 'Abonnement',
      surTire: () async => _reload(),
      enfants: [
        if (widget.paymentReturn != PaymentReturn.none)
          NuitBulle(
            key: const Key('club-payment-return'),
            teinte: paye ? NuitTeinte.vert : NuitTeinte.ardoise,
            child: Semantics(
              liveRegion: true,
              child: Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      14,
                      12,
                      paye && !upToDate ? 66 : 14,
                      12,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          paye ? NuitIcones.valide : NuitIcones.info,
                          size: 26,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            !paye
                                ? 'Paiement annulé\u00A0: rien n’a été débité.'
                                : upToDate
                                    ? 'Merci\u00A0! Ton paiement est reçu.'
                                    : 'Merci\u00A0! Paiement reçu. '
                                        'L’abonnement se met à jour dans '
                                        'quelques instants.',
                            style: NuitTexte.texte,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (paye && !upToDate)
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
        ClubSubscriptionSection(paiementRecu: paye && !upToDate),
        if (!accepte) contrat,
        const ClubInvoicesList(),
        if (accepte) contrat,
        const ClubStorageCard(),
        const ClubContractSection(partie: ClubContractPart.donnees),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // L'abonnement déjà à jour, « dans quelques instants » serait faux.
    final upToDate = ref.watch(clubSubscriptionProvider.select(
      (state) => state.valueOrNull?.state == ClubSubscriptionState.active,
    ));
    final banner = switch (widget.paymentReturn) {
      PaymentReturn.paid when upToDate => 'Merci ! Ton paiement est reçu.',
      PaymentReturn.paid =>
        'Merci ! Paiement reçu par Stripe. L’abonnement se met à jour dans '
            'quelques instants.',
      PaymentReturn.canceled => 'Paiement annulé : rien n’a été débité.',
      PaymentReturn.none => null,
    };
    if (NouveauDesign.actif) return _nuit(upToDate: upToDate);
    return Scaffold(
      appBar: PfAppBar(title: const Text('Abonnement')),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          key: const Key('club-subscription-page'),
          padding: const EdgeInsets.all(16),
          children: [
            if (banner != null) ...[
              Card(
                key: const Key('club-payment-return'),
                margin: EdgeInsets.zero,
                color: scheme.secondaryContainer,
                child: ListTile(
                  title: Text(
                    banner,
                    style: TextStyle(color: scheme.onSecondaryContainer),
                  ),
                  trailing: widget.paymentReturn == PaymentReturn.paid
                      ? IconButton(
                          tooltip: 'Actualiser',
                          icon: const Icon(Icons.refresh_outlined),
                          color: scheme.onSecondaryContainer,
                          onPressed: _reload,
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 16),
            ],
            const ClubSubscriptionSection(),
            const SizedBox(height: 20),
            const ClubInvoicesList(),
          ],
        ),
      ),
    );
  }
}
