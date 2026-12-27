part of 'platform_billing_panel.dart';

/// Une fenêtre de saisie : une feuille dans le nouveau design.
Future<T?> gestFenetre<T>(BuildContext context, WidgetBuilder contenu) =>
    NouveauDesign.actif
        ? nuitFeuilleLibre<T>(context, contenu: contenu)
        : showDialog<T>(context: context, builder: contenu);

String gestDans(int jours) => jours < 0
    ? 'dépassé'
    : jours == 0
        ? 'aujourd’hui'
        : 'dans ${AppFormats.counted(jours, 'jour')}';

String gestTaux(double v) {
  final t = v.toStringAsFixed(1);
  return (t.endsWith('.0') ? t.substring(0, t.length - 2) : t)
      .replaceAll('.', ',');
}

String gestAnciennete(DateTime? depuis, DateTime now) {
  final t = formatSeniority(depuis, now);
  final j = RegExp(r'^(\d+) j$').firstMatch(t);
  return j != null
      ? AppFormats.counted(int.parse(j[1]!), 'jour')
      : t[0].toLowerCase() + t.substring(1);
}

String gestDuree(int mois, int jours) => [
      if (mois > 0) '$mois mois',
      if (jours > 0) AppFormats.counted(jours, 'jour'),
    ].join(' et ');

String _moyen(String methode) =>
    methode == 'carte' ? 'Carte' : platformPaymentMethods[methode] ?? 'Autre';

/// Toujours avec l'année : une échéance se lit de loin.
String _jour(DateTime? d) =>
    d == null ? platformDay(null) : nuitJourEnMots(d.toClub(), annee: true);

String gestMoyen(String? methode) => _moyen(methode ?? 'autre');

/// La fiche d'un club : l'abonnement d'abord, puis les chiffres et le reste.
class PlatformClubNuit extends ConsumerWidget {
  const PlatformClubNuit({required this.team, required this.now, super.key});

