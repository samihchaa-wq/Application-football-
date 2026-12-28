part of 'platform_control_page.dart';

/// Où on est dans le poste de contrôle : le retour revient d'où on venait.
typedef _Lieu = ({int section, String? club, String? service, String? plus});

const _rubriques = [
  (NuitIcones.home, 'Accueil'),
  (NuitIcones.grille, 'Services'),
  (NuitIcones.groupe, 'Clubs'),
  (NuitIcones.alerte, 'Risques'),
  (NuitIcones.plusDe, 'Plus'),
];

extension _Nuit on _PlatformControlPageState {
  _Lieu get _ici => (
        section: _section,
        club: _selectedTeamId,
        service: _serviceId,
        plus: _morePage,
      );

  void _va(void Function() ouvre) {
    _pile.add(_ici);
    ouvre();
  }

  void _reviens() => _redessine(() {
        final l = _pile.isEmpty
            ? (section: _section, club: null, service: null, plus: null)
            : _pile.removeLast();
        _section = l.section;
        _selectedTeamId = l.club;
        _serviceId = l.service;
        _morePage = l.plus;
      });

  void _rubrique(int i) {
    _pile.clear();
    _search.clear();
    _navigate(i);
  }

  Future<void> _relit() async {
    ref
      ..invalidate(platformServicesProvider)
      ..invalidate(platformAlertsProvider)
      ..invalidate(platformLedgerProvider)
      ..invalidate(platformSnapshotProvider);
    try {
      await ref.read(platformSnapshotProvider.future);
      if (mounted) nuitMot(context, 'Données actualisées.');
    } catch (error) {
      if (mounted) nuitMot(context, humanizeError(error));
    }
  }

  List<Widget> get _outils => [
        NuitIcone(
          NuitIcones.recharger,
          nom: 'Actualiser les données',
          onTap: _relit,
        ),
        NuitIcone(
          NuitIcones.sortie,
          nom: 'Se déconnecter',
          onTap: () => confirmAndSignOut(context, ref),
        ),
      ];

