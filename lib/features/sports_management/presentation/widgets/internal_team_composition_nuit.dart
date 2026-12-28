part of 'internal_team_composition_view.dart';

/// Le match entre nous dans le nouveau design : sur papier, on partage les
/// joueurs en deux équipes ; sur terrain, on les place.

/// Le nom proposé pour une équipe : la couleur de son maillot. Dès que le
/// coach en écrit un autre, c'est le sien qui reste.
@visibleForTesting
String nomParCouleur(Color c) {
  const teintes = [
    ('Rouges', 0xD71932),
    ('Blancs', 0xFFFFFF),
    ('Bleus', 0x1A4AC0),
    ('Noirs', 0x15191D),
    ('Jaunes', 0xFFD21F),
    ('Verts', 0x168A3C),
    ('Oranges', 0xFF7A1A),
    ('Violets', 0x7B4BD6),
    ('Roses', 0xF27BB0),
    ('Gris', 0x8A949E),
    ('Bordeaux', 0x7A1730),
    ('Bleu ciel', 0x7CC4EE),
  ];
  final v = c.toARGB32();
  var nom = '';
  var pres = 1 << 40;
  for (final (n, t) in teintes) {
    var d = 0;
    for (final (rang, poids) in const [(16, 2), (8, 4), (0, 3)]) {
      final e = ((v >> rang) & 0xFF) - ((t >> rang) & 0xFF);
      d += e * e * poids;
    }
    if (d < pres) {
      pres = d;
      nom = n;
    }
  }
  return 'Les $nom';
}

String _joueurs(int n) => '$n joueur${n > 1 ? 's' : ''}';

extension _EntreNousNuit on _InternalTeamCompositionViewState {
  JerseyOption _maillot(int equipe) =>
      equipe == 1 ? _team1Jersey : _team2Jersey;

  TextEditingController _nom(int equipe) =>
      equipe == 1 ? _team1Controller : _team2Controller;

  /// Une équipe sans nom à elle prend la couleur de son maillot.
  void _nommeNuit({JerseyOption? avant1, JerseyOption? avant2}) {
    if (!NouveauDesign.actif || !widget.editable) return;
    _syncingNames = true;
    for (final (equipe, avant) in [(1, avant1), (2, avant2)]) {
      final nom = _nom(equipe).text.trim();
      if (nom.isEmpty ||
          nom == 'Équipe $equipe' ||
          (avant != null && nom == nomParCouleur(avant.kit.body))) {
        _nom(equipe).text = nomParCouleur(_maillot(equipe).kit.body);
      }
    }
    _syncingNames = false;
  }

  /// Une équipe qui change de taille change de dispositif : ceux qui sont
  /// déjà placés vont au poste le plus proche.
  void _gardePlacesNuit(int equipe, List<MatchCompositionEntry> places) {
    final entries = _entries!;
    final n = entries.where((e) => e.teamNo == equipe).length;
    final slots = internalDefaultFormationForPlayerCount(n)?.slots;
    if (slots == null) return;
    final encore = [
      for (final p in places)
        if (entries.any(
          (e) => e.participantId == p.participantId && e.teamNo == equipe,
        ))
          p,
    ];
    final postes = assignFieldPlayersToSlots(
      encore.take(slots.length).toList(),
      slots,
    );
    for (var i = 0; i < entries.length; i++) {
      final poste = postes[entries[i].participantId];
      if (poste == null) continue;
      entries[i] = entries[i].copyWith(
        zone: 'field',
        x: poste.position.dx,
        y: poste.position.dy,
        slotLabel: poste.label,
      );
    }
  }

  void _choisitNuit(String? id) => _metAJour(() => _selectedParticipantId = id);

