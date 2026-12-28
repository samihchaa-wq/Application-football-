part of 'club_settings_page.dart';

/// Réglages du club, nouveau design : les 13 réglages gardés, sur une page.
/// Le reste est une règle fixe, la même pour tous les clubs (voir
/// `docs/refonte/ecrans/reglages-club/decisions.md`).
extension _ReglagesNuit on _ClubSettingsPageState {
  static const _heures = [6, 12, 24, 48, 72, 96, 120, 144, 168];

  ClubRule? _regle(String cle) => _rules.where((r) => r.key == cle).firstOrNull;

  Widget _nuit() {
    final club = _club;
    if (_loading || club == null) {
      return NuitPage(
        titre: 'Réglages du club',
        centre: true,
        enfants: [
          if (_loading)
            const PfDelayedReveal(child: NuitSeule.attend())
          else
            NuitSeule(
              icone: NuitIcones.sansReseau,
              titre: 'Impossible de charger les réglages du club',
              texte: 'Vérifie ta connexion, puis réessaie.',
              bouton: NuitBouton.noir('Réessayer', onTap: _load),
            ),
        ],
      );
    }
    final perime = club.inviteCodeIsExpired();
    return NuitPage(
      key: const Key('club-settings-list'),
      titre: 'Réglages du club',
      enfants: [
        // Un code expiré bloque les nouveaux joueurs : il passe devant.
        if (perime) _invitation(club),
        NuitBulle(
          titre: 'Le club',
          child: NuitLignes([
            NuitLigne(
              key: const ValueKey('club-kits-entry'),
              icone: NuitIcones.bouclier,
              nom: 'Identité et maillots',
              dit: 'Nom, écusson, tenues',
              onTap: () => context.push('/admin/club/maillots'),
            ),
            NuitLigne(
              key: const ValueKey('club-contact-entry'),
              icone: NuitIcones.telephone,
              nom: 'Coordonnées du club',
              dit: 'Contact, adresse, factures',
              onTap: _ouvreCoordonnees,
            ),
            NuitLigne(
              key: const ValueKey('club-address-entry'),
              icone: NuitIcones.locationOn,
              nom: 'Adresse du terrain',
              dit: _homeAddressController.text.trim().isEmpty
                  ? 'Aucune adresse'
                  : _homeAddressController.text.trim(),
              occupe: _savingHomeAddress,
              onTap: _changeAdresse,
            ),
          ]),
        ),
        NuitBulle(
          titre: 'Convocations',
          child: NuitLignes([
            NuitPas(
              key: const Key('club-usual-squad-size'),
              nom: 'Convoqués par défaut',
              dit: (v) => '${AppFormats.counted(v, 'joueur')} par match. Se '
                  'change aussi pour un seul match.',
              valeur: _usualSquadSize,
              min: 1,
              max: 30,
              enregistre: _saveUsualSquadSize,
            ),
            if (_regle(ClubRules.featuresOpenDaysKey) case final r?)
              _pas(
                r,
                nom: 'Ouverture avant le match',
                dit: (v) => 'Les réponses ouvrent '
                    '${AppFormats.counted(v, 'jour')} avant, à midi.',
              ),
            if (_regle(ClubRules.waitlistModeKey) case final r?)
              NuitLigne(
                key: ValueKey('club-rule-${r.key}'),
                nom: 'Liste d’attente',
                dit: 'Qui passe en premier quand c’est complet',
                etat: WaitlistMode.fromValue(r.value).label,
                occupe: _pendingRules.contains(r.key),
                onTap: () => _choisis(
                  r,
                  titre: 'Qui passe en premier\u00A0?',
                  choix: [
                    for (final m in WaitlistMode.values)
                      (
                        m.value,
                        m.label,
                        switch (m) {
                          WaitlistMode.lastSeasonAttendance =>
                            'Le classement historique de l’équipe départage '
                                'les joueurs.',
                          WaitlistMode.arrivalOrder =>
                            'Les premiers présents prennent les places.',
                          WaitlistMode.adminChoice =>
                            'Tous les présents sont convoqués. L’admin décide '
                                'lui-même qui attend.',
                        },
                      ),
                  ],
                ),
              ),
            if (_regle(ClubRules.waitlistPriorityEnabledKey) case final r?)
              _oui(
                r,
                'Priorité des +1',
                'Un présent non retenu gagne +1 et passe devant la fois '
                    'suivante.',
              ),
          ]),
        ),
        ADroite(
            child: NuitBulle(
          titre: 'Matchs',
          child: NuitLignes([
            if (_regle('match_duration_minutes') case final r?)
              _pas(
                r,
                nom: 'Durée d’un match',
                pas: 5,
                dit: (v) => '$v minutes, soit deux mi-temps de '
                    '${v.isEven ? v ~/ 2 : '${v ~/ 2},5'}. Se change aussi '
                    'pour un seul match.',
              ),
            if (_regle('composition_video') case final r?)
              _oui(
                r,
                'Animation de la composition',
                'La vidéo qui présente l’équipe avant le match.',
              ),
            _module(
              ClubModule.liveMode,
              'Match en direct',
              'Le score et les buteurs, suivis pendant le match.',
            ),
            if (_modules.isEnabled(ClubModule.liveMode))
              if (_regle(ClubRules.livePilotModeKey) case final r?) ...[
                NuitLigne(
                  key: ValueKey('club-rule-${r.key}'),
                  nom: 'Qui pilote le live',
                  dit: _pilotes[r.value.clamp(0, _pilotes.length - 1)],
                  occupe: _pendingRules.contains(r.key),
                  onTap: () => _choisis(
                    r,
                    titre: 'Qui pilote le live\u00A0?',
                    choix: [
                      for (final (i, nom) in _pilotes.indexed)
                        if (i >= r.min && i <= r.max) (i, nom, null),
                    ],
                    ensuite: (v) async {
                      if (v == 3) await _choisisPilotes();
                    },
                  ),
                ),
                if (r.value == 3)
                  NuitLigne(
                    key: const ValueKey('club-rule-live_pilot_mode-choose'),
                    nom: 'Personnes choisies',
                    dit: _nomsPilotes ?? 'Voir la liste',
                    onTap: _choisisPilotes,
                  ),
              ],
          ]),
        )),
        ADroite(
            child: NuitBulle(
          titre: 'Jeux et récompenses',
          child: NuitLignes([
            _module(
              ClubModule.predictions,
              'Pronostics',
              'Les membres devinent le score, avec un classement.',
            ),
            _module(
              ClubModule.manOfTheMatch,
              'Homme du match',
              'Les joueurs votent après chaque match.',
            ),
            if (_modules.isEnabled(ClubModule.manOfTheMatch))
              if (_regle('motm_window_hours') case final r?)
                NuitPas(
                  key: ValueKey('club-rule-${r.key}'),
                  nom: 'Durée du vote',
                  dit: (v) =>
                      'Le vote se ferme ${v < 48 ? AppFormats.counted(v, 'heure') : AppFormats.counted(v ~/ 24, 'jour')} '
                      'après le résultat.',
                  montre: (v) =>
                      v < 48 || v % 24 != 0 ? '${v}h' : '${v ~/ 24}j',
                  valeurs: [
                    for (final h in _heures)
                      if (h >= r.min && h <= r.max) h,
                  ],
                  valeur: r.value,
                  enregistre: (v) => _setRule(r, v),
                ),
            _module(
              ClubModule.badges,
              'Badges',
              'Des récompenses à débloquer et à garder.',
            ),
            if (_modules.isEnabled(ClubModule.badges))
              NuitLigne(
                key: const Key('club-settings-badge-catalogue'),
                nom: 'Catalogue des badges',
                onTap: () => context.push('/admin/badges'),
              ),
            _module(
              ClubModule.seasonWrapped,
              'Bilan de fin de saison',
              'Un résumé personnel pour chaque joueur.',
            ),
          ]),
        )),
        if (!perime) _invitation(club),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Text(
            'Chaque réglage s’enregistre dès que tu le changes.',
            style: NuitTexte.petit.enGris,
          ),
        ),
      ],
    );
  }

  static List<String> get _pilotes =>
      ClubRules.modeLabels[ClubRules.livePilotModeKey]!;

  Widget _pas(
    ClubRule r, {
    required String nom,
    required String Function(int) dit,
    int pas = 1,
  }) =>
      NuitPas(
        key: ValueKey('club-rule-${r.key}'),
        nom: nom,
        dit: dit,
        valeur: r.value,
        min: r.min,
        max: r.max,
        pas: pas,
        enregistre: (v) => _setRule(r, v),
      );

  Widget _oui(ClubRule r, String nom, String dit) => NuitInterrupteur(
        key: ValueKey('club-rule-${r.key}'),
        texte: nom,
        dit: dit,
        marge: NuitMesures.marge,
        valeur: r.value == 1,
        occupe: _pendingRules.contains(r.key),
        onChange: (v) => _setRule(r, v ? 1 : 0),
      );

  Widget _module(ClubModule m, String nom, String dit) => NuitInterrupteur(
        key: ValueKey('club-module-${m.key}'),
        texte: nom,
        dit: dit,
        marge: NuitMesures.marge,
        valeur: _modules.isEnabled(m),
        occupe: _pendingModules.contains(m),
        onChange: (v) => _setModule(m, v),
      );

  Future<void> _choisis(
    ClubRule r, {
    required String titre,
    required List<(int, String, String?)> choix,
    Future<void> Function(int)? ensuite,
  }) async {
    var pris = r.value;
    final v = await nuitFeuille<int>(
      context,
      titre: titre,
      contenu: (context) => StatefulBuilder(
        builder: (context, redessine) => NuitChoixFeuille([
          for (final (valeur, nom, dit) in choix)
            NuitCoche(
              key: ValueKey('club-rule-${r.key}-$valeur'),
              texte: nom,
              dit: dit,
              ronde: true,
              gauche: true,
              dedans: 11,
              valeur: pris == valeur,
              onChange: (_) async {
                redessine(() => pris = valeur);
                // Le temps de voir le choix se cocher.
                await Future<void>.delayed(const Duration(milliseconds: 200));
                if (context.mounted) Navigator.pop(context, valeur);
              },
            ),
        ]),
      ),
      bas: (context) => NuitBouton.noir(
        'Fermer',
        onTap: () => Navigator.pop(context),
      ),
    );
    if (v == null || !mounted) return;
    if (v != r.value) await _setRule(r, v);
    if (mounted) await ensuite?.call(v);
  }

  Future<void> _changeAdresse() async {
    final champ = TextEditingController(text: _homeAddressController.text);
    final adresse = await nuitFeuille<String>(
      context,
      titre: 'Adresse du terrain',
      texte: 'Proposée pour les matchs à domicile.',
      contenu: (context) => DisposeWith(
        onDispose: champ.dispose,
        child: NuitChamp(
          champKey: const Key('club-settings-home-address'),
          nom: 'Adresse',
          controleur: champ,
          max: 200,
          clavier: TextInputType.streetAddress,
          majuscules: TextCapitalization.sentences,
          remplissage: const [AutofillHints.fullStreetAddress],
          surEnvoi: (v) => Navigator.pop(context, v),
        ),
      ),
      bas: (context) => NuitDuo(
        NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
        NuitBouton.rouge(
          'Enregistrer',
          onTap: () => Navigator.pop(context, champ.text),
        ),
      ),
    );
    if (adresse == null || !mounted) return;
    final avant = _saved[_homeAddressController] ?? '';
    if (adresse.trim() == avant) return;
    _homeAddressController.text = adresse.trim();
    if (!await _saveHomeAddress() && mounted) {
      _redessine(() => _homeAddressController.text = avant);
    }
  }

  Widget _invitation(Club club) {
    final perime = club.inviteCodeIsExpired();
    final fin = club.inviteCodeExpiresAt;
    final jour = fin == null ? null : nuitJourEnMots(fin.toClub(), annee: true);
    return NuitBulle(
      titre: 'Inviter des joueurs',
      interieur: NuitBulle.dans,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelectableText(
            club.inviteCode,
            key: const Key('club-settings-invite-code'),
            style: NuitTexte.grand.copyWith(letterSpacing: 3),
          ),
          const SizedBox(height: 2),
          Text(
            perime
                ? 'Ce code a expiré le $jour. Les nouveaux joueurs ne peuvent '
                    'plus s’inscrire.'
                : '${jour == null ? '' : 'Valable jusqu’au $jour. '}'
                    'Tu acceptes ensuite chaque inscription.',
            key: const Key('club-settings-invite-validity'),
            style: perime
                ? NuitTexte.texte.copyWith(color: NuitCouleurs.perdu)
                : NuitTexte.texte.enGris,
          ),
          const SizedBox(height: 14),
          if (perime)
            NuitBouton.rouge(
              'Changer le code',
              occupe: _renewingCode,
              onTap: _renewInviteCode,
            )
          else ...[
            NuitBouton.noir(
              'Copier le lien d’inscription',
              icone: NuitIcones.copier,
              onTap: _copyInviteLink,
            ),
            const SizedBox(height: 8),
            NuitBouton.noir(
              'Changer le code',
              occupe: _renewingCode,
              onTap: _renewInviteCode,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _ouvreCoordonnees() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _PageCoordonnees(
          champs: [
            (_contactNameController, 'Personne à contacter'),
            (_contactEmailController, 'E-mail du club'),
            (_contactPhoneController, 'Téléphone'),
            (_postalAddressController, 'Adresse postale du club (siège)'),
            (_websiteController, 'Site internet ou page du club'),
            (_registrationNumberController, 'N° RNA ou SIRET'),
          ],
          change: _contactDirty,
          fautes: () => _contactProblems(_contactSaisi()),
          enregistre: () => _saveContact(quiet: true),
        ),
      ),
    );
    if (!mounted) return;
    // Quittée sans enregistrer : on revient à ce qui est enregistré.
    for (final c in _contactControllers) {
      c.text = _saved[c] ?? '';
    }
  }

  Future<void> _lisPilotes() async {
    if (_regle(ClubRules.livePilotModeKey)?.value != 3) return;
    try {
      final depot = ref.read(rosterRepositoryProvider);
      final noms = linkableNames(await depot.fetchLinkableProfiles());
      final choisis = await depot.fetchLivePilotMembers();
      if (mounted) _redessine(() => _nomsPilotes = _phrase(noms, choisis));
    } catch (_) {
      // La liste se relit en l'ouvrant.
    }
  }

  static String _phrase(Map<String, String> noms, Set<String> choisis) {
    final l = [
      for (final e in noms.entries)
        if (choisis.contains(e.key)) e.value,
    ];
    return l.isEmpty ? 'Personne pour l’instant' : l.join(', ');
  }

  Future<void> _choisisPilotes() async {
    final depot = ref.read(rosterRepositoryProvider);
    final List<LinkableProfile> gens;
    final Set<String> choisis;
    try {
      gens = await depot.fetchLinkableProfiles();
      choisis = {...await depot.fetchLivePilotMembers()};
    } catch (_) {
      if (mounted) _showMessage('Impossible de charger la liste.');
      return;
    }
    if (!mounted) return;
    final noms = linkableNames(gens);
    _redessine(() => _nomsPilotes = _phrase(noms, choisis));
    final oui = await nuitFeuille<bool>(
      context,
      titre: 'Qui peut piloter le live\u00A0?',
      texte: 'En plus du coach.',
      contenu: (context) => StatefulBuilder(
        builder: (context, redessine) => NuitChoixFeuille([
          for (final p in gens)
            NuitCoche(
              key: ValueKey('live-pilot-${p.id}'),
              avant: PhotoMembre(profil: p.id, nom: noms[p.id]!),
              texte: noms[p.id]!,
              dedans: 5,
              valeur: choisis.contains(p.id),
              onChange: (v) => redessine(
                () => v ? choisis.add(p.id) : choisis.remove(p.id),
              ),
            ),
        ]),
      ),
      bas: (context) => NuitDuo(
        NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
        NuitBouton.rouge(
          'Enregistrer',
          onTap: () => Navigator.pop(context, true),
        ),
      ),
    );
    if (oui != true) return;
    try {
      await depot.setLivePilotMembers(choisis);
      if (!mounted) return;
      _redessine(() => _nomsPilotes = _phrase(noms, choisis));
      _showMessage('Liste enregistrée.');
    } catch (_) {
      if (mounted) _showMessage('Enregistrement impossible. Réessaie.');
    }
  }
}