  Widget _nuit(
    AuthState auth,
    AsyncValue<PlatformSnapshot> lu, {
    required bool ouvert,
  }) {
    const attend = NuitPage(
      titre: 'Poste de contrôle',
      retour: false,
      centre: true,
      enfants: [NuitSeule.attend(titre: 'Vérification de l’accès…')],
    );
    final grande = NuitPlace.grande(MediaQuery.sizeOf(context));
    return Scaffold(
      backgroundColor: NuitCouleurs.sol,
      bottomNavigationBar: ouvert && !grande
          ? NuitMenu(
              choisi: _section,
              onChange: _rubrique,
              rubriques: _rubriques,
            )
          : null,
      body: LayoutBuilder(
        builder: (context, c) {
          final largeur = grande && ouvert ? NuitPlace.menu(c.maxWidth) : 0.0;
          return Row(
            children: [
              if (largeur > 0)
                NuitMenu(
                  choisi: _section,
                  onChange: _rubrique,
                  rubriques: _rubriques,
                  cote: largeur,
                ),
              Expanded(
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    size: Size(c.maxWidth - largeur, c.maxHeight),
                  ),
                  child: !auth.hasSession || auth.isLoading
                      ? attend
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            // Cachée, pas retirée : au retour, on retrouve sa place.
                            Offstage(
                              offstage: _obscured,
                              child: lu.when(
                                skipLoadingOnRefresh: true,
                                skipLoadingOnReload: true,
                                loading: () => attend,
                                error: (error, _) => _refus(error),
                                data: _page,
                              ),
                            ),
                            if (_obscured) attend,
                          ],
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _refus(Object error) => NuitPage(
        titre: 'Poste de contrôle',
        retour: false,
        centre: true,
        actions: _outils,
        enfants: [
          if (error is PlatformAccessDenied)
            NuitSeule(
              icone: NuitIcones.cadenas,
              ton: NuitTon.petit,
              titre: 'Accès réservé au gestionnaire',
              texte: 'Ce compte ne peut pas ouvrir le poste de contrôle.',
              bouton: NuitBouton.noir(
                'Revenir à l’appli',
                onTap: () => GoRouter.maybeOf(context)?.go('/accueil'),
              ),
            )
          else
            NuitSeule(
              icone: NuitIcones.sansReseau,
              ton: NuitTon.petit,
              titre: 'Données indisponibles',
              texte: 'La connexion n’a pas permis de lire les données.',
              bouton: NuitBouton.noir('Réessayer', onTap: _relit),
            ),
        ],
      );

  Widget _page(PlatformSnapshot s) {
    final services = ref.watch(platformServicesProvider);
    final club = s.teams.where((t) => t.id == _selectedTeamId).firstOrNull;
    final ouverte = club != null || _serviceId != null || _morePage != null;
    final (String titre, List<Widget> corps) = club != null
        ? (club.name, [PlatformClubNuit(team: club, now: s.fetchedAt)])
        : switch (_section) {
            0 => ('Poste de contrôle', _accueil(s, services)),
            _servicesSection => _serviceId == null
                ? (
                    'Services',
                    [
                      GestServices(
                        snapshot: s,
                        services: services,
                        ouvre: (id) => _va(() => _openService(id)),
                      ),
                    ]
                  )
                : (
                    gestServiceNom(_serviceId!),
                    [
                      GestService(
                        id: _serviceId!,
                        snapshot: s,
                        services: services,
                      ),
                    ]
                  ),
            _clubsSection => ('Clubs', _lesClubs(s)),
            _risksSection => (
                'Risques',
                [GestRisques(snapshot: s, services: services)]
              ),
            _ => switch (_morePage) {
                'cash' => (
                    'Caisse',
                    [
                      PlatformCashSection(
                        onOpenClub: (id) => _va(() => _openClub(id)),
                      ),
                    ]
                  ),
                'settings' => ('Réglages', [const PlatformSettingsSection()]),
                _ => ('Plus', [_plus()]),
              },
          };
    // Une rubrique garde sa place dans la page ; une fiche s'ouvre en haut.
    final cle = '$_ici';
    return AnimatedSwitcher(
      duration: NuitMouvement.dureeDe(
        context,
        const Duration(milliseconds: 220),
      ),
      reverseDuration: Duration.zero,
      child: NuitPage(
        key: ouverte ? ValueKey(cle) : PageStorageKey(cle),
        titre: titre,
        retour: ouverte,
        surRetour: _reviens,
        actions: ouverte ? const [] : _outils,
        enfants: [
          ...corps,
          if (_section != _moreSection && club == null) _pied(s),
        ],
      ),
    );
  }

  Widget _pied(PlatformSnapshot s) {
    final l = s.fetchedAt.toClub();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 2, 24, 14),
      child: Text(
        'Données chargées le ${nuitJourEnMots(l)} à '
        '${l.hour}h${l.minute.toString().padLeft(2, '0')}, puis revérifiées '
        'chaque minute. Une mesure manquante n’est jamais remplacée par zéro.',
        style: NuitTexte.petit.enGris,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Accueil
  // -------------------------------------------------------------------------

  List<Widget> _accueil(
    PlatformSnapshot s,
    AsyncValue<PlatformServices> services,
  ) =>
      [
        _aTraiter(s),
        ..._cartes(),
        _echeances(s),
        GestServicesTuiles(
          snapshot: s,
          services: services,
          ouvre: (id) => _va(() => _openService(id)),
        ),
        GestJauges(snapshot: s, services: services),
        _sante(s),
      ];

  Widget _aTraiter(PlatformSnapshot s) {
    final alertes = ref.watch(platformAlertsProvider);
    final a = alertes.valueOrNull;
    final t = s.totals;
    final effaces = _toDelete(s);
    final documents = [
      if ((a?.pendingInvoices ?? 0) > 0)
        AppFormats.counted(a!.pendingInvoices, 'facture'),
      if ((a?.pendingCreditNotes ?? 0) > 0)
        AppFormats.counted(a!.pendingCreditNotes, 'avoir'),
    ];
    final lignes = <Widget>[
      for (final alerte in a?.alerts ?? const <PlatformAlert>[])
        NuitLigne(
          key: ValueKey('platform-alert-${alerte.id}'),
          avant: const GestEtat(CockpitKind.bad),
          nom: alerte.title,
          dit: _ditAlerte(alerte),
          onTap: () => _ouvreAlerte(alerte, s),
        ),
      if ((a?.stripe.failures7d ?? 0) > 0)
        NuitLigne(
          key: const Key('platform-stripe-failures'),
          avant: const GestEtat(CockpitKind.warn),
          nom: '${AppFormats.counted(a!.stripe.failures7d, 'confirmation')} '
              'de paiement en échec cette semaine',
          dit: a.stripe.lastFailureError,
          onTap: () => _va(() => _openMore('settings')),
        ),
      if (documents.isNotEmpty)
        NuitLigne(
          key: const Key('platform-pending-documents'),
          icone: NuitIcones.facture,
          nom: '${documents.join(' et ')} en attente',
          dit: a!.pendingInvoices + a.pendingCreditNotes > 1
              ? 'Il manque l’adresse d’un club ou ton SIRET.'
              : 'Il manque l’adresse du club ou ton SIRET.',
          onTap: () => _va(() => _openMore('cash')),
        ),
      if ((t.trialsEnding7d ?? 0) > 0)
        NuitLigne(
          key: const Key('platform-todo-trials'),
          icone: NuitIcones.hourglass,
          nom:
              '${AppFormats.counted(t.trialsEnding7d!, 'mois gratuit finit', 'mois gratuits finissent')} cette semaine',
          dit: 'L’e-mail de rappel est parti 10 jours avant.',
          onTap: () => _va(
            () => _openClubs(
              PlatformClubFilter.trial,
              sort: PlatformClubSort.nextDue,
            ),
          ),
        ),
      if ((t.suspended ?? 0) > 0)
        NuitLigne(
          key: const Key('platform-todo-suspended'),
          icone: NuitIcones.pauseClub,
          nom: AppFormats.counted(
            t.suspended!,
            'club suspendu',
            'clubs suspendus',
          ),
          dit: 'Données gardées 3 ans. Un paiement rouvre l’accès.',
          onTap: () => _va(() => _openClubs(PlatformClubFilter.suspended)),
        ),
      if (effaces.isNotEmpty)
        NuitLigne(
          key: const Key('platform-todo-delete'),
          icone: NuitIcones.poubelle,
          nom:
              '${AppFormats.counted(effaces.length, 'club effacé', 'clubs effacés')} dans moins de 90 jours',
          dit: 'Impayés depuis presque 3 ans. Un paiement noté annule '
              'l’effacement.',
          onTap: () => _va(() => _openClubs(PlatformClubFilter.suspended)),
        ),
    ];
    final aFaire = lignes.isNotEmpty;
    if (a == null) {
      lignes.add(
        alertes.isLoading
            ? const NuitLigne(
                nom: 'Lecture des paiements…',
                apres: NuitAttend(),
              )
            : NuitLigne(
                icone: NuitIcones.sansReseau,
                nom: 'Suivi des paiements indisponible',
                dit: 'Touche pour réessayer.',
                iconeFin: NuitIcones.recharger,
                onTap: () => ref.invalidate(platformAlertsProvider),
              ),
      );
    } else if (!aFaire) {
      lignes.add(
        const NuitLigne(
          avant: GestEtat(CockpitKind.ok),
          nom: 'Rien à traiter',
          dit: 'Aucune alerte, aucun document en attente.',
        ),
      );
    }
    return NuitBulle(
      key: const Key('platform-alerts'),
      titre: 'À traiter',
      teinte: aFaire
          ? NuitTeinte.or
          : a == null
              ? NuitTeinte.ardoise
              : NuitTeinte.vert,
      child: NuitLignes(lignes),
    );
  }

  String _ditAlerte(PlatformAlert a) => [
        if (a.clubName != null || a.amountCents != null)
          '${[
            if (a.clubName != null) a.clubName!,
            if (a.amountCents != null) formatEuros(a.amountCents!),
          ].join(', ')}.',
        a.message,
      ].join(' ');

  Future<void> _ouvreAlerte(PlatformAlert a, PlatformSnapshot s) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final club = s.teams.where((t) => t.name == a.clubName).toList();
    final choix = await nuitFeuille<String>(
      context,
      titre: a.title,
      texte: '${_ditAlerte(a)} ${a.regleChezStripe ? 'Règle le problème sur le '
              'site de Stripe' : 'Règle le problème'}, puis marque l’alerte comme '
          'traitée : elle disparaîtra de la liste.',
      contenu: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NuitBouton.rouge(
            'Marquer comme traitée',
            key: const Key('platform-alert-resolve-confirm'),
            onTap: () => Navigator.pop(context, 'traite'),
          ),
          if (club.length == 1) ...[
            const SizedBox(height: 10),
            NuitBouton.noir(
              'Voir le club',
              onTap: () => Navigator.pop(context, 'club'),
            ),
          ],
        ],
      ),
    );
    if (choix == 'traite') {
      await resolvePlatformAlert(container, messenger, a);
    } else if (choix == 'club' && mounted) {
      _va(() => _openClub(club.single.id));
    }
  }

