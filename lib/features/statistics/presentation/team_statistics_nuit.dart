part of 'team_statistics_panel.dart';

const _couleursNuit = [
  NuitCouleurs.gagne,
  NuitCouleurs.nul,
  NuitCouleurs.perdu,
];

const _traitNuit = Color(0x21FFFFFF);

class _EquipeNuit extends StatelessWidget {
  const _EquipeNuit(this.s, {required this.derniers});

  final TeamStatistics s;

  /// Les derniers matchs, pour la saison en cours seulement.
  final bool derniers;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final deux = c.maxWidth >= NuitPlace.deuxColonnes;
          final m = CalendarMesuresNuit(
            largeur:
                (deux ? (c.maxWidth + NuitMesures.espace) / 2 : c.maxWidth) -
                    2 * NuitMesures.espace,
            echelle: MediaQuery.textScalerOf(context),
          );
          final bilan = NuitBulle(titre: 'Bilan', child: _bilan(m));
          final buts = NuitBulle(titre: 'Buts', child: _buts(m));
          final ecarts = [
            if (s.scoreMarginDistribution.isNotEmpty)
              NuitBulle(titre: 'Écart de score', child: _ecarts(m)),
          ];
          final series = NuitBulle(titre: 'Séries', child: _series(m));
          return deux
              ? NuitColonnes(
                  gauche: [bilan, ...ecarts],
                  droite: [buts, series],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [bilan, buts, ...ecarts, series],
                );
        },
      );

  Widget _bilan(CalendarMesuresNuit m) {
    final nombres = [s.wins, s.draws, s.losses];
    final pourcents = _roundedPercents(nombres);
    const noms = ['Victoires', 'Nuls', 'Défaites'];
    final rond = Container(
      width: 122,
      height: 122,
      padding: const EdgeInsets.all(3),
      child: CustomPaint(
        painter: _ResultsDonutPainter(
          values: nombres,
          trackColor: const Color(0x1AFFFFFF),
          colors: _couleursNuit,
          gap: .06,
        ),
        child: Center(
          child: SizedBox(
            width: 80,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text(
                    '${s.matchesPlayed}',
                    style: NuitTexte.grand.enFort.copyWith(color: Colors.white),
                  ),
                  Text(
                    s.matchesPlayed > 1 ? 'matchs' : 'match',
                    style: NuitTexte.petit.enGris.copyWith(height: 18 / 15),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final pc = math.max(42.0, m.largeurDe('100 %', NuitTexte.petit));
    final liste = Column(
      children: [
        for (var i = 0; i < 3; i++)
          MergeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38),
              child: Row(
                children: [
                  _Point(_couleursNuit[i]),
                  const SizedBox(width: 9),
                  Expanded(child: Text(noms[i], style: NuitTexte.texte)),
                  const SizedBox(width: 9),
                  Text('${nombres[i]}', style: NuitTexte.texte.enFort),
                  const SizedBox(width: 9),
                  SizedBox(
                    width: pc,
                    child: Text(
                      '${pourcents[i]} %',
                      textAlign: TextAlign.right,
                      style: NuitTexte.petit.enGris,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
    final large = 11 +
        27 +
        pc +
        m.largeurDe('Victoires', NuitTexte.texte) +
        m.largeurDe('${s.wins}', NuitTexte.texte.enFort);
    final carre = math.min(44.0, m.echelle.scale(30));
    final matchs = derniers ? s.recentResults : const <String>[];
    const phrase = 'Derniers matchs, le plus récent à droite';
    final dit = NuitTexte.petit.enGris.copyWith(height: 18 / 15);
    final suite = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final r in matchs)
          Semantics(
            label: switch (r) {
              'V' => 'Victoire',
              'N' => 'Nul',
              _ => 'Défaite',
            },
            excludeSemantics: true,
            child: Container(
              width: carre,
              height: carre,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: switch (r) {
                  'V' => NuitCouleurs.gagne,
                  'N' => NuitCouleurs.nul,
                  _ => NuitCouleurs.perdu,
                },
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                r,
                style: NuitTexte.texte.enDemi.copyWith(color: NuitCouleurs.sol),
              ),
            ),
          ),
      ],
    );
    final reste = m.largeur - 28 - matchs.length * (carre + 6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          // Texte agrandi : le rond passe au-dessus de sa liste.
          child: m.largeur - 28 - 122 - 18 >= large
              ? Row(
                  children: [
                    rond,
                    const SizedBox(width: 18),
                    Expanded(child: liste),
                  ],
                )
              : Column(
                  children: [rond, const SizedBox(height: 14), liste],
                ),
        ),
        if (matchs.isNotEmpty) ...[
          const Divider(
            height: 1,
            indent: 14,
            endIndent: 14,
            color: _traitNuit,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: reste >= m.motDe(phrase, NuitTexte.petit) + 30
                ? Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: m.equilibre(phrase, NuitTexte.petit, reste),
                            child: Text(phrase, style: dit),
                          ),
                        ),
                      ),
                      suite,
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: m.equilibre(
                          phrase,
                          NuitTexte.petit,
                          m.largeur - 28,
                        ),
                        child: Text(phrase, style: dit),
                      ),
                      const SizedBox(height: 8),
                      suite,
                    ],
                  ),
          ),
        ],
      ],
    );
  }

  Widget _buts(CalendarMesuresNuit m) {
    final d = s.goalDifference;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          child: _deux(
            _CarreNuit(
              m,
              '${s.goalsFor}',
              'marqués',
              '${_TeamGoalsCard._average(s.goalsForPerMatch)} par match',
              NuitCouleurs.gagne,
            ),
            _CarreNuit(
              m,
              '${s.goalsAgainst}',
              'encaissés',
              '${_TeamGoalsCard._average(s.goalsAgainstPerMatch)} par match',
              NuitCouleurs.perdu,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
          child: MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Text('Différence de buts', style: NuitTexte.texte),
                ),
                const SizedBox(width: 12),
                Text(
                  d > 0
                      ? '+$d'
                      : d < 0
                          ? '−${-d}'
                          : '0',
                  style: NuitTexte.texte.enFort.copyWith(
                    color: d > 0
                        ? NuitCouleurs.gagne
                        : d < 0
                            ? NuitCouleurs.perdu
                            : NuitCouleurs.nul,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _ecarts(CalendarMesuresNuit m) {
    final barres = _ScoreMarginCard.bucketsFor(s.scoreMarginDistribution);
    final plus = barres.fold<int>(1, (n, b) => math.max(n, b.count));
    final colonne = barres.fold<double>(
      17,
      (l, b) => math.max(
        l,
        2 +
            math.max(
              m.largeurDe(b.label, NuitTexte.petit),
              m.largeurDe('${b.count}', NuitTexte.petit.enDemi),
            ),
      ),
    );
    final milieu = barres.indexWhere((b) => b.color == _teamYellow);
    final dit = NuitTexte.petit.copyWith(height: 21 / 15);
    final place = m.largeur - 20;
    final dessin = SizedBox(
      width: math.max(place, barres.length * colonne),
      child: Row(
        children: [
          for (final (i, b) in barres.indexed)
            Expanded(
              child: _barre(
                b,
                plus,
                i < milieu
                    ? NuitCouleurs.perdu
                    : i == milieu
                        ? NuitCouleurs.nul
                        : NuitCouleurs.gagne,
                i < milieu
                    ? 'Défaite de ${b.label}'
                    : i == milieu
                        ? 'Nul'
                        : 'Victoire de ${b.label}',
              ),
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              'Nombre de matchs selon l’écart de buts final',
              style: NuitTexte.texte.enGris,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
            child: Wrap(
              spacing: 16,
              runSpacing: 2,
              children: [
                for (final (c, t) in const [
                  (NuitCouleurs.perdu, 'Défaites'),
                  (NuitCouleurs.nul, 'Nuls'),
                  (NuitCouleurs.gagne, 'Victoires'),
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Point(c),
                      const SizedBox(width: 7),
                      Flexible(child: Text(t, style: dit)),
                    ],
                  ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: dessin,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Écart de buts',
              textAlign: TextAlign.center,
              style: dit.enGris,
            ),
          ),
        ],
      ),
    );
  }

  Widget _barre(_MarginBucket b, int plus, Color couleur, String nom) {
    final chiffre = NuitTexte.petit.copyWith(height: 22 / 15);
    return Semantics(
      label: '$nom : ${b.count} match${b.count > 1 ? 's' : ''}',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(b.count > 0 ? '${b.count}' : '', style: chiffre.enDemi),
          Container(
            height: 120,
            alignment: Alignment.bottomCenter,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0x59FFFFFF))),
            ),
            child: FractionallySizedBox(
              widthFactor: .76,
              child: Container(
                height: 119 * b.count / plus,
                decoration: BoxDecoration(
                  color: couleur,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(6)),
                ),
              ),
            ),
          ),
          Text(b.label, style: chiffre.copyWith(color: couleur)),
        ],
      ),
    );
  }

  Widget _series(CalendarMesuresNuit m) {
    Widget serie(TeamStreak t, String nom, Color couleur) => _CarreNuit(
          m,
          '${t.length}',
          _streakLabel(t, nom),
          t.hasDates ? _periodeEnMots(t) : 'Aucune série',
          t.length > 0 ? couleur : NuitCouleurs.encre,
        );
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          if (derniers) _SerieDuMoment(m),
          _deux(
            serie(s.bestWinStreak, 'victoires d’affilée', NuitCouleurs.gagne),
            serie(
              s.bestUnbeatenStreak,
              'matchs sans défaite',
              NuitCouleurs.gagne,
            ),
          ),
          const SizedBox(height: 8),
          _deux(
            serie(s.worstLossStreak, 'défaites d’affilée', NuitCouleurs.perdu),
            serie(
              s.worstWinlessStreak,
              'matchs sans victoire',
              NuitCouleurs.perdu,
            ),
          ),
        ],
      ),
    );
  }

  Widget _deux(Widget a, Widget b) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: a),
            const SizedBox(width: 8),
            Expanded(child: b),
          ],
        ),
      );
}

