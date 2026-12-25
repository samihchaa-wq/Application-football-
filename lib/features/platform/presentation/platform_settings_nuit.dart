part of 'platform_settings_section.dart';

class _ReglagesNuit extends ConsumerWidget {
  const _ReglagesNuit();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offre = ref.watch(platformBillingSettingsProvider);
    final alertes = ref.watch(platformAlertsProvider);
    return Column(
      key: const Key('platform-settings'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NuitBulle(
          titre: 'Offre',
          child: switch (offre) {
            AsyncValue(:final value?) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NuitLignes([
                    GestRang(
                      'Tarif des nouveaux clubs',
                      '${formatEuros(value.basePriceCents)} par an',
                    ),
                    GestRang(
                      'Essai gratuit',
                      AppFormats.counted(value.trialDays, 'jour'),
                    ),
                  ]),
                  const Divider(height: 1),
                  Padding(
                    padding: NuitBulle.dans,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Les clubs déjà inscrits gardent leur tarif.',
                          style: NuitTexte.texte.enGris,
                        ),
                        const SizedBox(height: 8),
                        NuitBouton.noir(
                          'Modifier l’offre',
                          key: const Key('platform-offer-edit'),
                          onTap: () => _editOffer(context, ref, value),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            AsyncValue(isLoading: true) =>
              const NuitLigne(nom: 'Un instant…', apres: NuitAttend()),
            _ => NuitLigne(
                icone: NuitIcones.sansReseau,
                nom: 'Offre indisponible',
                dit: 'Touche pour réessayer.',
                iconeFin: NuitIcones.recharger,
                onTap: () => ref.invalidate(platformBillingSettingsProvider),
              ),
          },
        ),
        const PlatformSellerCard(),
        _stripe(alertes),
      ],
    );
  }

  Widget _stripe(AsyncValue<PlatformAlerts> alertes) {
    final s = alertes.valueOrNull?.stripe;
    return GestListe(
      'Paiement par carte, par Stripe',
      key: const Key('platform-stripe'),
      [
        if (s == null)
          NuitLigne(
            nom: alertes.isLoading ? 'Un instant…' : 'État indisponible.',
          )
        else ...[
          if (s.lastEventAt == null)
            const NuitLigne(
              nom: 'Aucun paiement confirmé pour l’instant.',
            )
          else ...[
            GestRang(
              'Mode',
              s.lastLivemode == true ? 'En réel' : 'En test',
              etat: s.lastLivemode == true ? CockpitKind.ok : CockpitKind.warn,
            ),
            GestRang(
              'Dernier paiement confirmé',
              platformDay(s.lastEventAt),
            ),
          ],
          GestRang('Confirmations cette semaine', '${s.events7d}'),
          GestRang(
            'En échec',
            '${s.failures7d}',
            etat: s.failures7d == 0 ? CockpitKind.ok : CockpitKind.warn,
            dit: s.lastFailureError,
          ),
        ],
      ],
    );
  }
}

extension _OffreNuit on _OfferDialogState {
  Widget _nuit() {
    final essai = int.tryParse(_trial.text.trim());
    return GestFeuille(
      titre: 'Offre',
      cle: const Key('platform-offer-save'),
      oui: 'Enregistrer',
      surOui: _save,
      occupe: _saving,
      panne: _faute ? null : _error,
      note: 'Pense à mettre à jour les conditions d’abonnement.',
      champs: [
        NuitChamp(
          champKey: const Key('platform-offer-price'),
          nom: 'Tarif annuel des nouveaux clubs, en euros',
          controleur: _price,
          clavier: const TextInputType.numberWithOptions(decimal: true),
          erreur: _faute && parseEurosToCents(_price.text) == null
              ? 'Écris un tarif, par exemple 79 ou 59,50.'
              : null,
        ),
        NuitChamp(
          champKey: const Key('platform-offer-trial'),
          nom: 'Essai gratuit, en jours',
          controleur: _trial,
          clavier: TextInputType.number,
          erreur: _faute && (essai == null || essai < 0 || essai > 365)
              ? 'Entre 0 et 365 jours.'
              : null,
        ),
      ],
    );
  }
}