  /// Les paiements par carte de la semaine : rien à faire, juste à savoir.
  List<Widget> _cartes() {
    final p = ref.watch(platformAlertsProvider).valueOrNull?.cardPayments7d ??
        const [];
    if (p.isEmpty) return const [];
    return [
      GestListe(
        'Paiements par carte cette semaine',
        droite: formatEuros(p.fold(0, (n, x) => n + x.amountCents)),
        [
          for (final x in p.take(5))
            NuitLigne(
              nom: x.clubName,
              dit: 'Le ${platformDay(x.createdAt)}',
              etat: formatEuros(x.amountCents),
              couleurEtat: NuitCouleurs.encre,
              onTap: x.clubId == null
                  ? null
                  : () => _va(() => _openClub(x.clubId!)),
            ),
        ],
      ),
    ];
  }

  Widget _echeances(PlatformSnapshot s) {
    final now = s.fetchedAt;
    final due = s.dueWithin(now, const Duration(days: 30));
    return GestListe(
      'Échéances sous 30 jours',
      droite: due.isEmpty || s.totals.due30dCents == null
          ? null
          : '${formatEuros(s.totals.due30dCents!)} attendus',
      [
        if (due.isEmpty) const NuitLigne(nom: 'Aucune échéance'),
        for (final t in due.take(5))
          NuitLigne(
            key: ValueKey('platform-due-${t.id}'),
            nom: t.name,
            dit: '${t.isTrial ? 'Fin du mois gratuit' : 'Renouvellement'} '
                '${gestDans(t.daysUntilDue(now)!)}, le '
                // Dans les 30 jours : l'année n'apprend rien.
                '${platformDay(t.nextDueAt).replaceFirst(RegExp(r' \d{4}$'), '')}',
            etat: _euros(t.amountDueCents),
            couleurEtat: NuitCouleurs.encre,
            onTap: () => _va(() => _openClub(t.id)),
          ),
        if (due.length > 5)
          NuitLigne(
            nom: 'Voir les ${due.length} clubs concernés',
            onTap: () => _va(() => _openClubs(PlatformClubFilter.dueSoon)),
          ),
      ],
    );
  }