  /// Le joueur touché va dans une équipe, ou n'en a plus (0).
  void _envoieNuit(int equipe, [String? id]) {
    if (id != null) _selectedParticipantId = id;
    final joueur = _selectedEntry;
    if (joueur == null) return;
    if ((joueur.teamNo ?? 0) == equipe) return _choisitNuit(null);
    _choix.bouge(
      () => equipe == 0
          ? _moveSelectedToUnassigned()
          : _assignSelectedToTeam(equipe),
    );
  }

  void _retireNuit(int equipe, MatchCompositionEntry j) {
    final entries = _entries!;
    final i = entries.indexWhere((e) => e.participantId == j.participantId);
    if (i < 0) return;
    _metAJour(() {
      entries[i] = entries[i].copyWith(clearPlacement: true);
      _dirty = true;
    });
  }

  Future<void> _enregistreNuit() async {
    if (_viewMode == 0) return _savePaper();
    final entries = _entries!;
    for (final equipe in [1, 2]) {
      final les = entries.where((e) => e.teamNo == equipe);
      final onze = les.where((e) => e.zone == 'field').length;
      if (onze < 11) continue;
      // Onze sur le terrain : les autres sont les remplaçants.
      var rang = les.where((e) => e.zone == 'bench').length;
      for (var i = 0; i < entries.length; i++) {
        if (entries[i].teamNo == equipe && entries[i].zone == 'available') {
          entries[i] = entries[i].copyWith(zone: 'bench', sortOrder: rang++);
        }
      }
    }
    // Il manque quelqu'un sur un terrain : on montre lequel.
    if (entries.every((e) => e.teamNo != null)) {
      for (final equipe in [_terrainTeam, 3 - _terrainTeam]) {
        final les = entries.where((e) => e.teamNo == equipe);
        final onze = les.where((e) => e.zone == 'field').length;
        if (onze < math.min(11, les.length)) {
          _metAJour(() => _terrainTeam = equipe);
          break;
        }
      }
    }
    await _save();
  }