  final PlatformTeam team;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lu = ref.watch(platformBillingProvider(team.id));
    final b = lu.valueOrNull;
    return Column(
      key: const Key('platform-billing-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (b != null)
          _abonnement(context, ref, b)
        else if (lu.isLoading)
          const NuitSeule.attend()
        else
          NuitSeule(
            icone: NuitIcones.sansReseau,
            titre: 'Paiements indisponibles',
            texte: 'Réessaie dans un instant.',
            bouton: NuitBouton.noir(
              'Réessayer',
              onTap: () => ref.invalidate(platformBillingProvider(team.id)),
            ),
          ),
        _chiffres(),
        if (b != null) ...[
          _gerer(context, ref, b),
          _paiements(context, ref, b),
          _contacts(context, b),
        ],
        _details(),
      ],
    );
  }

  bool get _suspendu => team.status == 'suspended';

  Widget _abonnement(BuildContext context, WidgetRef ref, PlatformBilling b) {
    final actes = _SubscriptionCard(team: team, billing: b);
    final fin = b.isTrial ? b.trialEndsAt : b.currentPeriodEnd;
    final auto = b.autoSuspendedAt != null;
    final String? dit;
    if (_suspendu) {
      dit = auto
          ? 'Un paiement ou une période offerte rouvre l’accès aussitôt.'
          : 'Un paiement ne rouvre pas l’accès : c’est à toi de le rouvrir.';
    } else if (b.suspensionOn != null) {
      final quand = platformDay(b.suspensionOn) == platformDay(fin)
          ? 'd’ici là'
          : 'd’ici le ${platformDay(b.suspensionOn)}';
      dit = 'Sans paiement $quand, l’accès se coupe tout seul. Le club est '
          'prévenu par e-mail 10 jours avant.';
    } else {
      dit = null;
    }
    return NuitBulle(
      titre: 'Abonnement',
      droite: _suspendu
          ? 'Suspendu'
          : team.isTrial
              ? 'Mois gratuit'
              : team.subscriptionStatus == 'active'
                  ? 'Abonné'
                  : team.subscriptionLabel,
      teinte: _suspendu
          ? NuitTeinte.bordeaux
          : b.isTrial
              ? NuitTeinte.or
              : NuitTeinte.vert,
      interieur: NuitBulle.dans,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _suspendu
                ? auto
                    ? 'Suspendu pour impayé'
                    : 'Suspendu par toi'
                : b.isTrial
                    ? 'Essai jusqu’au ${_jour(fin)}'
                    : fin == null
                        ? 'Abonnement sans échéance'
                        : 'Payé jusqu’au ${_jour(fin)}',
            style: NuitTexte.grand,
          ),
          if (dit != null) ...[
            const SizedBox(height: 4),
            Text(dit, style: NuitTexte.texte.enGris),
          ],
          if (b.notes != null) ...[
            const SizedBox(height: 8),
            Text('Note : ${b.notes}', style: NuitTexte.texte.enGris),
          ],
          const SizedBox(height: 8),
          NuitBouton.rouge(
            'Noter un paiement reçu',
            key: const Key('platform-record-payment'),
            onTap: () => actes._recordPayment(context, ref),
          ),
          const SizedBox(height: 8),
          NuitBouton.noir(
            b.isTrial ? 'Prolonger l’essai' : 'Offrir une période',
            key: const Key('platform-grant-period'),
            onTap: () => actes._grant(context, ref),
          ),
        ],
      ),
    );
  }

  Widget _chiffres() {
    String n(int? v) => v == null ? 'Non mesuré' : '$v';
    return NuitBulle(
      child: GestTuiles([
        GestTuile(
          'À payer',
          team.amountDueCents == null
              ? 'Non mesuré'
              : formatEuros(team.amountDueCents!),
          'par an',
        ),
        GestTuile(
          'Effectif',
          n(team.players),
          team.members == null
              ? 'Comptes non mesurés'
              : AppFormats.counted(team.members!, 'compte'),
        ),
        GestTuile(
          'Visites par jour',
          team.visitsPerDay == null
              ? 'Non mesuré'
              : gestTaux(team.visitsPerDay!),
          '${n(team.visits30d)} sur 30 jours',
        ),
        GestTuile(
          'Cette semaine',
          n(team.people7d),
          (team.people7d ?? 0) > 1 ? 'personnes venues' : 'personne venue',
        ),
      ]),
    );
  }

  Widget _gerer(BuildContext context, WidgetRef ref, PlatformBilling b) {
    final actes = _SubscriptionCard(team: team, billing: b);
    return GestListe('Gérer', [
      NuitLigne(
        key: const Key('platform-club-terms'),
        nom: 'Tarif et note',
        etat: formatEuros(b.basePriceCents ?? 0),
        couleurEtat: NuitCouleurs.encre,
        onTap: () => actes._terms(context, ref),
      ),
      NuitLigne(
        key: const Key('platform-billing-details'),
        nom: 'Adresse de facturation',
        dit: [
              b.billingName,
              b.billingAddress ?? b.contact.postalAddress,
            ].whereType<String>().join(', ').ifEmpty ??
            'Non renseignée',
        onTap: () => actes._billingDetails(context, ref),
      ),
      NuitLigne(
        key: const Key('platform-club-access'),
        nom: _suspendu ? 'Rouvrir l’accès' : 'Suspendre l’accès',
        onTap: () => actes._toggleAccess(context, _suspendu),
      ),
    ]);
  }

  Widget _paiements(BuildContext context, WidgetRef ref, PlatformBilling b) =>
      b.payments.isEmpty && b.grants.isEmpty
          ? const GestMot('Paiements', 'Aucun paiement noté pour ce club.')
          : GestListe('Paiements', [
              for (final p in b.payments)
                NuitLigne(
                  key: ValueKey('platform-payment-${p.id}'),
                  nom: _jour(p.receivedOn),
                  dit: [
                    '${_moyen(p.method)}, ${p.invoiceNumber == null ? 'facture en attente' : 'facture ${p.invoiceNumber}'}',
                    if (p.refundedCents > 0)
                      'Remboursé : ${formatEuros(p.refundedCents)}',
                  ].join('\n'),
                  etat: formatEuros(p.amountCents),
                  couleurEtat: NuitCouleurs.encre,
                  onTap: () => _ouvrePaiement(context, ref, b, p),
                ),
              for (final g in b.grants)
                NuitLigne(
                  nom: '${gestDuree(g.months, g.days)}'
                      '${g.trialExtension ? ' d’essai en plus' : ''}',
                  dit: '${g.reason}\nLe ${platformDay(g.createdAt)}, jusqu’au '
                      '${platformDay(g.periodEnd)}',
                  etat: 'Offert',
                  couleurEtat: NuitCouleurs.encre,
                ),
            ]);

  Future<void> _ouvrePaiement(
    BuildContext context,
    WidgetRef ref,
    PlatformBilling b,
    PlatformPayment p,
  ) async {
    final rendus = b.refunds.where((r) => r.paymentId == p.id);
    final choix = await nuitFeuille<String>(
      context,
      titre: 'Paiement de ${formatEuros(p.amountCents)}',
      texte: [
        '${_moyen(p.method)}, le ${platformDay(p.receivedOn)}.',
        if (p.periodEnd != null) 'Payé jusqu’au ${platformDay(p.periodEnd)}.',
        p.invoiceNumber == null
            ? 'Facture en attente.'
            : 'Facture ${p.invoiceNumber}.',
        if (p.stripeFeeCents != null)
          'Frais de carte : ${formatEuros(p.stripeFeeCents!)}.',
        if (p.reference != null) 'Référence : ${p.reference}.',
        if (p.note != null) p.note!,
      ].join(' '),
      contenu: (context) => NuitLignesFeuille([
        for (final r in rendus)
          NuitLigne(
            icone: NuitIcones.reponse,
            nom: '${formatEuros(r.amountCents)} remboursés',
            dit: [
              '${_moyen(r.method)}, le ${platformDay(r.refundedOn)}, '
                  '${r.creditNoteNumber == null ? 'avoir en attente de la facture' : 'avoir ${r.creditNoteNumber}'}',
              if (r.reason != null) r.reason!,
            ].join('\n'),
          ),
        if (p.receiptUrl != null)
          NuitLigne(
            icone: NuitIcones.facture,
            nom: 'Reçu de la carte',
            onTap: () => launchUrl(Uri.parse(p.receiptUrl!)),
          ),
        if (p.refundableCents <= 0)
          const NuitLigne(
            icone: NuitIcones.check,
            nom: 'Entièrement remboursé',
          )
        else if (p.id != null)
          NuitLigne(
            key: ValueKey('platform-refund-${p.id}'),
            icone: NuitIcones.reponse,
            nom: 'Rembourser',
            onTap: () => Navigator.pop(context, 'rembourse'),
          ),
      ]),
    );
    if (choix == 'rembourse' && context.mounted) {
      await _HistoryCard(team: team, billing: b)._refund(context, ref, p);
    }
  }

  Widget _contacts(BuildContext context, PlatformBilling b) {
    final c = b.contact;
    Widget ligne(IconData icone, String nom, String? valeur) => NuitLigne(
          icone: icone,
          nom: nom,
          dit: valeur ?? 'Non renseigné',
          iconeFin: NuitIcones.copier,
          onTap: valeur == null
              ? null
              : () => copyLinkOrShow(
                    context,
                    link: valeur,
                    title: nom,
                    copiedMessage: 'Copié : $valeur',
                  ),
        );
    const cle = Key('platform-club-contacts');
    const absent = 'Le club n’a pas encore saisi ses coordonnées.';
    final admins = [
      for (final a in b.admins)
        if (a.email != null && a.email != c.email)
          ligne(NuitIcones.personne, 'Admin : ${a.name}', a.email),
    ];
    if (c.isEmpty && admins.isEmpty) {
      return const GestMot('Contacts', absent, key: cle);
    }
    return GestListe(
      'Contacts',
      key: cle,
      [
        if (c.isEmpty)
          const NuitLigne(nom: absent)
        else ...[
          ligne(
            NuitIcones.personne,
            b.admins.any((a) => a.name == c.name)
                ? 'Personne à contacter, admin'
                : 'Personne à contacter',
            c.name,
          ),
          ligne(NuitIcones.mail, 'E-mail du club', c.email),
          ligne(NuitIcones.telephone, 'Téléphone', c.phone),
          if (c.postalAddress != null)
            ligne(NuitIcones.locationOn, 'Adresse', c.postalAddress),
          if (c.registrationNumber != null)
            ligne(NuitIcones.document, 'RNA ou SIRET', c.registrationNumber),
        ],
        ...admins,
      ],
    );
  }

  Widget _details() => NuitBullePliable(
        titre: 'Plus de détails',
        child: NuitLignes([
          GestRang(
            'Sur l’appli depuis',
            gestAnciennete(team.createdAt, now),
            dit: team.createdAt == null ? null : platformDay(team.createdAt),
          ),
          GestRang(
            'Total payé',
            team.paidCents == null
                ? 'Non mesuré'
                : formatEuros(team.paidCents!),
          ),
          GestRang(
            'Dernier paiement',
            team.lastPaymentOn == null
                ? 'Aucun'
                : platformDay(team.lastPaymentOn),
          ),
          GestRang(
            'Matchs créés',
            team.matches == null ? 'Non mesuré' : '${team.matches}',
          ),
          GestRang(
            'Dernière visite',
            team.lastVisitOn == null
                ? 'Non mesurée'
                : platformDay(team.lastVisitOn),
          ),
          if (team.deletionAt != null)
            GestRang(
              'Effacement prévu si impayé',
              platformDay(team.deletionAt),
              etat: CockpitKind.warn,
            ),
        ]),
      );
}