  Widget _sante(PlatformSnapshot s) {
    final verdict = _healthKind(s);
    if (verdict == CockpitKind.unknown) {
      return const GestListe('Santé', [
        NuitLigne(
          key: Key('platform-health-unavailable'),
          avant: GestEtat(CockpitKind.unknown),
          nom: 'Santé non mesurée',
          dit: 'Les mesures n’ont pas pu être lues.',
        ),
      ]);
    }
    return NuitBullePliable(
      key: const Key('platform-health-verdict'),
      avant: GestEtat(verdict),
      titre: switch (verdict) {
        CockpitKind.ok => 'Santé : tout va bien',
        CockpitKind.warn => 'Santé : à surveiller',
        _ => 'Santé : à regarder',
      },
      child: NuitLignes([...gestSante(s), ...gestChiffres(s)]),
    );
  }

  // -------------------------------------------------------------------------
  // Clubs
  // -------------------------------------------------------------------------

  String _nomTri(PlatformClubSort t) =>
      t == PlatformClubSort.visits ? 'Visites' : t.label;

  String _nomFiltre(PlatformClubFilter f) =>
      f == PlatformClubFilter.dueSoon ? 'Échéance sous 30 jours' : f.label;

  Future<void> _trie() async {
    final t = await nuitFeuille<PlatformClubSort>(
      context,
      titre: 'Trier par',
      contenu: (context) => NuitLignesFeuille([
        for (final t in PlatformClubSort.values)
          NuitLigne(
            nom: _nomTri(t),
            chevron: t == _sort,
            iconeFin: NuitIcones.check,
            finClaire: true,
            onTap: () => Navigator.pop(context, t),
          ),
      ]),
    );
    if (t != null && mounted) _redessine(() => _sort = t);
  }