/// Les coordonnées du club, sur leur page.
class _PageCoordonnees extends StatefulWidget {
  const _PageCoordonnees({
    required this.champs,
    required this.change,
    required this.fautes,
    required this.enregistre,
  });

  final List<(TextEditingController, String)> champs;
  final bool Function() change;
  final Map<TextEditingController, String> Function() fautes;
  final Future<bool> Function() enregistre;

  @override
  State<_PageCoordonnees> createState() => _PageCoordonneesState();
}

class _PageCoordonneesState extends State<_PageCoordonnees> {
  Map<TextEditingController, String> _fautes = const {};
  bool _occupe = false;

  static const _claviers = [
    TextInputType.name,
    TextInputType.emailAddress,
    TextInputType.phone,
    TextInputType.streetAddress,
    TextInputType.url,
    TextInputType.text,
  ];
  static const _remplit = [
    AutofillHints.name,
    AutofillHints.email,
    AutofillHints.telephoneNumber,
    AutofillHints.fullStreetAddress,
    AutofillHints.url,
    null,
  ];
  static const _majuscules = [
    TextCapitalization.words,
    TextCapitalization.none,
    TextCapitalization.none,
    TextCapitalization.sentences,
    TextCapitalization.none,
    TextCapitalization.characters,
  ];
  static const _cles = [
    Key('club-contact-name'),
    Key('club-contact-email'),
    Key('club-contact-phone'),
    Key('club-contact-address'),
    Key('club-contact-website'),
    Key('club-contact-registration'),
  ];

