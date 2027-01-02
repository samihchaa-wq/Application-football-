part of 'platform_cash_section.dart';

extension _Nuit on _PlatformCashSectionState {
  DateTime get _maintenant => widget.now ?? ServerClock.now().toClub();

  Widget _nuit(AsyncValue<PlatformLedger> lu) => Column(
        key: const Key('platform-cash'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _periode(lu.valueOrNull),
          if (lu.valueOrNull case final registre?)
            _registre(registre)
          else if (lu.isLoading)
            const NuitSeule.attend()
          else
            NuitSeule(
              icone: NuitIcones.sansReseau,
              titre: 'Caisse indisponible',
              texte: 'Réessaie dans un instant.',
              bouton: NuitBouton.noir(
                'Réessayer',
                onTap: () => ref.invalidate(platformLedgerProvider(_period)),
              ),
            ),
          PlatformInvoicesSection(
            save: widget.save,
          ),
          _Avoirs(save: widget.save),
        ],
      );

  Widget _periode(PlatformLedger? registre) {
    final t = registre?.totals;
    final attente = registre?.feesPending == true;
    final suite = _period.next;
    final moyens = (t?.byMethod.entries.toList() ?? [])
      ..sort((a, b) => b.value.compareTo(a.value));
    String e(int? c) => c == null ? '…' : formatEuros(c);
    return NuitBulle(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                NuitIcone(
                  NuitIcones.prec,
                  key: const Key('platform-cash-previous'),
                  nom: 'Période précédente',
                  onTap: () => _redessine(() => _period = _period.previous),
                ),
                Expanded(
                  child: Text(
                    _period.month == null ? '${_period.year}' : _period.label,
                    key: const Key('platform-cash-period'),
                    textAlign: TextAlign.center,
                    style: NuitTexte.texte.enDemi,
                  ),
                ),
                Opacity(
                  opacity: suite.from.isAfter(_maintenant) ? .35 : 1,
                  child: NuitIcone(
                    NuitIcones.suiv,
                    key: const Key('platform-cash-next'),
                    nom: 'Période suivante',
                    onTap: suite.from.isAfter(_maintenant)
                        ? null
                        : () => _redessine(() => _period = suite),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: NuitOnglets<bool>(
              nom: 'Période',
              dedans: true,
              choix: const [(false, 'Mois'), (true, 'Année')],
              valeur: _period.month == null,
              onChange: (annee) => _redessine(() {
                _period = annee
                    ? _period.asYear
                    : _period.asMonth(
                        _period.year == _maintenant.year
                            ? _maintenant.month
                            : 12,
                      );
              }),
            ),
          ),
          GestTuiles([
            GestTuile(
              'Encaissé',
              e(t?.collectedCents),
              t == null ? '' : AppFormats.counted(t.payments, 'paiement'),
            ),
            GestTuile(
              'Remboursé',
              e(t?.refundedCents),
              t == null ? '' : AppFormats.counted(t.refunds, 'avoir'),
            ),
            GestTuile(
              'Frais de carte',
              attente ? '…' : e(t?.feesCents),
              attente ? 'en attente' : 'pris par Stripe',
            ),
            GestTuile(
              'Net',
              attente ? '…' : e(t?.netCents),
              attente ? 'après frais' : 'ce qui te reste',
            ),
          ]),
          // Un seul moyen de paiement : le registre le dit déjà.
          if (moyens.length > 1) ...[
            NuitLignes([
              for (final m in moyens)
                GestRang(gestMoyen(m.key), formatEuros(m.value)),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _registre(PlatformLedger registre) => registre.entries.isEmpty
      ? const GestMot('Registre', 'Aucun mouvement sur cette période.')
      : NuitBulle(
          titre: 'Registre',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NuitLignes([for (final e in registre.entries) _mouvement(e)]),
              Padding(
                padding: NuitBulle.dans,
                child: NuitBouton.noir(
                  'Exporter dans un tableur',
                  key: const Key('platform-cash-export'),
                  onTap: () => _export(registre),
                ),
              ),
            ],
          ),
        );

  Widget _mouvement(PlatformLedgerEntry e) {
    final piece = switch (e.kind) {
      LedgerKind.payment => 'facture',
      LedgerKind.refund => 'avoir',
      LedgerKind.gift => null,
    };
    final dit = [
      platformDay(e.day),
      if (piece == null) ...[
        // La base écrit « 15 j d'essai en plus, jusqu'au 29/12/2026 ».
        [
          (e.periodLabel ?? 'Période offerte')
              .replaceFirst(RegExp(r', jusqu’au .*$'), '')
              .replaceFirstMapped(
                RegExp(r'(\d+) j\b'),
                (m) => AppFormats.counted(int.parse(m[1]!), 'jour'),
              ),
          if (e.label?.isNotEmpty == true) e.label!,
        ].join(', '),
      ] else ...[
        '${e.kind == LedgerKind.refund ? 'Remboursé, ' : ''}'
            '${e.kind == LedgerKind.refund ? gestMoyen(e.method).toLowerCase() : gestMoyen(e.method)}, '
            '${e.documentNumber == null ? '$piece en attente' : '$piece ${e.documentNumber}'}',
        if (e.feePending) 'Frais de carte en attente',
        if (e.reference?.isNotEmpty == true) e.reference!,
        if (e.refundedCents > 0)
          'Dont ${formatEuros(e.refundedCents)} remboursés',
        if (e.label?.isNotEmpty == true) e.label!,
      ],
    ];
    final club = e.clubId;
    return NuitLigne(
      key: ValueKey('platform-ledger-${e.id}'),
      nom: e.clubName,
      dit: dit.join('\n'),
      etat: piece == null
          ? 'Offert'
          : '${e.amountCents < 0 ? '−' : ''}'
              '${formatEuros(e.amountCents.abs())}',
      couleurEtat: NuitCouleurs.encre,
      onTap: club != null && widget.onOpenClub != null
          ? () => widget.onOpenClub!(club)
          : e.receiptUrl != null
              ? () => launchUrl(Uri.parse(e.receiptUrl!))
              : null,
    );
  }
}

class _Avoirs extends ConsumerWidget {
  const _Avoirs({required this.save});

  final FileSaver save;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lu = ref.watch(platformCreditNotesProvider);
    final liste = lu.valueOrNull;
    if (liste?.isEmpty ?? false) {
      return const GestMot(
        'Avoirs',
        'Aucun remboursement.',
        key: Key('platform-credit-notes'),
      );
    }
    return GestListe('Avoirs', key: const Key('platform-credit-notes'), [
      if (liste == null)
        lu.isLoading
            ? const NuitLigne(nom: 'Un instant…', apres: NuitAttend())
            : NuitLigne(
                icone: NuitIcones.sansReseau,
                nom: 'Avoirs indisponibles',
                dit: 'Touche pour réessayer.',
                iconeFin: NuitIcones.recharger,
                onTap: () => ref.invalidate(platformCreditNotesProvider),
              )
      else
        for (final n in liste)
          NuitLigne(
            nom: n.number ?? 'En attente',
            dit: [
              if (n.buyerName != null) n.buyerName!,
              'Remboursé le ${platformDay(n.refundedOn)}',
              if (!n.isIssued)
                'Numéroté dès que la facture du paiement est émise.',
            ].join('\n'),
            etat: formatEuros(n.amountCents),
            couleurEtat: NuitCouleurs.encre,
            iconeFin: NuitIcones.telecharger,
            onTap: n.isIssued
                ? () async {
                    try {
                      await downloadCreditNotePdf(n, save: save);
                    } catch (error) {
                      if (context.mounted) {
                        nuitMot(context, humanizeError(error));
                      }
                    }
                  }
                : null,
          ),
    ]);
  }
}