  List<Widget> _lesClubs(PlatformSnapshot s) {
    final now = s.fetchedAt;
    final clubs = selectPlatformClubs(
      s.teams,
      now: now,
      query: _search.text,
      filter: _filter,
      sort: _sort,
    );
    return [
      NuitBulle(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: NuitBulle.dans,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NuitChamp(
                    champKey: const Key('platform-club-search'),
                    nom: 'Rechercher un club',
                    controleur: _search,
                    surChange: (_) => _redessine(() {}),
                  ),
                  const SizedBox(height: 12),
                  _Filtres(
                    choix: [
                      for (final f in PlatformClubFilter.values)
                        (f, _nomFiltre(f)),
                    ],
                    valeur: _filter,
                    onChange: (f) => _redessine(() => _filter = f),
                  ),
                ],
              ),
            ),
            NuitLigne(
              key: const Key('platform-club-sort'),
              nom: 'Trier par',
              etat: _nomTri(_sort),
              couleurEtat: NuitCouleurs.encre,
              onTap: _trie,
            ),
          ],
        ),
      ),
      NuitBulle(
        titre: 'Clubs',
        droite: '${clubs.length} sur ${s.teams.length}',
        child: NuitLignes([
          if (s.teams.isEmpty)
            const NuitLigne(nom: 'Aucun club inscrit pour le moment.')
          else if (clubs.isEmpty)
            const NuitLigne(nom: 'Aucun club ne correspond à cette recherche.'),
          for (final t in clubs) _ligneClub(t, now),
        ]),
      ),
    ];
  }

  Widget _ligneClub(PlatformTeam t, DateTime now) {
    final (etat, kind) = _clubState(t);
    final jours = t.daysUntilDue(now);
    final v = t.visitsPerDay;
    return MergeSemantics(
      key: ValueKey('platform-team-${t.id}'),
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () => _va(() => _openClub(t.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(NuitMesures.marge, 10, 9, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.name, style: NuitTexte.texte.enDemi),
                      Row(
                        children: [
                          GestEtat(kind, taille: 18),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              etat,
                              style: NuitTexte.petit.enGris,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        jours == null
                            ? 'Pas d’échéance'
                            : jours < 0
                                ? 'Échéance dépassée'
                                : '${t.isTrial ? 'Finit' : 'À renouveler'} '
                                    '${gestDans(jours)}',
                        style: NuitTexte.petit.enGris,
                      ),
                      Text(
                        _sort == PlatformClubSort.seniority
                            ? 'Sur l’appli depuis '
                                '${gestAnciennete(t.createdAt, now)}'
                            : [
                                t.players == null
                                    ? 'Effectif non mesuré'
                                    : AppFormats.counted(t.players!, 'joueur'),
                                v == null
                                    ? 'visites non mesurées'
                                    : '${gestTaux(v)} visite${v >= 2 ? 's' : ''} par jour',
                              ].join(', '),
                        style: NuitTexte.petit.enGris,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * .3,
                  ),
                  child: Text(
                    _euros(t.amountDueCents),
                    textAlign: TextAlign.right,
                    style: NuitTexte.texte,
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(NuitIcones.suiv, size: 22, color: NuitCouleurs.gris),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Plus
  // -------------------------------------------------------------------------

  Widget _plus() => GestListe(null, [
        NuitLigne(
          key: const Key('cockpit-more-cash'),
          icone: NuitIcones.depense,
          nom: 'Caisse',
          dit: 'Registre, factures, remboursements',
          onTap: () => _va(() => _openMore('cash')),
        ),
        NuitLigne(
          key: const Key('cockpit-more-2fa'),
          icone: NuitIcones.bouclier,
          nom: 'Double authentification',
          dit: 'Code demandé avant les actions sensibles',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const TwoFactorPage()),
          ),
        ),
        NuitLigne(
          key: const Key('cockpit-more-settings'),
          icone: NuitIcones.settings,
          nom: 'Réglages',
          dit: 'Offre, coordonnées, Stripe',
          onTap: () => _va(() => _openMore('settings')),
        ),
      ]);
}

/// Des choix de longueurs différentes, qui remplissent chaque rangée.
class _Filtres<T> extends StatelessWidget {
  const _Filtres({
    required this.choix,
    required this.valeur,
    required this.onChange,
  });

  final List<(T, String)> choix;
  final T valeur;
  final ValueChanged<T> onChange;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          const ecart = 8.0;
          final rangees = <List<(T, String, double)>>[[]];
          final restes = [c.maxWidth];
          for (final (v, nom) in choix) {
            final p = TextPainter(
              text: TextSpan(
                text: nom,
                style:
                    DefaultTextStyle.of(context).style.merge(NuitTexte.texte),
              ),
              textDirection: TextDirection.ltr,
              textScaler: MediaQuery.textScalerOf(context),
            )..layout();
            // Un poil de plus : un arrondi ne doit pas couper le nom.
            final l = (p.width + 28.1).clamp(0.0, c.maxWidth);
            p.dispose();
            if (rangees.last.isNotEmpty && l + ecart > restes.last) {
              rangees.add([]);
              restes.add(c.maxWidth);
            }
            restes.last -= l + (rangees.last.isEmpty ? 0 : ecart);
            rangees.last.add((v, nom, l));
          }
          return Column(
            children: [
              for (final (i, r) in rangees.indexed) ...[
                if (i > 0) const SizedBox(height: ecart),
                Row(
                  children: [
                    for (final (j, (v, nom, l)) in r.indexed) ...[
                      if (j > 0) const SizedBox(width: ecart),
                      // La place qui reste se partage à égalité.
                      SizedBox(
                        width: l + restes[i] / r.length - .01,
                        child: NuitTuile(
                          key: ValueKey('platform-filter-$v'),
                          texte: nom,
                          choisi: v == valeur,
                          haut: 46,
                          onTap: () => onChange(v),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          );
        },
      );
}