// ---------------------------------------------------------------------------
// Les feuilles
// ---------------------------------------------------------------------------

/// Une feuille de saisie : son titre, ses champs, Annuler et le bouton rouge.
class GestFeuille extends StatelessWidget {
  const GestFeuille({
    required this.titre,
    required this.champs,
    required this.oui,
    required this.surOui,
    required this.occupe,
    this.note,
    this.panne,
    this.cle,
    super.key,
  });

  final String titre;
  final List<Widget> champs;
  final String oui;
  final VoidCallback surOui;
  final bool occupe;
  final String? note;

  /// Le serveur a refusé : le mot n'appartient à aucun champ.
  final String? panne;
  final Key? cle;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            namesRoute: true,
            child: Text(titre, style: NuitTexte.grand),
          ),
          for (final c in champs) ...[const SizedBox(height: 12), c],
          if (note != null) ...[
            const SizedBox(height: 12),
            Text(note!, style: NuitTexte.petit.enGris),
          ],
          if (panne != null) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                panne!,
                style: NuitTexte.texte.copyWith(color: NuitCouleurs.non),
              ),
            ),
          ],
          const SizedBox(height: 16),
          NuitDuo(
            NuitBouton.noir(
              'Annuler',
              onTap: occupe ? null : () => Navigator.of(context).pop(),
            ),
            NuitBouton.rouge(oui, key: cle, occupe: occupe, onTap: surOui),
          ),
        ],
      );
}

