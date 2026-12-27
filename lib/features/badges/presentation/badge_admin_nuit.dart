part of 'badge_admin_page.dart';

/// Gestion des badges, nouveau design : les listes, la fiche d'un badge, le
/// décerner, en créer un.
class _BadgesNuit extends StatefulWidget {
  const _BadgesNuit({
    required this.badges,
    required this.nom,
    required this.description,
    required this.image,
    required this.cree,
    required this.surImage,
    required this.surCree,
    required this.relit,
  });

  final AsyncValue<List<BadgeDef>> badges;
  final TextEditingController nom;
  final TextEditingController description;
  final Uint8List? image;
  final bool cree;
  final VoidCallback surImage;
  final Future<bool> Function() surCree;
  final VoidCallback relit;

  @override
  State<_BadgesNuit> createState() => _BadgesNuitState();
}

enum _Onglet { mysteres, communs, creer }

class _BadgesNuitState extends State<_BadgesNuit> {
  _Onglet _onglet = _Onglet.mysteres;
  final _defile = ScrollController();
  String? _fauteNom;
  String? _fauteImage;

  @override
  void dispose() {
    _defile.dispose();
    super.dispose();
  }

  void _montre(_Onglet o) {
    if (o == _onglet) return;
    setState(() => _onglet = o);
    if (_defile.hasClients) _defile.jumpTo(0);
  }

  Future<void> _creer() async {
    setState(() {
      _fauteNom =
          widget.nom.text.trim().isEmpty ? 'Donne un nom au badge.' : null;
      _fauteImage = widget.image?.isNotEmpty == true
          ? null
          : 'Choisis d’abord une image.';
    });
    if (_fauteNom != null || _fauteImage != null) return;
    if (await widget.surCree() && mounted) _montre(_Onglet.mysteres);
  }

  Widget _liste(String titre, List<BadgeDef> badges) => badges.isEmpty
      ? const SizedBox.shrink()
      : NuitBulle(
          titre: titre,
          child: NuitLignes([
            for (final b in badges)
              NuitLigne(
                ample: true,
                avant: _Embleme(b),
                nom: b.name,
                dit: b.description.isEmpty ? null : b.description,
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => _FicheBadge(badge: b)),
                ),
              ),
          ]),
        );

  List<Widget> _listes(List<BadgeDef> tous) {
    if (_onglet == _Onglet.mysteres) {
      final l = tous.where((b) => b.isMystery).toList()
        ..sort((a, b) => compareBadgeNames(a.name, b.name));
      return [
        _liste(
          'À décerner toi-même',
          [
            for (final b in l)
              if (!b.awardedAutomatically) b,
          ],
        ),
        _liste(
          'Décernés automatiquement',
          [
            for (final b in l)
              if (b.awardedAutomatically) b,
          ],
        ),
      ];
    }
    // Les badges qui comptent la même chose sont ensemble.
    final groupes = <String, List<BadgeDef>>{};
    for (final b in tous) {
      if (!b.isMystery) (groupes[_groupe(b)] ??= []).add(b);
    }
    return [for (final e in groupes.entries) _liste(e.key, e.value)];
  }

  List<Widget> _creation() => [
        NuitBulle(
          titre: 'Image',
          interieur: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            children: [
              ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: widget.nom,
                  builder: (context, _) => BadgeEmblem(
                    emoji: '🏅',
                    imageBytes: widget.image,
                    color: kCustomBadgeColorHex,
                    descriptor: BadgeDescriptor(
                      widget.nom.text.trim().isEmpty
                          ? 'NOM DU BADGE'
                          : widget.nom.text.trim().toUpperCase(),
                    ),
                    size: 112,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    NuitBouton.noir(
                      widget.image == null
                          ? 'Choisir une image'
                          : 'Changer l’image',
                      onTap: widget.cree
                          ? null
                          : () {
                              setState(() => _fauteImage = null);
                              widget.surImage();
                            },
                    ),
                    const SizedBox(height: 6),
                    if (_fauteImage != null)
                      Text(
                        _fauteImage!,
                        style:
                            NuitTexte.petit.copyWith(color: NuitCouleurs.non),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        NuitBulle(
          titre: 'Texte',
          interieur: NuitBulle.dans,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NuitChamp(
                nom: 'Nom du badge',
                controleur: widget.nom,
                actif: !widget.cree,
                majuscules: TextCapitalization.sentences,
                erreur: _fauteNom,
                surChange: (_) {
                  if (_fauteNom != null) setState(() => _fauteNom = null);
                },
              ),
              const SizedBox(height: 26),
              NuitChamp(
                nom: 'Description',
                controleur: widget.description,
                actif: !widget.cree,
                grandit: true,
                majuscules: TextCapitalization.sentences,
                aide: 'Ce qu’il faut faire pour le gagner. Facultatif.',
              ),
            ],
          ),
        ),
      ];

  @override
  Widget build(BuildContext context) => NuitPage(
        titre: 'Badges',
        defilement: _defile,
        enfants: [
          NuitOnglets<_Onglet>(
            nom: 'Badges',
            choix: const [
              (_Onglet.mysteres, 'Mystères'),
              (_Onglet.communs, 'Communs'),
              (_Onglet.creer, 'Créer'),
            ],
            valeur: _onglet,
            onChange: _montre,
          ),
          if (_onglet == _Onglet.creer)
            ..._creation()
          else
            ...widget.badges.when(
              skipLoadingOnReload: true,
              loading: () => const [
                PfDelayedReveal(child: NuitSeule.attend()),
              ],
              error: (e, _) => [
                NuitSeule(
                  icone: NuitIcones.sansReseau,
                  titre: 'Impossible de charger les badges',
                  texte: humanizeError(e),
                  bouton: NuitBouton.noir('Réessayer', onTap: widget.relit),
                ),
              ],
              data: _listes,
            ),
        ],
        bas: _onglet == _Onglet.creer
            ? NuitBouton.rouge(
                'Créer le badge',
                occupe: widget.cree,
                onTap: _creer,
              )
            : null,
      );
}

/// Ce que comptent des badges voisins, en clair.
String _groupe(BadgeDef b) => switch (b.metric) {
      'matches_played_season' => 'Matchs dans la saison',
      'matches_played' => 'Matchs depuis toujours',
      'goals_season' => 'Buts dans la saison',
      'goals' => 'Buts depuis toujours',
      'assists_season' => 'Passes décisives dans la saison',
      'assists' => 'Passes décisives depuis toujours',
      'wins_season' => 'Victoires dans la saison',
      'wins' => 'Victoires depuis toujours',
      'clean_sheets_season' => 'Matchs sans but encaissé dans la saison',
      'clean_sheets' => 'Matchs sans but encaissé depuis toujours',
      'mvp' => 'Homme du match',
      'app_days' => 'Jours sur l’appli',
      'max_match_goals' => 'Buts dans un match',
      'max_match_assists' => 'Passes décisives dans un match',
      'seasons_complete' => 'Saisons complètes',
      'bet_against_grinta' => 'Pronostics',
      final m? when m.startsWith('title_') => 'Titres de la saison',
      _ when b.code.startsWith('role_') => 'Rôle',
      _ when b.isBallonDor => 'Ballon d’or',
      _ when b.category == 'faits_de_jeu' => 'Faits de jeu',
      _ => 'Autres badges',
    };

class _Embleme extends StatelessWidget {
  const _Embleme(this.badge, {this.taille = 58});

  final BadgeDef badge;
  final double taille;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: BadgeEmblem(
          emoji: badge.emoji,
          imageUrl: badge.imageUrl,
          color: badge.color,
          baremeLabel: baremeLabelFor(badge.metric, badge.threshold),
          descriptor: badgeDescriptorFor(
            code: badge.code,
            metric: badge.metric,
            category: badge.category,
            name: badge.name,
          ),
          showStar: badge.hasStar,
          size: taille,
        ),
      );
}

