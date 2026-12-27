// L'abonnement du club, son contrat, son espace photos et ses factures, avec
// les données de la maquette (docs/refonte/ecrans/abonnement).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/admin/presentation/club_subscription_page.dart';
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/billing/domain/invoice.dart';
import 'package:petit_filet/features/club/data/club_contract_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/legal/domain/legal_documents.dart';
import 'package:petit_filet/features/platform/domain/platform_cash.dart';

import 'accueil_outils.dart';
import 'photo_outils.dart';

DateTime _le(int annee, int mois, int jour) =>
    ClubTime.fromWallClock(DateTime(annee, mois, jour));

class _Cas {
  const _Cas(
    this.etat, {
    this.essai,
    this.jours = 0,
    this.fin,
    this.coupe,
    this.facture,
    this.avoir = false,
    this.adresse = false,
    this.contrat = clubContractVersion,
    this.mo = 50,
    this.retour = PaymentReturn.none,
  });

  final ClubSubscriptionState etat;
  final DateTime? essai;
  final int jours;
  final DateTime? fin;
  final DateTime? coupe;

  /// La période payée de la facture F-2026-0012.
  final (String, String)? facture;
  final bool avoir;

  /// Il manque l'adresse du club pour créer la facture.
  final bool adresse;
  final String contrat;
  final int mo;
  final PaymentReturn retour;
}

const _annee = ('2026-07-20', '2027-07-19');

final _cas = <String, _Cas>{
  'essai': _Cas(
    ClubSubscriptionState.trial,
    essai: _le(2027, 1, 20),
    jours: 27,
    coupe: _le(2027, 1, 27),
  ),
  'essai-bientot': _Cas(
    ClubSubscriptionState.trialEnding,
    essai: _le(2026, 12, 29),
    jours: 5,
    coupe: _le(2027, 1, 5),
  ),
  'essai-fini': _Cas(
    ClubSubscriptionState.toPay,
    essai: _le(2026, 12, 20),
    coupe: _le(2026, 12, 27),
  ),
  'actif': _Cas(
    ClubSubscriptionState.active,
    fin: _le(2027, 7, 20),
    facture: _annee,
  ),
  'renouveler': _Cas(
    ClubSubscriptionState.active,
    fin: _le(2027, 1, 12),
    coupe: _le(2027, 1, 19),
    facture: ('2026-01-13', '2027-01-12'),
  ),
  'termine': _Cas(
    ClubSubscriptionState.active,
    fin: _le(2026, 12, 20),
    coupe: _le(2026, 12, 27),
    facture: ('2025-12-21', '2026-12-20'),
  ),
  'avoir': const _Cas(
    ClubSubscriptionState.canceled,
    facture: _annee,
    avoir: true,
  ),
  'merci': _Cas(
    ClubSubscriptionState.trial,
    essai: _le(2027, 1, 20),
    jours: 27,
    coupe: _le(2027, 1, 27),
    retour: PaymentReturn.paid,
  ),
  'annule': _Cas(
    ClubSubscriptionState.trial,
    essai: _le(2027, 1, 20),
    jours: 27,
    coupe: _le(2027, 1, 27),
    retour: PaymentReturn.canceled,
  ),
  'en-attente': _Cas(
    ClubSubscriptionState.pastDue,
    coupe: _le(2026, 12, 30),
    facture: _annee,
  ),
  'adresse': _Cas(
    ClubSubscriptionState.active,
    fin: _le(2027, 7, 20),
    adresse: true,
  ),
  'contrat': _Cas(
    ClubSubscriptionState.active,
    fin: _le(2027, 7, 20),
    facture: _annee,
    contrat: '2026-09-02',
  ),
  'photos-plein': _Cas(
    ClubSubscriptionState.active,
    fin: _le(2027, 7, 20),
    facture: _annee,
    mo: 188,
  ),
};