/// Un choix parmi quelques cases, avec son titre.
class _Cases<T> extends StatelessWidget {
  const _Cases({
    required this.nom,
    required this.choix,
    required this.valeur,
    required this.onChange,
    this.colonnes = 2,
  });

  final String nom;
  final List<(T, String)> choix;
  final T valeur;
  final ValueChanged<T> onChange;
  final int colonnes;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(nom, style: NuitTexte.texte),
          const SizedBox(height: 6),
          for (var i = 0; i < choix.length; i += colonnes) ...[
            if (i > 0) const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = i; j < i + colonnes; j++) ...[
                    if (j > i) const SizedBox(width: 8),
                    Expanded(
                      child: j < choix.length
                          ? NuitTuile(
                              key: ValueKey('gest-${choix[j].$1}'),
                              texte: choix[j].$2,
                              choisi: choix[j].$1 == valeur,
                              onTap: () => onChange(choix[j].$1),
                            )
                          : const SizedBox(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
}

const _nombre = TextInputType.numberWithOptions(decimal: true);

extension _PaiementNuit on _RecordPaymentDialogState {
  Widget _nuit() => GestFeuille(
        titre: 'Paiement reçu',
        cle: const Key('platform-payment-save'),
        oui: 'Noter le paiement',
        surOui: _save,
        occupe: saving,
        panne: panne,
        note: 'Il ouvre une année d’abonnement et crée une facture.',
        champs: [
          NuitChamp(
            champKey: const Key('platform-payment-amount'),
            nom: 'Montant reçu, en euros',
            controleur: _amount,
            clavier: _nombre,
            erreur: faute == null
                ? null
                : 'Écris un montant, par exemple 79 ou 79,50.',
          ),
          _Cases<String>(
            nom: 'Moyen',
            choix: [
              for (final e in platformPaymentMethods.entries) (e.key, e.value),
            ],
            valeur: _method,
            onChange: (v) => redessine(() => _method = v),
          ),
          NuitValeur(
            nom: 'Reçu le',
            valeur: nuitJourEnMots(_receivedOn, annee: true),
            icone: NuitIcones.jour,
            onTap: _pickDate,
          ),
          NuitChamp(
            champKey: const Key('platform-payment-reference'),
            nom: 'Référence ou note',
            aide: 'Facultatif.',
            controleur: _reference,
            max: 120,
          ),
        ],
      );
}

extension _OffreNuit on _GrantDialogState {
  Widget _nuit() => GestFeuille(
        titre: widget.trial ? 'Prolonger l’essai' : 'Offrir une période',
        cle: const Key('platform-grant-save'),
        oui: widget.trial ? 'Prolonger' : 'Offrir',
        surOui: _save,
        occupe: saving,
        panne: panne,
        note: widget.trial
            ? 'La durée s’ajoute à la fin de l’essai.'
            : 'La durée s’ajoute à la fin de l’abonnement. Aucune facture.',
        champs: [
          _Cases<(int, int)>(
            nom: 'Durée',
            colonnes: 3,
            choix: [
              for (final c in _GrantDialogState._choices)
                (c, gestDuree(c.$1, c.$2)),
            ],
            valeur: _choice,
            onChange: (v) => redessine(() => _choice = v),
          ),
          NuitChamp(
            champKey: const Key('platform-grant-reason'),
            nom: 'Motif',
            exemple: 'Club pilote, geste commercial…',
            controleur: _reason,
            max: 300,
            erreur: faute == null ? null : 'Écris un motif.',
          ),
        ],
      );
}

extension _RemboursementNuit on _RefundDialogState {
  Widget _nuit() {
    final attente = _pending;
    if (attente != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Remboursement en attente', style: NuitTexte.grand),
          const SizedBox(height: 8),
          Text(attente.message, style: NuitTexte.texte.enGris),
          const SizedBox(height: 20),
          NuitBouton.noir(
            'Fermer',
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      );
    }
    return GestFeuille(
      titre: 'Rembourser',
      cle: const Key('platform-refund-save'),
      oui: 'Rembourser',
      surOui: _save,
      occupe: saving,
      panne: panne,
      note: 'Hors carte, l’argent se rend de ton côté : ici, tu le notes. '
          'Tout rembourser retire l’année en cours.',
      champs: [
        NuitChamp(
          champKey: const Key('platform-refund-amount'),
          nom: 'Montant, en euros',
          controleur: _amount,
          clavier: _nombre,
          erreur: faute == null
              ? null
              : faute!.startsWith('Au plus')
                  ? faute
                  : 'Écris un montant, par exemple 29 ou 29,50.',
        ),
        _Cases<String>(
          nom: 'Comment',
          choix: [
            if (widget.payment.refundableByCard) ('carte', 'Sur la carte'),
            for (final e in platformPaymentMethods.entries) (e.key, e.value),
          ],
          valeur: _method,
          onChange: (v) => redessine(() => _method = v),
        ),
        NuitChamp(
          champKey: const Key('platform-refund-reason'),
          nom: 'Motif',
          aide: 'Écrit sur l’avoir : le club le lira.',
          controleur: _reason,
          max: 300,
        ),
        NuitCoche(
          key: const Key('platform-refund-remove-access'),
          texte: 'Retirer aussi l’accès du club',
          valeur: _removeAccess,
          onChange: saving ? null : (v) => redessine(() => _removeAccess = v),
        ),
      ],
    );
  }
}

extension _TarifNuit on _TermsDialogState {
  Widget _nuit() => GestFeuille(
        titre: 'Tarif et note',
        cle: const Key('platform-terms-save'),
        oui: 'Enregistrer',
        surOui: _save,
        occupe: saving,
        panne: panne,
        champs: [
          NuitChamp(
            champKey: const Key('platform-terms-price'),
            nom: 'Tarif annuel de ce club, en euros',
            controleur: _price,
            clavier: _nombre,
            erreur: faute == null
                ? null
                : 'Écris un tarif, par exemple 79 ou 59,50.',
          ),
          NuitChamp(
            champKey: const Key('platform-terms-notes'),
            nom: 'Note interne',
            aide: 'Visible par toi seul.',
            controleur: _notes,
            max: 2000,
            lignes: 3,
          ),
        ],
      );
}

extension _AdresseNuit on _BillingDetailsDialogState {
  Widget _nuit() => GestFeuille(
        titre: 'Adresse de facturation',
        cle: const Key('platform-billing-details-save'),
        oui: 'Enregistrer',
        surOui: _save,
        occupe: saving,
        panne: panne,
        champs: [
          NuitChamp(nom: 'Nom facturé', controleur: _name, max: 120),
          NuitChamp(
            champKey: const Key('platform-billing-details-address'),
            nom: 'Adresse',
            aide: 'Vide : l’adresse donnée par le club sert.',
            controleur: _address,
            max: 300,
            lignes: 2,
          ),
        ],
      );
}