String _combien(int n) => switch (n) {
      0 => 'Encore décerné à personne.',
      1 => 'Déjà décerné à 1 personne.',
      _ => 'Déjà décerné à $n personnes.',
    };

/// Un badge : ce qu'il récompense, ce qu'on peut y changer, le décerner.
class _FicheBadge extends ConsumerStatefulWidget {
  const _FicheBadge({required this.badge});

  final BadgeDef badge;

  @override
  ConsumerState<_FicheBadge> createState() => _FicheBadgeState();
}

class _FicheBadgeState extends ConsumerState<_FicheBadge> {
  int? _nombre;

  @override
  void initState() {
    super.initState();
    _compte();
  }

  Future<void> _compte() async {
    try {
      final gens = await ref
          .read(badgeAdminRepositoryProvider)
          .fetchAwardees(widget.badge.code);
      if (mounted) setState(() => _nombre = gens.length);
    } catch (_) {
      // Le nombre est un plus : sans lui, la fiche reste utile.
    }
  }

  @override
  Widget build(BuildContext context) {
    final tous = ref.watch(badgeCatalogProvider).valueOrNull ?? const [];
    final b = tous.where((x) => x.code == widget.badge.code).firstOrNull ??
        widget.badge;
    final paliers = b.metric == null || b.standalone
        ? <BadgeDef>[b]
        : ([
            for (final x in tous)
              if (x.metric == b.metric && x.kind == b.kind && !x.standalone) x,
          ]..sort((x, y) => (x.threshold ?? 0).compareTo(y.threshold ?? 0)));
    final i = paliers.indexWhere((x) => x.code == b.code);
    return NuitPage(
      titre: b.name,
      enfants: [
        NuitBulle(
          interieur: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            children: [
              _Embleme(b, taille: 112),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (b.description.isNotEmpty)
                      Text(b.description, style: NuitTexte.texte),
                    if (_nombre case final n?) ...[
                      if (b.description.isNotEmpty) const SizedBox(height: 8),
                      Text(_combien(n), style: NuitTexte.petit.enGris),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        NuitBulle(
          titre: 'Modifier',
          child: NuitLignes([
            BadgeTextEditorButton(badge: b),
            BadgeImageEditorButton(badge: b),
            if (b.hasAdjustableThreshold)
              BadgeThresholdEditorButton(
                badge: b,
                compte: _groupe(b),
                // Le nombre reste entre ses voisins : on le dit avant.
                min: i > 0 ? (paliers[i - 1].threshold ?? 0) + 1 : 1,
                max: i >= 0 && i < paliers.length - 1
                    ? (paliers[i + 1].threshold ?? 10001) - 1
                    : 10000,
              ),
          ]),
        ),
        if (paliers.length > 1)
          NuitBulle(
            titre: 'Tous les paliers',
            child: NuitLignes([
              for (final p in paliers)
                ColoredBox(
                  color: p.code == b.code
                      ? NuitCouleurs.sol
                      : NuitCouleurs.sol.withValues(alpha: 0),
                  child: NuitLigne(
                    ample: true,
                    avant: _Embleme(p),
                    nom: p.name,
                    dit: p.description.isEmpty ? null : p.description,
                    etat: p.code == b.code ? 'Celui-ci' : null,
                    couleurEtat: Colors.white,
                  ),
                ),
            ]),
          ),
      ],
      bas: NuitBouton.rouge(
        'Décerner ce badge',
        onTap: () async {
          await Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => _AwardSheet(badge: b)),
          );
          if (mounted) await _compte();
        },
      ),
    );
  }
}

extension _DecerneNuit on _AwardSheetState {
  Widget _nuit(AsyncValue<List<AdminPerson>> gens) {
    final b = widget.badge;
    final gardiens = b.code == 'role_goalkeeper';
    final titre = 'Décerner ${b.name}';
    final erreur = _error ??
        (gens.hasError && !gens.hasValue ? humanizeError(gens.error!) : null);
    if (erreur != null) {
      return NuitPage(
        titre: titre,
        centre: true,
        enfants: [
          NuitSeule(
            icone: NuitIcones.sansReseau,
            titre: 'Impossible de charger la liste',
            texte: erreur,
            bouton: NuitBouton.noir(
              'Réessayer',
              onTap: () {
                _relit();
                ref.invalidate(adminPeopleProvider);
              },
            ),
          ),
        ],
      );
    }
    if (_loading || !gens.hasValue) {
      return NuitPage(
        titre: titre,
        centre: true,
        enfants: const [PfDelayedReveal(child: NuitSeule.attend())],
      );
    }
    final reste = [
      for (final p in gens.requireValue)
        if ((!gardiens || p.isGoalkeeper) && !_awardees.contains(p.id)) p,
    ];
    if (reste.isEmpty) {
      return NuitPage(
        titre: titre,
        centre: true,
        enfants: [
          NuitSeule(
            icone: NuitIcones.trophy,
            ton: NuitTon.petit,
            titre: gardiens
                ? 'Tous les gardiens ont déjà ce badge'
                : 'Tout le monde a déjà ce badge',
            texte: 'Il n’y a plus personne à qui le décerner.',
          ),
        ],
      );
    }
    final vus = [
      for (final p in reste)
        if (_query.isEmpty || nameContains(p.name, _query)) p,
    ];
    final n = _awardees.length;
    return NuitPage(
      titre: titre,
      enfants: [
        NuitBulle(
          interieur: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            children: [
              _Embleme(b),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (b.description.isNotEmpty) ...[
                      Text(b.description, style: NuitTexte.texte),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      '${_combien(n)}'
                      '${n == 0 ? '' : ' La liste montre les autres.'}',
                      style: NuitTexte.petit.enGris,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        NuitBulle(
          titre: 'À qui\u00A0?',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: NuitBulle.dans,
                child: NuitChamp(nom: 'Rechercher', surChange: _cherche),
              ),
              if (vus.isEmpty)
                Padding(
                  padding: NuitBulle.dans,
                  child: Text(
                    gardiens
                        ? 'Aucun gardien trouvé.'
                        : 'Aucune personne trouvée.',
                    style: NuitTexte.texte,
                  ),
                )
              else ...[
                NuitLignes([
                  for (final p in vus)
                    NuitLigne(
                      key: ValueKey('award-${p.id}'),
                      avant: PhotoMembre(profil: p.id, nom: p.name, taille: 44),
                      nom: p.name,
                      occupe: _busy.contains(p.id),
                      chevron: false,
                      apres: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: NuitCouleurs.sol,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text('Décerner', style: NuitTexte.texte),
                      ),
                      onTap: _busy.isEmpty ? () => _award(p) : null,
                    ),
                ]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