  Widget _contenuNuit(
    BuildContext context, {
    required InternalMatchComposition composition,
    required List<(String, List<InternalCompositionEntry>)> groupes,
    required List<InternalCompositionEntry> libres,
    required List<List<InternalCompositionEntry>> equipes,
    required List<ClubKit?> figes,
    required Map<String, int> fois,
    required bool pasEnLigne,
  }) {
    final papier = _viewMode == 0;
    ClubKit kit(int e) => figes[e - 1] ?? _maillot(e).kit;
    String nom(int e) {
      final n = _nom(e).text.trim();
      return n.isEmpty
          ? (e == 1 ? composition.team1Name : composition.team2Name)
          : n;
    }

    InternalTeamFormation? forme(int e) {
      final code = widget.editable
          ? null
          : (e == 1
              ? composition.team1FormationCode
              : composition.team2FormationCode);
      return code == null
          ? internalDefaultFormationForPlayerCount(equipes[e - 1].length)
          : internalSavedFormation(code);
    }

    final ici = equipes[_terrainTeam - 1];
    final slots = forme(_terrainTeam)?.slots ?? const <FootballFormationSlot>[];
    final onze = [
      for (final e in ici)
        if (e.zone == 'field') _InternalTeamCard._classic(e),
    ];
    final reste = [
      for (final zone in const ['bench', 'available'])
        for (final e in ici)
          if (e.zone == zone) _InternalTeamCard._classic(e),
    ];
    final remplacants = ici.length > 11 && onze.length >= 11;
    final equipe = EquipeNuit(
      places: slots,
      onze: formationEntriesBySlot(slots, onze),
      banc: reste,
      fois: fois,
      surPlace: widget.editable
          ? (j, slot) => _dropOnClassicSlot(_terrainTeam, j, slot)
          : null,
      surBanc: widget.editable
          ? (j) => ici.length > 11
              ? _moveClassicToBench(_terrainTeam, j)
              : _retireNuit(_terrainTeam, j)
          : null,
      retirer: ici.length <= 11,
    );
    final attendent = [
      for (final e in libres) e.displayName,
      if (!remplacants)
        for (final e in reste) e.displayName,
    ];
    final choisi = _selectedEntry;

    return BasNuit(
      bas: !widget.editable
          ? null
          : papier && choisi != null
              ? _VersEquipe(
                  joueur: choisi,
                  nom: nom,
                  kit: kit,
                  surEquipe: _envoieNuit,
                )
              : ListenableBuilder(
                  listenable: _choix,
                  builder: (context, garde) => !papier && _choix.ouvert
                      ? ChoixBasNuit(
                          choix: _choix,
                          equipe: equipe,
                          kit: kit(_terrainTeam),
                        )
                      : garde!,
                  child: BasDeuxNuit(
                    gauche: NuitBouton.noir(
                      'Réinitialiser',
                      large: false,
                      onTap: _saving || equipes.every((e) => e.isEmpty)
                          ? null
                          : () => _choix.bougeAuRetour(_resetComposition),
                    ),
                    droite: NuitBouton.rouge(
                      'Enregistrer la composition',
                      occupe: _saving,
                      onTap: _enregistreNuit,
                    ),
                  ),
                ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.editable)
            _HautEntreNous(
              papier: papier,
              libres: libres.length,
              surMode: (m) {
                _choix.annule();
                _metAJour(() {
                  _viewMode = m;
                  _selectedParticipantId = null;
                });
              },
            ),
          GlisseOnglet(
            onglet: papier ? 0 : _terrainTeam,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: papier
                  ? [
                      if (libres.isNotEmpty)
                        _LibresNuit(
                          groupes: groupes,
                          nombre: libres.length,
                          choix: _choix,
                          choisi: choisi,
                          surJoueur: _selectPlayer,
                          surLibre: (id) => _envoieNuit(0, id),
                        ),
                      PanDroit(
                          child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                        child: _CoteACote(
                          children: [
                            for (final e in [1, 2])
                              _EquipePapier(
                                numero: e,
                                kit: kit(e),
                                nom: _nom(e),
                                joueurs: equipes[e - 1],
                                choix: _choix,
                                choisi: choisi,
                                surNomFini: _nommeNuit,
                                surJoueur: _selectPlayer,
                                surEquipe: (id) => _envoieNuit(e, id),
                                surMaillot: () =>
                                    _maillotNuit(context, e, nom(3 - e)),
                              ),
                          ],
                        ),
                      )),
                    ]
                  : [
                      _DeuxEquipes(
                        choisie: _terrainTeam,
                        nom: nom,
                        kit: kit,
                        code: (e) => pasEnLigne || equipes[e - 1].isEmpty
                            ? null
                            : forme(e)?.code,
                        surEquipe: (e) {
                          _choix.annule();
                          _metAJour(() {
                            _terrainTeam = e;
                            _selectedParticipantId = null;
                          });
                        },
                      ),
                      if (pasEnLigne)
                        const PhraseNuit(
                          'Les compositions ne sont pas encore en ligne.',
                        )
                      else
                        CompositionKitScope(
                          kit: kit(_terrainTeam),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              PanDroit(
                                  child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: NuitMesures.espace,
                                ),
                                child: TerrainNuit(
                                  equipe: equipe,
                                  choix: _choix,
                                ),
                              )),
                              if (reste.isNotEmpty &&
                                  (widget.editable || remplacants))
                                BancNuit(
                                  equipe: equipe,
                                  choix: _choix,
                                  titre:
                                      remplacants ? 'Remplaçants' : 'À placer',
                                )
                              else
                                const SizedBox(height: NuitMesures.espace),
                            ],
                          ),
                        ),
                      if (!widget.editable &&
                          !pasEnLigne &&
                          attendent.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                          child: Text(
                            '${attendent.length > 1 ? 'Pas encore placés' : 'Pas encore placé'}'
                            '\u00A0: ${attendent.join(', ')}.',
                            textAlign: TextAlign.center,
                            style: NuitTexte.petit.enGris,
                          ),
                        ),
                    ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _maillotNuit(
    BuildContext context,
    int equipe,
    String autre,
  ) async {
    final pris = _maillot(3 - equipe);
    final choisi = await nuitFeuilleLongue<JerseyOption>(
      context,
      titre: 'Choisir le maillot',
      contenu: (context) => Column(
        spacing: 8,
        children: [
          for (final k in ClubKits.forInternalMatch)
            _BoutonMaillot(
              kit: k,
              nom: k.label,
              taille: 44,
              haut: 66,
              ecart: 14,
              dedans: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              debut: true,
              choisi: k.slot == _maillot(equipe),
              dit: k.slot == pris ? 'Porté par $autre · échanger' : null,
              onTap: () => Navigator.pop(context, k.slot),
            ),
        ],
      ),
    );
    if (choisi == null || !mounted) return;
    final avant1 = _team1Jersey;
    final avant2 = _team2Jersey;
    _changeJersey(equipe, choisi);
    _nommeNuit(avant1: avant1, avant2: avant2);
  }
}