void main() {
  Future<void> ouvre(WidgetTester t, _Cas? cas, [double hauteur = 845]) async {
    telephone(t, hauteur);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      appli(
        ClubSubscriptionPage(paymentReturn: cas?.retour ?? PaymentReturn.none),
        onglet: 0,
        reglages: [
          clubSubscriptionProvider.overrideWith((ref) async {
            if (cas == null) throw Exception('pas de réseau');
            return ClubSubscription(
              state: cas.etat,
              trialEndsAt: cas.essai,
              trialDaysLeft: cas.jours,
              currentPeriodEnd: cas.fin,
              billablePlayers: 24,
              basePriceCents: 7900,
              yearlyAmountCents: 7900,
              suspensionOn: cas.coupe,
              invoiceNeedsAddress: cas.adresse,
            );
          }),
          clubContractProvider.overrideWith(
            (ref) async => ClubContract(acceptedVersion: cas?.contrat),
          ),
          clubStorageUsageProvider.overrideWith(
            (ref) async => ClubStorageUsage(
              usedBytes: (cas?.mo ?? 0) * 1024 * 1024,
              quotaBytes: 200 * 1024 * 1024,
            ),
          ),
          clubCreditNotesProvider.overrideWith(
            (ref) async => [
              if (cas?.avoir ?? false)
                CreditNote.fromJson(const {
                  'id': 'a',
                  'number': 'A-2026-0002',
                  'refunded_on': '2026-09-02',
                  'amount_cents': 7900,
                  'invoice_number': 'F-2026-0012',
                }),
            ],
          ),
          clubInvoicesProvider.overrideWith(
            (ref) async => [
              if (cas?.facture case (final du, final au))
                Invoice.fromJson({
                  'id': 'f',
                  'status': 'issued',
                  'number': 'F-2026-0012',
                  'issued_on': du,
                  'amount_cents': 7900,
                  'payment_method': 'carte',
                  'received_on': du,
                  'period_start': du,
                  'period_end': au,
                }),
            ],
          ),
        ],
      ),
    );
    await attends(t);
  }

  photographie('abonnement', (t) async {
    onEst(ClubTime.fromWallClock(DateTime(2026, 12, 24, 12)));
    for (final MapEntry(key: nom, value: cas) in _cas.entries) {
      for (final (h, suite) in [(845.0, ''), (1500.0, '-long')]) {
        await ouvre(t, cas, h);
        await photo(t, 'abonnement-$nom$suite');
      }
    }
    await t.pump(const Duration(seconds: 5));
  });

  photographie('abonnement impossible à charger', (t) async {
    await ouvre(t, null);
    await photo(t, 'abonnement-panne');
  });

  photographie('abonnement, les détails de la maquette', (t) async {
    if (!nouveau) return;
    onEst(ClubTime.fromWallClock(DateTime(2026, 12, 24, 12)));
    // Un trait avant les dates, un entre les deux textes à lire : c'est tout.
    await ouvre(t, _cas['essai'], 2400);
    expect(find.byType(Divider), findsNWidgets(2));
    // La fin de la barre est ronde, comme son début.
    final barre = t.widget<LinearProgressIndicator>(
      find.byKey(const Key('club-storage-usage')),
    );
    expect(barre.borderRadius, BorderRadius.circular(4));
    final prix = find.byKey(const Key('club-subscription-total'));
    final chiffres =
        find.descendant(of: prix, matching: find.text('79\u00A0€'));
    final an = find.descendant(of: prix, matching: find.text('par an'));
    expect(t.widget<Text>(chiffres).style!.fontWeight, FontWeight.w600);
    expect(t.getTopLeft(an).dx - t.getTopRight(chiffres).dx, 8);

    // Le contrat à accepter : la case est avant sa phrase.
    await ouvre(t, _cas['contrat'], 2400);
    expect(find.byType(Divider), findsOneWidget);
    final coche = find.byKey(const Key('club-contract-agree'));
    final phrase = find.textContaining('J’agis au nom du club');
    final icone = find.descendant(
      of: coche,
      matching: find.byIcon(NuitIcones.check),
    );
    expect(t.getCenter(icone).dx, lessThan(t.getTopLeft(phrase).dx));

    // Une facture : son prix en gras, son téléchargement en clair.
    await ouvre(t, _cas['avoir'], 2400);
    final facture = find.byKey(const ValueKey('club-invoice-download-f'));
    final somme = find.descendant(
      of: facture,
      matching: find.text('79\u00A0€'),
    );
    expect(t.widget<Text>(somme).style!.fontWeight, FontWeight.w600);
    final fleche = t.widget<Icon>(
      find.descendant(
        of: facture,
        matching: find.byIcon(NuitIcones.telecharger),
      ),
    );
    expect((fleche.size, fleche.color), (24.0, NuitCouleurs.encre));

    // Le bouton « Actualiser » n'épaissit pas le message.
    await ouvre(t, _cas['merci'], 2400);
    final mot = find.textContaining('Paiement reçu. L’abonnement');
    if (MediaQuery.textScalerOf(t.element(mot)).scale(10) == 10) {
      expect(
        t.getSize(find.byKey(const Key('club-payment-return'))).height,
        t.getSize(mot).height + 24 + NuitMesures.espace,
      );
    }

    // La panne : son dessin, un titre à la taille du texte, un bouton rouge.
    await ouvre(t, null);
    expect(find.byIcon(NuitIcones.erreur), findsOneWidget);
    expect(
      t.widget<Text>(find.text('Impossible de charger l’abonnement')).style,
      NuitTexte.texte.enDemi,
    );
    expect(
      t.widget<NuitBouton>(find.byType(NuitBouton)).rouge,
      isTrue,
    );
  });

  photographie('une date passée n’est plus annoncée', (t) async {
    if (!nouveau) return;
    onEst(ClubTime.fromWallClock(DateTime(2027, 1, 15, 12)));
    await ouvre(t, _cas['essai'], 1500);
    expect(find.text('20 janvier 2027'), findsOneWidget);
    expect(find.text('Un rappel par e-mail.'), findsNothing);
  });
}
