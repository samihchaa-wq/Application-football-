part of 'club_kits_page.dart';

/// Identité du club et maillots : le nom, l'écusson et la
/// liste des maillots sur une page ; un maillot à la fois sur la sienne.
extension _IdentiteNuit on _ClubKitsPageState {
  bool get _identiteChange => _club != null && _nom.text.trim() != _club!.name;

  Future<void> _lisClub() async {
    try {
      final club = await ref.read(clubRepositoryProvider).fetchMyClub();
      if (!mounted) return;
      _redessine(() {
        _club = club;
        _nom.text = club.name;
        _panne = false;
      });
    } catch (_) {
      if (mounted) _redessine(() => _panne = true);
    }
  }

  Future<void> _enregistreIdentite() async {
    final nom = _nom.text.trim();
    _redessine(() {
      _fauteNom = nom.length < 2 || nom.length > 80
          ? 'Entre 2 et 80 caractères.'
          : null;
    });
    if (_fauteNom != null) return;
    _redessine(() => _saving = true);
    try {
      final depot = ref.read(clubRepositoryProvider);
      // Le nom court n'est pas affiché : le club garde le sien.
      final club = await depot.updateIdentity(
        name: nom,
        shortName: _club!.shortName,
      );
      if (!mounted) return;
      refreshClubConfiguration(ref.invalidate);
      ClubIdentity.set(name: club.name, shortName: club.shortName);
      final logo = _club?.logoPath;
      _redessine(() {
        _club = Club(
          id: club.id,
          name: club.name,
          shortName: club.shortName,
          inviteCode: club.inviteCode,
          primaryColor: club.primaryColor,
          secondaryColor: club.secondaryColor,
          logoPath: logo,
        );
        _nom.text = club.name;
      });
      _showMessage('Nom du club enregistré.');
    } catch (_) {
      if (mounted) _showMessage('Le nom du club n’a pas pu être enregistré.');
    } finally {
      if (mounted) _redessine(() => _saving = false);
    }
  }

  /// L'écusson change tout de suite, sans toucher au nom en cours de saisie.
  Future<void> _changeLogo(
    Future<Club> Function(ClubRepository depot) envoi, {
    required String fait,
    required String rate,
  }) async {
    _redessine(() => _envoieLogo = true);
    try {
      final depot = ref.read(clubRepositoryProvider);
      final club = await envoi(depot);
      if (!mounted) return;
      final avant = _club!;
      _redessine(
        () => _club = Club(
          id: avant.id,
          name: avant.name,
          shortName: avant.shortName,
          inviteCode: avant.inviteCode,
          primaryColor: avant.primaryColor,
          secondaryColor: avant.secondaryColor,
          logoPath: club.logoPath,
        ),
      );
      refreshClubConfiguration(ref.invalidate);
      ClubIdentity.setLogoUrl(depot.logoUrl(club));
      _showMessage(fait);
    } catch (_) {
      if (mounted) _showMessage(rate);
    } finally {
      if (mounted) _redessine(() => _envoieLogo = false);
    }
  }