  Future<void> _enregistre() async {
    final fautes = widget.fautes();
    setState(() => _fautes = fautes);
    if (fautes.isNotEmpty) return;
    setState(() => _occupe = true);
    final bon = await widget.enregistre();
    if (!mounted) return;
    setState(() => _occupe = false);
    if (!bon) return;
    final messages = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messages
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(content: Text('Coordonnées du club enregistrées.')),
      );
  }

  @override
  Widget build(BuildContext context) => UnsavedChangesGuard(
        saving: _occupe,
        hasChanges: widget.change,
        confirm: confirmDiscardEdits,
        child: NuitPage(
          titre: 'Coordonnées du club',
          enfants: [
            NuitBulle(
              titre: 'Contact',
              interieur: NuitBulle.dans,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, (c, nom)) in widget.champs.indexed) ...[
                    if (i > 0) const SizedBox(height: 26),
                    NuitChamp(
                      champKey: _cles[i],
                      nom: nom,
                      controleur: c,
                      actif: !_occupe,
                      clavier: _claviers[i],
                      majuscules: _majuscules[i],
                      remplissage: [if (_remplit[i] case final r?) r],
                      action: i == widget.champs.length - 1
                          ? TextInputAction.done
                          : TextInputAction.next,
                      aide: i == widget.champs.length - 1
                          ? 'Facultatif. Il apparaît sur les factures.'
                          : null,
                      erreur: _fautes[c],
                      surChange: (_) => setState(
                        () => _fautes = {..._fautes}..remove(c),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          bas: NuitBouton.rouge(
            'Enregistrer',
            key: const Key('club-settings-save'),
            occupe: _occupe,
            onTap: widget.change() ? _enregistre : null,
          ),
        ),
      );
}
