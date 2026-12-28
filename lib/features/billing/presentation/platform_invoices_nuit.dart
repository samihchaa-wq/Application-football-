part of 'platform_invoices_section.dart';

class _FacturesNuit extends ConsumerWidget {
  const _FacturesNuit({required this.save});

  final FileSaver save;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lu = ref.watch(platformInvoicesProvider);
    final liste = lu.valueOrNull;
    if (liste == null) {
      return GestListe('Factures', [
        if (lu.isLoading)
          const NuitLigne(nom: 'Un instant…', apres: NuitAttend())
        else
          NuitLigne(
            icone: NuitIcones.sansReseau,
            nom: 'Factures indisponibles',
            dit: 'Touche pour réessayer.',
            iconeFin: NuitIcones.recharger,
            onTap: () => ref.invalidate(platformInvoicesProvider),
          ),
      ]);
    }
    final attente = liste.where((i) => !i.isIssued).toList();
    final emises = liste.where((i) => i.isIssued).toList();
    final pretes = attente.where((i) => i.blocker == null).length;
    final actes = _ActesFactures(invoices: liste, save: save);
    return Column(
      key: const Key('platform-invoices'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (attente.isNotEmpty)
          NuitBulle(
            teinte: NuitTeinte.or,
            titre: attente.length > 1
                ? 'Factures en attente'
                : pretes == 1
                    ? 'Facture prête'
                    : 'Facture en attente',
            droite: attente.length > 1 ? '${attente.length}' : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NuitLignes([
                  for (final i in attente) _enAttente(context, ref, i),
                ]),
                if (pretes > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: NuitBouton.rouge(
                      pretes == 1
                          ? 'Émettre la facture'
                          : 'Émettre les $pretes factures prêtes',
                      key: const Key('platform-invoices-issue'),
                      onTap: () => actes._issue(context),
                    ),
                  ),
              ],
            ),
          ),
        if (emises.isEmpty)
          const GestMot('Factures émises', 'Aucune facture émise.')
        else
          NuitBulle(
            titre: 'Factures émises',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NuitLignes([
                  for (final i in emises)
                    NuitLigne(
                      nom: i.number!,
                      dit: i.buyerName,
                      etat: formatEuros(i.amountCents),
                      couleurEtat: NuitCouleurs.encre,
                      iconeFin: NuitIcones.telecharger,
                      onTap: () => _pdf(context, i, save),
                    ),
                ]),
                Padding(
                  padding: NuitBulle.dans,
                  child: NuitBouton.noir(
                    'Livre des recettes',
                    key: const Key('platform-invoices-export'),
                    onTap: () => actes._export(context, ref, emises),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _enAttente(BuildContext context, WidgetRef ref, Invoice i) {
    final acte = _ActesFactureEnAttente(
      invoice: i,
    );
    final adresse =
        i.blocker == InvoiceBlocker.buyerAddress && i.clubId != null;
    return Column(
      key: ValueKey('platform-pending-invoice-${i.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  i.blocker == null ? NuitIcones.facture : NuitIcones.hourglass,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${i.buyerName ?? 'Club'}, '
                        '${formatEuros(i.amountCents)}',
                        style: NuitTexte.texte,
                      ),
                      Text(
                        'Payé le ${nuitJourEnMots(i.receivedOn)}. '
                        '${switch (i.blocker) {
                          null => 'Il ne manque plus rien.',
                          InvoiceBlocker.seller =>
                            'Il manque tes coordonnées, dont le SIRET.',
                          InvoiceBlocker.buyerAddress =>
                            'Il manque l’adresse du club.',
                          InvoiceBlocker.clubDeleted =>
                            'Club supprimé : à écarter.',
                        }}',
                        style: NuitTexte.petit.enGris,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (adresse) ...[
                NuitBouton.noir(
                  'Saisir l’adresse du club',
                  key: ValueKey('platform-invoice-buyer-${i.id}'),
                  onTap: () => acte._buyer(context, ref),
                ),
                const SizedBox(height: 8),
              ],
              NuitDuo(
                ecart: 8,
                NuitBouton.noir('Aperçu', onTap: () => _pdf(context, i, save)),
                NuitBouton.noir(
                  'Écarter',
                  key: ValueKey('platform-invoice-discard-${i.id}'),
                  onTap: () => acte._discard(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

extension _VendeurNuit on PlatformSellerCard {
  Widget _nuit(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<InvoiceSettings> lu,
  ) {
    final v = lu.valueOrNull;
    return NuitBulle(
      titre: 'Tes coordonnées sur les factures',
      teinte: v?.ready == false ? NuitTeinte.or : NuitTeinte.ardoise,
      interieur: NuitBulle.dans,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            v == null
                ? lu.isLoading
                    ? 'Un instant…'
                    : 'Coordonnées indisponibles. Réessaie dans un instant.'
                : v.ready
                    ? 'Elles sont complètes : les factures peuvent partir.'
                    : 'Incomplètes. Les factures attendent ton nom, ton '
                        'adresse, ton SIRET et ton e-mail.',
            key: const Key('platform-invoice-settings-status'),
            style: NuitTexte.texte.enGris,
          ),
          if (v != null) ...[
            const SizedBox(height: 8),
            NuitBouton.noir(
              '${v.ready ? 'Modifier' : 'Compléter'} mes coordonnées',
              key: const Key('platform-invoice-settings-edit'),
              onTap: () => _edit(context, ref, v),
            ),
          ],
        ],
      ),
    );
  }
}

extension _FeuilleVendeurNuit on _SellerDialogState {
  Widget _nuit() => GestFeuille(
        titre: 'Tes coordonnées',
        cle: const Key('platform-invoice-seller-save'),
        oui: 'Enregistrer',
        surOui: _save,
        occupe: _saving,
        panne: _faute ? null : _error,
        champs: [
          NuitChamp(
            champKey: const Key('platform-invoice-seller-name'),
            nom: 'Nom',
            aide: 'Tel qu’inscrit, suivi de «\u00A0EI\u00A0».',
            controleur: _name,
            max: 120,
          ),
          NuitChamp(
            champKey: const Key('platform-invoice-seller-address'),
            nom: 'Adresse',
            controleur: _address,
            max: 300,
            grandit: true,
          ),
          NuitChamp(
            champKey: const Key('platform-invoice-seller-siret'),
            nom: 'SIRET',
            aide: '14 chiffres. Laisse vide si tu ne l’as pas encore.',
            controleur: _siret,
            clavier: TextInputType.number,
            erreur: _faute ? 'Le SIRET a 14 chiffres.' : null,
          ),
          NuitChamp(
            champKey: const Key('platform-invoice-seller-email'),
            nom: 'E-mail de contact',
            controleur: _email,
            clavier: TextInputType.emailAddress,
          ),
        ],
      );
}

extension _FeuilleClubNuit on _BuyerDialogState {
  Widget _nuit() => GestFeuille(
        titre: 'Adresse du club',
        cle: const Key('platform-invoice-buyer-save'),
        oui: 'Enregistrer',
        surOui: _save,
        occupe: _saving,
        panne: _faute ? null : _error,
        note: 'Imprimée sur cette facture et sur les suivantes de ce club.',
        champs: [
          NuitChamp(
            champKey: const Key('platform-invoice-buyer-name'),
            nom: 'Nom facturé',
            controleur: _name,
            max: 120,
          ),
          NuitChamp(
            champKey: const Key('platform-invoice-buyer-address'),
            nom: 'Adresse',
            exemple: 'Rue, code postal, ville',
            controleur: _address,
            max: 300,
            grandit: true,
            erreur: _faute ? 'Écris l’adresse complète du club.' : null,
          ),
        ],
      );
}