  Future<void> _choisisLogo() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
    );
    if (image == null || !mounted) return;
    await _changeLogo(
      (depot) async => depot.uploadLogo(
        await image.readAsBytes(),
        image.name.contains('.') ? image.name.split('.').last : 'png',
        _club!.id,
      ),
      fait: 'Écusson enregistré.',
      rate: 'L’écusson n’a pas pu être envoyé (image JPEG, PNG ou WebP, 5 Mo '
          'max).',
    );
  }

  Future<void> _retireLogo() async {
    final oui = await nuitQuestion(
      context,
      titre: 'Retirer l’écusson\u00A0?',
      texte: 'L’appli affichera l’écusson neutre à la place.',
      oui: 'Retirer l’écusson',
    );
    if (!oui || !mounted) return;
    await _changeLogo(
      (depot) => depot.removeLogo(),
      fait: 'Écusson retiré.',
      rate: 'L’écusson n’a pas pu être retiré.',
    );
  }

  Future<void> _reglePhotos(ClubPhotoMode choix) async {
    _redessine(() => _enregistrePhotos = true);
    final boite = ProviderScope.containerOf(context, listen: false);
    final depot = boite.read(kitPhotosRepositoryProvider);
    try {
      await depot.setMode(choix);
      KitPhotos.setFromJson(await depot.fetch());
      if (mounted) {
        _showMessage('Choix enregistré.');
      }
    } catch (_) {
      if (mounted) _showMessage('Le réglage n’a pas pu être enregistré.');
    } finally {
      if (mounted) _redessine(() => _enregistrePhotos = false);
    }
  }

  Widget _nuit() {
    final club = _club;
    return NuitPage(
      titre: 'Identité et maillots',
      enfants: [
        NuitBulle(
          titre: 'Le club',
          interieur: const EdgeInsets.all(NuitMesures.marge),
          child: club == null
              ? _panne
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Impossible de charger l’identité du club.',
                          style: NuitTexte.texte.enGris,
                        ),
                        const SizedBox(height: 12),
                        NuitBouton.noir('Réessayer', onTap: _lisClub),
                      ],
                    )
                  : const Center(child: PfProgressIndicator())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Image(
                          image: ClubIdentity.crestImage,
                          width: 76,
                          height: 76,
                          fit: BoxFit.contain,
                          semanticLabel: 'Écusson du club',
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              NuitBouton.noir(
                                club.logoPath == null
                                    ? 'Choisir un écusson'
                                    : 'Changer l’écusson',
                                key: const Key('club-logo-pick'),
                                occupe: _envoieLogo,
                                onTap: _choisisLogo,
                              ),
                              if (club.logoPath != null) ...[
                                const SizedBox(height: 8),
                                NuitBouton.noir(
                                  'Retirer',
                                  key: const Key('club-logo-remove'),
                                  onTap: _envoieLogo ? null : _retireLogo,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    NuitChamp(
                      champKey: const Key('club-settings-name'),
                      nom: 'Nom du club',
                      controleur: _nom,
                      actif: !_saving,
                      majuscules: TextCapitalization.words,
                      remplissage: const [AutofillHints.organizationName],
                      erreur: _fauteNom,
                      surChange: (_) => _redessine(() => _fauteNom = null),
                    ),
                  ],
                ),
        ),
        NuitBulle(
          titre: 'Maillots',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NuitLignes([
                for (final k in _kits)
                  if (!k.archived)
                    NuitLigne(
                      key: ValueKey('kit-row-${k.slot.id}'),
                      avant: _Paire(k),
                      nom: k.label,
                      dit: k.slot == _parDefaut?.slot
                          ? 'Maillot par défaut'
                          : k.enabled
                              ? 'Proposé pour les matchs'
                              : 'Pas proposé pour les matchs',
                      onTap: _saving ? null : () => _ouvreMaillot(k),
                    ),
              ]),
              Padding(
                padding: NuitBulle.dans,
                child: NuitBouton.noir(
                  'Ajouter un maillot',
                  key: const ValueKey('club-kits-add'),
                  icone: NuitIcones.ajouter,
                  onTap: _saving ? null : () => _ouvreMaillot(null),
                ),
              ),
            ],
          ),
        ),
        NuitBulle(
          titre: 'Photos des joueurs',
          child: ValueListenableBuilder(
            valueListenable: KitPhotos.revision,
            builder: (context, _, __) => NuitLignes([
              for (final choix in ClubPhotoMode.values)
                NuitCoche(
                  key: ValueKey('photo-mode-${choix.id}'),
                  marge: NuitMesures.marge,
                  ronde: true,
                  texte: choix.label,
                  dit: choix.description,
                  valeur: KitPhotos.mode == choix,
                  onChange: _enregistrePhotos
                      ? null
                      : (_) {
                          if (KitPhotos.mode != choix) _reglePhotos(choix);
                        },
                ),
            ]),
          ),
        ),
        if (_kits.any((k) => k.archived))
          NuitBullePliable(
            titre: 'Maillots supprimés',
            child: NuitLignes([
              for (final k in _kits)
                if (k.archived)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                    child: Row(
                      children: [
                        SizedBox(
                            width: 38,
                            child: KitJersey(tour: TourMaillot.fin, kit: k)),
                        const SizedBox(width: 12),
                        Expanded(child: Text(k.label, style: NuitTexte.texte)),
                        const SizedBox(width: 12),
                        NuitBouton.noir(
                          'Restaurer',
                          key: ValueKey('kit-restore-${k.slot.id}'),
                          large: false,
                          onTap: _saving
                              ? null
                              : () => _garde(
                                    k.copyWith(archived: false, enabled: true),
                                    '${k.label} est de nouveau proposé.',
                                  ),
                        ),
                      ],
                    ),
                  ),
            ]),
          ),
      ],
      bas: _identiteChange
          ? NuitBouton.rouge(
              'Enregistrer',
              occupe: _saving,
              onTap: _enregistreIdentite,
            )
          : null,
    );
  }

  /// Le maillot par défaut est le premier proposé.
  ClubKit? get _parDefaut =>
      _kits.where((k) => k.enabled && !k.archived).firstOrNull;

  /// Enregistre un maillot, nouveau ou changé. En cas d'échec, rien ne bouge.
  /// [premier] : il devient le maillot par défaut. Sinon le maillot par défaut
  /// ne change pas, même si un maillot rangé avant lui est de nouveau proposé.
  Future<bool> _garde(ClubKit kit, String fait, {bool premier = false}) async {
    final kits = List.of(_kits);
    final defaut = premier ? kit.slot : _parDefaut?.slot;
    final noms = [for (final c in _labels) c.text];
    final i = _kits.indexWhere((k) => k.slot == kit.slot);
    _redessine(() {
      if (i < 0) {
        _kits.add(kit);
        _labels.add(TextEditingController(text: kit.label));
      } else {
        _kits[i] = kit;
        _labels[i].text = kit.label;
      }
      final d = _kits.indexWhere((k) => k.slot == defaut && k.enabled);
      if (d > 0) {
        _kits.insert(0, _kits.removeAt(d));
        _labels.insert(0, _labels.removeAt(d));
      }
    });
    if (await _save(fait)) return true;
    if (!mounted) return false;
    _redessine(() {
      while (_labels.length > noms.length) {
        _labels.removeLast().dispose();
      }
      _kits = kits;
      for (final (j, nom) in noms.indexed) {
        _labels[j].text = nom;
      }
    });
    return false;
  }

  /// Le dernier maillot proposé ne se retire pas.
  bool _dernier(ClubKit kit) =>
      kit.enabled && _kits.where((k) => k.enabled && !k.archived).length < 2;

  Future<void> _ouvreMaillot(ClubKit? kit) => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _PageMaillot(
            depart: kit ?? _newKit(),
            neuf: kit == null,
            dernier: kit != null && _dernier(kit),
            enregistre: (k) => _garde(k, 'Maillot enregistré.'),
            parDefaut: kit == null || kit.slot == _parDefaut?.slot
                ? null
                : (k) => _garde(
                      k.copyWith(enabled: true),
                      '${k.label} est le maillot par défaut.',
                      premier: true,
                    ),
            supprime: () => _garde(
              kit!.copyWith(archived: true, enabled: false),
              'Maillot supprimé.',
            ),
          ),
        ),
      );
}