/// La bulle du haut : où on en est, et les deux façons de composer.
class _HautEntreNous extends StatelessWidget {
  const _HautEntreNous({
    required this.papier,
    required this.libres,
    required this.surMode,
  });

  final bool papier;
  final int libres;
  final ValueChanged<int> surMode;

  @override
  Widget build(BuildContext context) {
    final mots = Row(
      children: [
        const SizedBox(width: 4),
        if (libres == 0)
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Icon(NuitIcones.check, size: 24, color: NuitCouleurs.oui),
          ),
        Expanded(
          child: libres == 0 || papier
              ? Text(
                  libres == 0
                      ? 'Tous les joueurs sont répartis.'
                      : 'Touche un joueur, puis son équipe.',
                  style: NuitTexte.texte.enDemi.copyWith(height: 22 / 18),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Non affectés', style: NuitTexte.petit.enGris),
                    Text(_joueurs(libres), style: NuitTexte.texte.enDemi),
                  ],
                ),
        ),
      ],
    );
    final ronds = [
      for (final (m, nom, icone) in const [
        (0, 'Sur papier', NuitIcones.papier),
        (1, 'Sur terrain', NuitIcones.ballon),
      ])
        _Rond(
          nom: nom,
          icone: icone,
          choisi: papier == (m == 0),
          onTap: () => surMode(m),
        ),
    ];
    return NuitBulle(
      interieur: const EdgeInsets.fromLTRB(10, 9, 8, 8),
      child: compoDessous(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                mots,
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: ronds,
                ),
              ],
            )
          : Row(spacing: 4, children: [Expanded(child: mots), ...ronds]),
    );
  }
}

/// Côte à côte ; l'un sous l'autre quand le texte est très grand.
class _CoteACote extends StatelessWidget {
  const _CoteACote({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => compoDessous(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: children,
        )
      : IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [for (final c in children) Expanded(child: c)],
          ),
        );
}

class _Rond extends StatelessWidget {
  const _Rond({
    required this.nom,
    required this.icone,
    required this.choisi,
    required this.onTap,
  });