/// Où en est l'équipe : ses victoires d'affilée, et ses matchs sans défaite
/// quand il y en a plus. Même calcul que l'Accueil d'avant : tous les matchs
/// joués, ceux d'avant l'appli compris, sans les matchs entre nous.
class _SerieDuMoment extends ConsumerStatefulWidget {
  const _SerieDuMoment(this.m);

  final CalendarMesuresNuit m;

  @override
  ConsumerState<_SerieDuMoment> createState() => _SerieDuMomentState();
}

class _SerieDuMomentState extends ConsumerState<_SerieDuMoment> {
  @override
  void initState() {
    super.initState();
    // Les Statistiques s'ouvrent aussi sans être passé par l'Accueil.
    Future.microtask(() {
      if (!mounted) return;
      final deja = ref.read(matchesControllerProvider);
      if (deja.includesAllSeasons && deja.matches.isNotEmpty) return;
      ref.read(matchesControllerProvider.notifier).load(allSeasons: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final joues = ref.watch(matchesControllerProvider);
    final archives = ref.watch(allHistoricalMatchesProvider).valueOrNull;
    // Tant qu'il manque des matchs, rien : jamais une série trop courte.
    if (!joues.includesAllSeasons || archives == null) {
      return const SizedBox.shrink();
    }
    final (:wins, :unbeaten) = teamStreaks([
      ...joues.matches,
      for (final a in archives) matchFromHistory(a),
    ]);
    final dit = [
      if (wins > 0) '$wins victoire${wins > 1 ? 's' : ''} d’affilée',
      if (unbeaten > wins)
        '$unbeaten match${unbeaten > 1 ? 's' : ''} sans défaite',
    ].join('\net ');
    final phrase =
        dit.isEmpty ? 'Pas de série en cours' : 'En ce moment\u00A0: $dit';
    final style = NuitTexte.texte.enDemi;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
      child: SizedBox(
        width: widget.m.equilibre(phrase, style, widget.m.largeur - 28),
        child: Text(phrase, textAlign: TextAlign.center, style: style),
      ),
    );
  }
}

/// « du 13 septembre au 11 octobre 2026 », « le 22 novembre 2026 ».
String _periodeEnMots(TeamStreak t) {
  final a = DateTime.tryParse(t.startDate!);
  final b = DateTime.tryParse(t.endDate!);
  if (a == null || b == null) return 'du ${t.startDate} au ${t.endDate}';
  final fin = nuitJourEnMots(b, annee: true);
  if (a == b) return 'le $fin';
  final debut = nuitJourEnMots(a, annee: true);
  if (a.year != b.year) return 'du $debut au $fin';
  if (a.month != b.month) {
    return 'du ${debut.replaceFirst(' ${a.year}', '')} au $fin';
  }
  return 'du ${debut.split(' ').first} au $fin';
}

class _Point extends StatelessWidget {
  const _Point(this.couleur);

  final Color couleur;

  @override
  Widget build(BuildContext context) => Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(color: couleur, shape: BoxShape.circle),
      );
}

/// Un nombre, ce qu'il compte, et une précision.
class _CarreNuit extends StatelessWidget {
  const _CarreNuit(this.m, this.nombre, this.nom, this.dit, this.couleur);

  final CalendarMesuresNuit m;
  final String nombre;
  final String nom;
  final String dit;
  final Color couleur;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 11),
          decoration: BoxDecoration(
            color: NuitCouleurs.sol,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
          ),
          child: Column(
            children: [
              Text(
                nombre,
                style: NuitTexte.grand.enFort
                    .copyWith(color: couleur, height: 30 / 24),
              ),
              _mots(nom, NuitTexte.texte),
              const SizedBox(height: 3),
              _mots(dit, NuitTexte.petit.enGris.copyWith(height: 18 / 15)),
            ],
          ),
        ),
      );

  /// Deux carrés par ligne : la place des mots est connue d'avance.
  Widget _mots(String t, TextStyle s) => SizedBox(
        width: m.equilibre(t, s, (m.largeur - 28) / 2 - 16),
        child: Text(t, textAlign: TextAlign.center, style: s),
      );
}