/// La tenue des joueurs et celle du gardien, côte à côte.
class _Paire extends StatelessWidget {
  const _Paire(this.kit);

  final ClubKit kit;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Opacity(
          opacity: kit.enabled ? 1 : .45,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                  width: 38, child: KitJersey(tour: TourMaillot.fin, kit: kit)),
              const SizedBox(width: 4),
              SizedBox(
                width: 38,
                child: KitJersey(
                    tour: TourMaillot.fin, kit: kit, isGoalkeeper: true),
              ),
            ],
          ),
        ),
      );
}

class _PageMaillot extends StatefulWidget {
  const _PageMaillot({
    required this.depart,
    required this.neuf,
    required this.dernier,
    required this.enregistre,
    required this.parDefaut,
    required this.supprime,
  });

  final ClubKit depart;
  final bool neuf;

  /// Le seul maillot proposé : ni coupé, ni supprimé.
  final bool dernier;
  final Future<bool> Function(ClubKit kit) enregistre;

  /// Null pour un nouveau maillot, ou s'il l'est déjà.
  final Future<bool> Function(ClubKit kit)? parDefaut;
  final Future<bool> Function() supprime;

  @override
  State<_PageMaillot> createState() => _PageMaillotState();
}

class _PageMaillotState extends State<_PageMaillot> {
  late ClubKit _kit = widget.depart;
  late final _nom = TextEditingController(text: widget.depart.label);
  bool _gardien = false;
  bool _manches = false;
  bool _occupe = false;
  bool _fini = false;
  String? _faute;