  final String nom;
  final IconData icone;
  final bool choisi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        selected: choisi,
        label: nom,
        child: NuitAppui(
          onTap: onTap,
          echelle: .92,
          child: ExcludeSemantics(
            child: SizedBox(
              width: 78 + (MediaQuery.textScalerOf(context).scale(15) - 15) * 2,
              child: Column(
                spacing: 2,
                children: [
                  AnimatedContainer(
                    duration: NuitMouvement.dureeDe(
                      context,
                      const Duration(milliseconds: 200),
                    ),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: choisi ? NuitCouleurs.rouge : NuitCouleurs.sol,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icone, size: 25),
                  ),
                  Text(
                    nom,
                    textAlign: TextAlign.center,
                    style: NuitTexte.petit.enDemi.copyWith(height: 18 / 15),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Un maillot et un mot, sur un bouton.
class _BoutonMaillot extends StatelessWidget {
  const _BoutonMaillot({
    required this.nom,
    required this.onTap,
    this.kit,
    this.taille = 36,
    this.haut = 58,
    this.ecart = 9,
    this.dedans = const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    this.debut = false,
    this.dit,
    this.choisi = false,
  });

  final String nom;
  final ClubKit? kit;
  final double taille;
  final double haut;
  final double ecart;
  final EdgeInsets dedans;

  /// Tout à gauche ; sinon au milieu.
  final bool debut;
  final String? dit;
  final bool choisi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        selected: choisi,
        label: [nom, if (dit != null) dit!].join(', '),
        child: NuitAppui(
          onTap: onTap,
          child: ExcludeSemantics(
            child: Container(
              constraints: BoxConstraints(minHeight: haut),
              padding: dedans,
              decoration: BoxDecoration(
                color: choisi ? NuitCouleurs.rouge : NuitCouleurs.sol,
                borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
              ),
              child: Row(
                mainAxisAlignment:
                    debut ? MainAxisAlignment.start : MainAxisAlignment.center,
                spacing: ecart,
                children: [
                  if (kit != null)
                    SizedBox(
                        width: taille,
                        child: KitJersey(kit: kit!, tour: TourMaillot.halo)),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nom,
                          style: NuitTexte.texte.copyWith(height: 20 / 18),
                        ),
                        if (dit != null)
                          Text(
                            dit!,
                            style: (choisi
                                    ? NuitTexte.petit
                                    : NuitTexte.petit.enGris)
                                .copyWith(height: 18 / 15),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Un joueur est touché : où il peut aller.
class _VersEquipe extends StatelessWidget {
  const _VersEquipe({
    required this.joueur,
    required this.nom,
    required this.kit,
    required this.surEquipe,
  });

  final InternalCompositionEntry joueur;
  final String Function(int) nom;
  final ClubKit Function(int) kit;
  final ValueChanged<int> surEquipe;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 9),
            child: Text(
              'Équipe de ${joueur.displayName.trim()}',
              style: NuitTexte.texte.enDemi,
            ),
          ),
          _CoteACote(
            children: [
              for (final e in [1, 2])
                if (joueur.teamNo != e)
                  _BoutonMaillot(
                    nom: nom(e),
                    kit: kit(e),
                    onTap: () => surEquipe(e),
                  ),
              if (joueur.teamNo != null)
                _BoutonMaillot(nom: 'Non affecté', onTap: () => surEquipe(0)),
            ],
          ),
        ],
      );
}

/// Une bulle où un joueur peut venir : un tour blanc quand il est touché.
class _Accueil extends StatelessWidget {
  const _Accueil({
    required this.vise,
    required this.nom,
    required this.surVenue,
    required this.child,
  });

  final bool vise;
  final String nom;

  /// Rien : le joueur touché. Un nom : celui qu'on lâche du doigt.
  final void Function(String? id) surVenue;
  final Widget child;

  @override
  Widget build(BuildContext context) => DragTarget<MatchCompositionEntry>(
        onAcceptWithDetails: (d) => surVenue(d.data.participantId),
        builder: (context, dessus, _) => Semantics(
          button: vise,
          label: vise ? 'Placer dans $nom' : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: vise ? () => surVenue(null) : null,
            child: AnimatedContainer(
              duration: NuitMouvement.dureeDe(
                context,
                const Duration(milliseconds: 200),
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
                boxShadow: [
                  BoxShadow(
                    color: Colors.white.withValues(
                      alpha: vise || dessus.isNotEmpty ? 1 : 0,
                    ),
                    spreadRadius: vise || dessus.isNotEmpty ? 3 : 0,
                  ),
                ],
              ),
              child: IgnorePointer(ignoring: vise, child: child),
            ),
          ),
        ),
      );
}

/// Ceux qui n'ont pas encore d'équipe, par poste.
class _LibresNuit extends StatelessWidget {
  const _LibresNuit({
    required this.groupes,
    required this.nombre,
    required this.choix,
    required this.choisi,
    required this.surJoueur,
    required this.surLibre,
  });

  final List<(String, List<InternalCompositionEntry>)> groupes;
  final int nombre;
  final ChoixNuit choix;
  final InternalCompositionEntry? choisi;
  final ValueChanged<InternalCompositionEntry> surJoueur;
  final ValueChanged<String?> surLibre;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: _Accueil(
          vise: choisi?.teamNo != null,
          nom: 'Non affectés',
          surVenue: surLibre,
          child: CompositionKitScope(
            // Pas encore d'équipe : un maillot gris.
            kit: _maillotGris,
            child: NuitBulle(
              dehors: EdgeInsets.zero,
              interieur: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TitreBulleNuit('Non affectés', nombre),
                  for (final (titre, joueurs) in groupes)
                    if (joueurs.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                        child: Text(
                          '$titre ${joueurs.length}',
                          style:
                              NuitTexte.petit.enGris.copyWith(height: 18 / 15),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: GrilleNuit(
                          colonnes: 2,
                          min: 140,
                          ecart: 8,
                          interligne: 2,
                          cases: [
                            for (final j in joueurs)
                              _ligne(j, 'libre', choix, choisi, surJoueur),
                          ],
                        ),
                      ),
                    ],
                ],
              ),
            ),
          ),
        ),
      );
}

final _maillotGris = ClubKits.forInternalMatch.first.copyWith(
  label: 'Sans équipe',
  body: const Color(0xFF93A0AD),
  trim: const Color(0xFF93A0AD),
  goalkeeperBody: const Color(0xFF93A0AD),
  goalkeeperTrim: const Color(0xFF93A0AD),
  pattern: KitPattern.plain,
  goalkeeperPattern: KitPattern.plain,
);

Widget _ligne(
  InternalCompositionEntry j,
  String lieu,
  ChoixNuit choix,
  InternalCompositionEntry? choisi,
  ValueChanged<InternalCompositionEntry> surJoueur,
) =>
    LigneJoueurNuit(
      key: ValueKey('ligne-${j.participantId}'),
      entree: _InternalTeamCard._classic(j),
      lieu: lieu,
      choix: choix,
      choisi: choisi?.participantId == j.participantId,
      onTap: () => surJoueur(j),
    );

/// Une équipe sur papier : son nom, son maillot, ses joueurs.
class _EquipePapier extends StatelessWidget {
  const _EquipePapier({
    required this.numero,
    required this.kit,
    required this.nom,
    required this.joueurs,
    required this.choix,
    required this.choisi,
    required this.surNomFini,
    required this.surJoueur,
    required this.surEquipe,
    required this.surMaillot,
  });

  final int numero;
  final ClubKit kit;
  final TextEditingController nom;
  final List<InternalCompositionEntry> joueurs;
  final ChoixNuit choix;
  final InternalCompositionEntry? choisi;
  final VoidCallback surNomFini;
  final ValueChanged<InternalCompositionEntry> surJoueur;
  final ValueChanged<String?> surEquipe;
  final VoidCallback surMaillot;

  @override
  Widget build(BuildContext context) => _Accueil(
        vise: choisi != null && choisi!.teamNo != numero,
        nom: 'l’équipe $numero',
        surVenue: surEquipe,
        child: CompositionKitScope(
          kit: kit,
          child: Material(
            color: NuitTeinte.ardoise.fond,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: NuitTeinte.ardoise.bandeau,
                  constraints: const BoxConstraints(minHeight: 36),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text('Équipe $numero', style: NuitTexte.petit.enDemi),
                        Text(_joueurs(joueurs.length), style: NuitTexte.petit),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: _NomEquipe(
                    numero: numero,
                    controle: nom,
                    surFini: surNomFini,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                  child: _BoutonMaillot(
                    nom: 'Changer le maillot',
                    kit: kit,
                    taille: 41,
                    dedans: const EdgeInsets.fromLTRB(11, 5, 10, 5),
                    debut: true,
                    onTap: surMaillot,
                  ),
                ),
                if (joueurs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 9, 14, 14),
                    child: Text('Aucun joueur.', style: NuitTexte.texte.enGris),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 2,
                      children: [
                        for (final j in joueurs)
                          _ligne(j, 'eq$numero', choix, choisi, surJoueur),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

/// Le nom d'une équipe : il prend deux ou trois lignes s'il est long. Effacé,
/// il redevient la couleur du maillot.
class _NomEquipe extends StatelessWidget {
  const _NomEquipe({
    required this.numero,
    required this.controle,
    required this.surFini,
  });

  final int numero;
  final TextEditingController controle;
  final VoidCallback surFini;

  @override
  Widget build(BuildContext context) => Focus(
        onFocusChange: (la) {
          if (!la) surFini();
        },
        child: Builder(builder: _cadre),
      );

  Widget _cadre(BuildContext context) {
    final coins = BorderRadius.circular(NuitMesures.rayonBouton);
    return DecoratedBox(
      decoration: BoxDecoration(color: NuitCouleurs.sol, borderRadius: coins),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: coins,
          border: Focus.of(context).hasFocus
              ? Border.all(color: Colors.white, width: 3)
              : null,
        ),
        child: Stack(
          children: [
            Semantics(
              label: 'Nom de l’équipe $numero',
              child: TextField(
                controller: controle,
                minLines: 1,
                maxLines: null,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(40),
                  FilteringTextInputFormatter.deny(RegExp('[\n<>]')),
                ],
                style: NuitTexte.texte.enDemi.copyWith(height: 22 / 18),
                decoration: const InputDecoration(
                  filled: false,
                  isDense: true,
                  constraints: BoxConstraints(minHeight: 64),
                  contentPadding: EdgeInsets.fromLTRB(12, 13, 36, 13),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            const Positioned(
              right: 7,
              top: 14,
              child: IgnorePointer(
                child: Icon(
                  NuitIcones.crayon,
                  size: 24,
                  color: NuitCouleurs.gris,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sur le terrain : quelle équipe on regarde.
class _DeuxEquipes extends StatelessWidget {
  const _DeuxEquipes({
    required this.choisie,
    required this.nom,
    required this.kit,
    required this.code,
    required this.surEquipe,
  });

  final int choisie;
  final String Function(int) nom;
  final ClubKit Function(int) kit;
  final String? Function(int) code;
  final ValueChanged<int> surEquipe;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final e in [1, 2]) Expanded(child: _bouton(e))
            ],
          ),
        ),
      );

  Widget _bouton(int e) {
    final la = e == choisie;
    final couleur = la ? NuitCouleurs.encre : NuitCouleurs.gris;
    final c = code(e);
    return Semantics(
      container: true,
      button: true,
      selected: la,
      label: [nom(e), if (c != null) c].join(', '),
      child: NuitAppui(
        rayon: 20,
        echelle: .97,
        onTap: () => surEquipe(e),
        child: ExcludeSemantics(
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
            decoration: BoxDecoration(
              color: la ? NuitCouleurs.rouge : NuitTeinte.ardoise.fond,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              spacing: 10,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: NuitCouleurs.sol,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox(
                      width: 29,
                      child: KitJersey(kit: kit(e), tour: TourMaillot.halo)),
                ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nom(e),
                        style: NuitTexte.texte.enDemi
                            .copyWith(height: 20 / 18, color: couleur),
                      ),
                      if (c != null)
                        Text(
                          c,
                          style: NuitTexte.petit
                              .copyWith(height: 18 / 15, color: couleur),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