  ClubKit get _saisi => _kit.copyWith(label: _nom.text.trim());
  bool get _change => !_fini && (widget.neuf || _saisi != widget.depart);

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  Color get _couleur => switch ((_gardien, _manches)) {
        (false, false) => _kit.body,
        (false, true) => _kit.trim,
        (true, false) => _kit.goalkeeperBody,
        (true, true) => _kit.goalkeeperTrim,
      };

  void _peins(Color c) => setState(
        () => _kit = switch ((_gardien, _manches)) {
          (false, false) => _kit.copyWith(body: c),
          (false, true) => _kit.copyWith(trim: c),
          (true, false) => _kit.copyWith(goalkeeperBody: c),
          (true, true) => _kit.copyWith(goalkeeperTrim: c),
        },
      );

  void _dit(String mot) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(mot)));

  Future<void> _envoie(Future<bool> Function() action) async {
    setState(() => _occupe = true);
    final bon = await action();
    if (!mounted) return;
    setState(() {
      _occupe = false;
      _fini = bon;
    });
    if (bon) Navigator.pop(context);
  }

  void _enregistre(Future<bool> Function(ClubKit kit) action) {
    if (_nom.text.trim().isEmpty) {
      setState(() => _faute = 'Donne un nom au maillot.');
      return;
    }
    _envoie(() => action(_saisi));
  }

  Future<void> _supprime() async {
    if (widget.dernier) return _dit('Garde au moins un maillot proposé.');
    final oui = await nuitQuestion(
      context,
      titre: 'Supprimer ${widget.depart.label}\u00A0?',
      texte: 'Il ne sera plus proposé. Les matchs déjà joués le gardent, et '
          'tu pourras le restaurer.',
      oui: 'Supprimer le maillot',
    );
    if (oui && mounted) await _envoie(widget.supprime);
  }

  Widget _vue(bool gardien) {
    final choisi = _gardien == gardien;
    return Expanded(
      child: Semantics(
        container: true,
        button: true,
        selected: choisi,
        label: gardien ? 'Gardien' : 'Joueurs',
        excludeSemantics: true,
        onTap: () => setState(() => _gardien = gardien),
        child: NuitAppui(
          key: ValueKey(gardien ? 'kit-goalkeeper' : 'kit-players'),
          onTap: () => setState(() => _gardien = gardien),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 7),
            decoration: BoxDecoration(
              color: choisi
                  ? NuitCouleurs.sol
                  : NuitCouleurs.sol.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                SizedBox(
                  width: 86,
                  child: KitJersey(
                      tour: TourMaillot.fin, kit: _kit, isGoalkeeper: gardien),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                  decoration: BoxDecoration(
                    color: choisi ? NuitCouleurs.rouge : null,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Text(
                    gardien ? 'Gardien' : 'Joueurs',
                    style: choisi
                        ? NuitTexte.texte.copyWith(color: Colors.white)
                        : NuitTexte.texte,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<List<KitPattern>> _rangs(BuildContext context) {
    const tous = KitPattern.values;
    final serre = MediaQuery.textScalerOf(context).scale(1) > 1.2 ||
        MediaQuery.sizeOf(context).width < 340;
    return serre ? [tous.sublist(0, 2), tous.sublist(2)] : [tous];
  }

  Widget _modele(KitPattern p) {
    final choisi = p == (_gardien ? _kit.goalkeeperPattern : _kit.pattern);
    final essai = _gardien
        ? _kit.copyWith(goalkeeperPattern: p)
        : _kit.copyWith(pattern: p);
    void prend() => setState(() => _kit = essai);
    return Expanded(
      child: Semantics(
        container: true,
        button: true,
        inMutuallyExclusiveGroup: true,
        selected: choisi,
        label: p.label,
        excludeSemantics: true,
        onTap: prend,
        child: NuitAppui(
          key: ValueKey('kit-pattern-${p.name}'),
          onTap: prend,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: NuitCouleurs.sol,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: choisi ? Colors.white : NuitCouleurs.sol,
                width: 2,
              ),
            ),
            child: Column(
              children: [
                SizedBox(
                  width: 42,
                  height: 48,
                  child: KitJersey(
                      tour: TourMaillot.fin,
                      kit: essai,
                      isGoalkeeper: _gardien),
                ),
                const SizedBox(height: 6),
                Text(
                  p.label,
                  textAlign: TextAlign.center,
                  style: NuitTexte.petit.copyWith(height: 18 / 15),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pastille(String hex, String nom, double largeur) {
    final couleur = AppTheme.parseHex(hex)!;
    final choisi = hex == colorToHex(_couleur);
    final mot = '${nom[0].toUpperCase()}${nom.substring(1)}';
    return Semantics(
      container: true,
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: choisi,
      label: mot,
      excludeSemantics: true,
      onTap: () => _peins(couleur),
      child: NuitAppui(
        key: ValueKey('kit-color-$hex'),
        onTap: () => _peins(couleur),
        child: SizedBox(
          width: largeur,
          child: Column(
            children: [
              const SizedBox(height: 5),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: couleur,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: choisi ? Colors.white : const Color(0xFF8F9BAA),
                    width: 2,
                  ),
                  boxShadow: [
                    if (choisi) ...[
                      const BoxShadow(color: Colors.white, spreadRadius: 4),
                      BoxShadow(
                          color: NuitTeinte.ardoise.fond, spreadRadius: 2),
                    ],
                  ],
                ),
                child: AnimatedScale(
                  scale: choisi ? 1 : 0,
                  duration: NuitMouvement.dureeDe(context),
                  curve: NuitMouvement.ressort,
                  child: Icon(
                    NuitIcones.check,
                    size: 26,
                    color: couleur.computeLuminance() > .3
                        ? NuitCouleurs.sol
                        : Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                mot,
                textAlign: TextAlign.center,
                style: (choisi ? NuitTexte.petit.enDemi : NuitTexte.petit)
                    .copyWith(height: 17 / 15),
              ),
              const SizedBox(height: 5),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final de = _gardien ? 'du gardien' : 'des joueurs';
    final hex = colorToHex(_couleur);
    final couleurs = {
      // Une couleur tirée de celles du club reste montrée et choisie.
      if (!_ClubKitsPageState.palette.containsKey(hex)) hex: 'actuelle',
      ..._ClubKitsPageState.palette,
    };
    return UnsavedChangesGuard(
      saving: _occupe,
      hasChanges: () => _change,
      confirm: confirmDiscardEdits,
      child: NuitPage(
        titre: widget.neuf ? 'Nouveau maillot' : widget.depart.label,
        // L'aperçu reste en haut : on voit le résultat à chaque couleur.
        fixe: Container(
          margin: const EdgeInsets.fromLTRB(
            NuitMesures.espace,
            0,
            NuitMesures.espace,
            NuitMesures.espace,
          ),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: NuitTeinte.ardoise.fond,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
          ),
          child: Row(
            children: [_vue(false), const SizedBox(width: 8), _vue(true)],
          ),
        ),
        enfants: [
          NuitBulle(
            titre: 'Modèle $de',
            interieur: const EdgeInsets.all(10),
            child: Column(
              children: [
                // Texte agrandi : deux par rangée, pour ne couper aucun mot.
                for (final (i, rang) in _rangs(context).indexed) ...[
                  if (i > 0) const SizedBox(height: 8),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (j, p) in rang.indexed) ...[
                          if (j > 0) const SizedBox(width: 8),
                          _modele(p),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          NuitBulle(
            titre: 'Couleurs $de',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                  child: NuitOnglets<bool>(
                    dedans: true,
                    nom: 'Partie à colorer',
                    choix: const [(false, 'Maillot'), (true, 'Manches et col')],
                    valeur: _manches,
                    onChange: (v) => setState(() => _manches = v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 8, 14),
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final mini =
                          62 * MediaQuery.textScalerOf(context).scale(1);
                      final n = ((c.maxWidth + 4) / (mini + 4)).floor();
                      final l = (c.maxWidth - 4 * (n - 1)) / n - .01;
                      return Wrap(
                        spacing: 4,
                        runSpacing: 6,
                        children: [
                          for (final e in couleurs.entries)
                            _pastille(e.key, e.value, l),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          NuitBulle(
            titre: 'Ce maillot',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: NuitBulle.dans,
                  child: NuitChamp(
                    champKey: ValueKey('kit-label-${widget.depart.slot.id}'),
                    nom: 'Nom du maillot',
                    controleur: _nom,
                    actif: !_occupe,
                    max: ClubKits.maxLabelLength,
                    majuscules: TextCapitalization.sentences,
                    erreur: _faute,
                    surChange: (_) => setState(() => _faute = null),
                  ),
                ),
                NuitInterrupteur(
                  key: ValueKey('kit-enabled-${widget.depart.slot.id}'),
                  texte: 'Proposé pour les matchs',
                  marge: NuitMesures.marge,
                  serre: true,
                  occupe: _occupe,
                  valeur: _kit.enabled,
                  onChange: (v) {
                    if (!v && widget.dernier) {
                      _dit('Garde au moins un maillot proposé.');
                    } else {
                      setState(() => _kit = _kit.copyWith(enabled: v));
                    }
                  },
                ),
              ],
            ),
          ),
          if (widget.parDefaut case final parDefaut?)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NuitMesures.espace,
                0,
                NuitMesures.espace,
                NuitMesures.espace,
              ),
              child: NuitBouton.noir(
                'Mettre par défaut',
                key: ValueKey('kit-default-${widget.depart.slot.id}'),
                onTap: _occupe ? null : () => _enregistre(parDefaut),
              ),
            ),
          if (!widget.neuf)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NuitMesures.espace,
                0,
                NuitMesures.espace,
                NuitMesures.espace,
              ),
              child: NuitBouton.noir(
                'Supprimer ce maillot',
                key: ValueKey('kit-archive-${widget.depart.slot.id}'),
                onTap: _occupe ? null : _supprime,
              ),
            ),
        ],
        bas: NuitBouton.rouge(
          'Enregistrer',
          key: const ValueKey('club-kits-save'),
          occupe: _occupe,
          onTap: _change ? () => _enregistre(widget.enregistre) : null,
        ),
      ),
    );
  }
}
