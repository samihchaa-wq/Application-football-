part of 'player_card_page.dart';

/// Les noms d'une période, comme dans les Statistiques.
const _periodesNuit = [
  (StatisticsPeriod.current, 'Saison'),
  (StatisticsPeriod.previous, 'Précédente'),
  (StatisticsPeriod.allTime, 'Carrière'),
];

const _argentNuit = Color(0xFFDBE3EC);
const _bronzeNuit = Color(0xFFF0A36A);

Color _couleurDe(String resultat) => switch (resultat) {
      'V' => NuitCouleurs.gagne,
      'D' => NuitCouleurs.perdu,
      _ => NuitCouleurs.nul,
    };

String _motDe(String resultat) => switch (resultat) {
      'V' => 'Gagné',
      'D' => 'Perdu',
      _ => 'Nul',
    };

/// « 2026-2027 » devient « Saison 2026-2027 ».
String _titrePeriode(StatisticsPeriod periode, String nom) {
  if (periode == StatisticsPeriod.allTime) return 'Toutes ses saisons';
  return RegExp(r'^\d').hasMatch(nom) ? 'Saison $nom' : nom;
}

extension _FicheNuit on _PlayerCardPageState {
  Widget _nuit({
    required PlayerCardKey cle,
    required PlayerCardDetails info,
    required String nom,
    required bool gardien,
    required AsyncValue<StatisticsPeriodData> chiffres,
    required int? matchsEquipe,
    required AsyncValue<List<PlayerSeasonStats>>? saisons,
  }) {
    final derniers = info.recentMatches;
    return NuitPage(
      titre: 'Fiche joueur',
      surTire: () => _refresh(cle),
      enfants: [
        _Hero(
          name: nom,
          nickname: info.nickname,
          photoUrl: info.photoUrl,
          profileId: info.profileId,
          isGoalkeeper: gardien,
        ),
        NuitOnglets(
          nom: 'Période',
          choix: _periodesNuit,
          valeur: _period,
          onChange: _choosePeriod,
        ),
        ...chiffres.when(
          loading: () => const [NuitSeule.attend()],
          error: (e, _) => [
            NuitSeule(
              icone: NuitIcones.alerte,
              titre: 'Chiffres indisponibles',
              texte: humanizeError(e),
            ),
          ],
          data: (data) {
            final titre = _titrePeriode(data.period, data.label);
            final ligne =
                data.players.where((p) => isPlayerOfCard(p, cle)).firstOrNull;
            if (ligne == null) {
              return [_VideNuit(titre, 'Aucun match sur cette période.')];
            }
            return [
              NuitBulle(
                titre: titre,
                interieur: const EdgeInsets.all(10),
                child: _StatGrid(
                  playerKey: cle,
                  player: ligne,
                  data: data,
                  teamMatches: matchsEquipe,
                ),
              ),
              _RecordCard(player: ligne, recent: derniers),
              if (_period == StatisticsPeriod.allTime && saisons != null)
                _evolutionCard(cle, saisons, gardien),
            ];
          },
        ),
        if (derniers.isEmpty)
          const _VideNuit(
            'Derniers matchs',
            'Aucun match suivi dans l’application pour l’instant.',
            teinte: NuitTeinte.marine,
          )
        else
          NuitBulle(
            titre: 'Derniers matchs',
            teinte: NuitTeinte.marine,
            child: NuitLignes([for (final m in derniers) _MatchNuit(m)]),
          ),
        if (info.profileId != null &&
            ref.watch(clubModuleEnabledProvider(ClubModule.badges)))
          _BadgeSection(profileId: info.profileId!),
      ],
    );
  }
}

/// Une phrase seule dans une bulle.
class _VideNuit extends StatelessWidget {
  const _VideNuit(this.titre, this.texte, {this.teinte = NuitTeinte.ardoise});

  final String titre;
  final String texte;
  final NuitTeinte teinte;

  @override
  Widget build(BuildContext context) => NuitBulle(
        titre: titre,
        teinte: teinte,
        interieur: NuitBulle.dans,
        child: Text(texte, style: NuitTexte.texte.enGris),
      );
}

/// Sa photo, son nom, son avatar, et le badge qu'il porte.
class _TeteNuit extends StatelessWidget {
  const _TeteNuit({
    required this.nom,
    required this.surnom,
    required this.photo,
    required this.gardien,
    required this.avatar,
    required this.badge,
  });

  final String nom;
  final String? surnom;
  final String? photo;
  final bool gardien;
  final AsyncValue<Avatar> avatar;
  final StatisticsBadgeEmblemData? badge;

  /// Un petit écran garde d'abord la place du nom.
  static double _cote(BuildContext context) =>
      (MediaQuery.sizeOf(context).width * .2).clamp(56.0, 84.0);

  @override
  Widget build(BuildContext context) => NuitBulle(
        interieur: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        child: Row(
          children: [
            PlayerAvatar(
              photoUrl: photo,
              isGoalkeeper: gardien,
              size: 72,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WordSafeText(
                    nom,
                    minScale: .4,
                    style: NuitTexte.grand,
                  ),
                  if (surnom != null)
                    Text('«\u00A0$surnom\u00A0»',
                        style: NuitTexte.texte.enGris),
                ],
              ),
            ),
            // Sa place est gardée pendant qu'il arrive : le nom ne bouge pas.
            if (avatar.hasValue || avatar.isLoading) ...[
              const SizedBox(width: 6),
              SizedBox.square(
                dimension: _cote(context),
                child: switch (avatar.valueOrNull) {
                  final a? => Semantics(
                      label: 'Son avatar',
                      image: true,
                      child: VisageAvatar(
                        avatar: a,
                        hauteur: _cote(context),
                        gardien: gardien,
                      ),
                    ),
                  null => null,
                },
              ),
            ],
            if (badge case final b?) ...[
              const SizedBox(width: 10),
              // Dessiné en grand puis réduit : son texte reste net.
              SizedBox(
                width: 58,
                child: FittedBox(
                  child: BadgeEmblem(
                    emoji: b.emoji,
                    imageUrl: b.imageUrl,
                    color: b.color,
                    baremeLabel: b.valueLabel,
                    descriptor: b.descriptor,
                    showStar: b.hasStar,
                    starCount: b.stars,
                    size: 116,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

typedef _ChiffreNuit = ({
  PlayerStat stat,
  String valeur,
  int? rang,

  /// Ce qui remplace le rang.
  String? note,
  VoidCallback? ouvre,
});

/// Six chiffres, trois par ligne. Toucher en ouvre le classement.
class _ChiffresNuit extends StatelessWidget {
  const _ChiffresNuit(this.chiffres);

  final List<_ChiffreNuit> chiffres;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (var i = 0; i < chiffres.length; i += 3) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (j, c) in chiffres.skip(i).take(3).indexed) ...[
                  if (j > 0) const SizedBox(width: 8),
                  Expanded(child: _tuile(context, c, chiffres.skip(i).take(3))),
                ],
              ],
            ),
          ],
        ],
      );

  static String _dit(_ChiffreNuit c) =>
      c.note ??
      (c.rang == null ? 'Pas classé' : '${_ordinal(c.rang!)} du club');

  static final _nom = NuitTexte.petit.copyWith(height: 18 / 15);

  Widget _tuile(
    BuildContext context,
    _ChiffreNuit c,
    Iterable<_ChiffreNuit> rangee,
  ) =>
      LayoutBuilder(
        builder: (context, place) {
          final largeur = place.maxWidth - 8;
          final m = CalendarMesuresNuit(
            largeur: largeur,
            echelle: MediaQuery.textScalerOf(context),
          );
          // Toutes les cases d'une rangée ont la même hauteur.
          double haut(String Function(_ChiffreNuit) t) => rangee
              .map((x) => _hauteur(m, t(x), largeur))
              .reduce(math.max)
              .ceilToDouble();
          final noms = math.max(36.0, haut((x) => x.stat.fullLabel));
          final rangs = haut(_dit);
          final podium = c.rang != null && c.rang! <= 3 && c.note == null;
          final h = Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            decoration: BoxDecoration(
              color: NuitCouleurs.sol,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    c.valeur,
                    style: NuitTexte.grand.enFort.copyWith(height: 29 / 24),
                  ),
                ),
                SizedBox(
                  height: noms,
                  child: Center(child: _mot(c.stat.fullLabel, _nom)),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  height: rangs,
                  child: _mot(
                    _dit(c),
                    podium
                        ? _nom.enDemi.copyWith(
                            color: switch (c.rang) {
                              1 => orNuit,
                              2 => _argentNuit,
                              _ => _bronzeNuit,
                            },
                          )
                        : _nom.enGris,
                  ),
                ),
              ],
            ),
          );
          return MergeSemantics(
            child: c.ouvre == null
                ? h
                : Semantics(
                    button: true,
                    hint: 'Voir le classement',
                    child: NuitAppui(onTap: c.ouvre, echelle: .95, child: h),
                  ),
          );
        },
      );

  Widget _mot(String t, TextStyle style) => WordSafeText(
        t,
        textAlign: TextAlign.center,
        minScale: .4,
        style: style,
      );

  double _hauteur(CalendarMesuresNuit m, String t, double largeur) {
    final mot = m.motDe(t, _nom.enDemi);
    // Un mot trop long rétrécit : la hauteur d'avant suffit alors toujours.
    return m.hauteurDe(t, _nom.enDemi, math.max(mot * 1.03, largeur));
  }
}

class _BilanNuit extends StatelessWidget {
  const _BilanNuit({
    required this.victoires,
    required this.nuls,
    required this.defaites,
    required this.forme,
  });

  final int victoires;
  final int nuls;
  final int defaites;
  final List<PlayerMatchLine> forme;

  @override
  Widget build(BuildContext context) {
    final parts = [
      (victoires, 'victoire', NuitCouleurs.gagne),
      (nuls, 'nul', NuitCouleurs.nul),
      (defaites, 'défaite', NuitCouleurs.perdu),
    ];
    final pleines = [
      for (final p in parts)
        if (p.$1 > 0) p,
    ];
    return NuitBulle(
      titre: 'Bilan',
      interieur: NuitBulle.dans,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pleines.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 12,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, p) in pleines.indexed) ...[
                      if (i > 0) const SizedBox(width: 3),
                      Expanded(flex: p.$1, child: ColoredBox(color: p.$3)),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              for (final (n, mot, couleur) in parts)
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$n',
                        style: NuitTexte.texte.enFort.copyWith(color: couleur),
                      ),
                      TextSpan(text: ' $mot${n > 1 ? 's' : ''}'),
                    ],
                  ),
                  style: NuitTexte.petit,
                ),
            ],
          ),
          if (forme.isNotEmpty) ...[
            Container(
              height: 1,
              margin: const EdgeInsets.only(top: 14, bottom: 12),
              color: const Color(0x21FFFFFF),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    forme.length == 1
                        ? 'Son dernier match'
                        : 'Ses ${forme.length} derniers matchs, '
                            'le plus récent à droite',
                    style: NuitTexte.petit.enGris.copyWith(height: 18 / 15),
                  ),
                ),
                for (final m in forme) ...[
                  const SizedBox(width: 6),
                  _LettreNuit(m.result),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _LettreNuit extends StatelessWidget {
  const _LettreNuit(this.resultat);

  final String resultat;

  @override
  Widget build(BuildContext context) => Semantics(
        label: _motDe(resultat),
        excludeSemantics: true,
        child: Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _couleurDe(resultat),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            resultat,
            textScaler: TextScaler.noScaling,
            style: NuitTexte.texte.enDemi.copyWith(color: NuitCouleurs.sol),
          ),
        ),
      );
}

/// Une barre par saison, pour le chiffre choisi au-dessus.
class _EvolutionNuit extends StatelessWidget {
  const _EvolutionNuit({
    required this.saisons,
    required this.stat,
    required this.surStat,
  });

  final List<PlayerSeasonStats> saisons;
  final PlayerStat stat;
  final ValueChanged<PlayerStat> surStat;

  @override
  Widget build(BuildContext context) => NuitBulle(
        titre: 'Évolution',
        interieur: NuitBulle.dans,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _rangee(_evolutionStats.take(3)),
            const SizedBox(height: 8),
            _rangee(_evolutionStats.skip(3)),
            const SizedBox(height: 16),
            _SeasonBars(seasons: saisons, stat: stat),
          ],
        ),
      );

  Widget _rangee(Iterable<({PlayerStat stat, String label})> choix) => Row(
        children: [
          for (final (i, c) in choix.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: NuitTuile(
                haut: 46,
                choisi: c.stat == stat,
                onTap: () => surStat(c.stat),
                child: WordSafeText(
                  c.stat.fullLabel,
                  textAlign: TextAlign.center,
                  minScale: .4,
                  style: c.stat == stat
                      ? NuitTexte.texte.copyWith(color: Colors.white)
                      : NuitTexte.texte,
                ),
              ),
            ),
          ],
        ],
      );
}

class _BarresNuit extends StatelessWidget {
  const _BarresNuit(this.barres);

  final List<({PlayerSeasonStats saison, String dit, double part, bool top})>
      barres;

  static const _haut = 110.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final m = CalendarMesuresNuit(
            largeur: c.maxWidth,
            echelle: MediaQuery.textScalerOf(context),
          );
          final mini = m.largeurDe('2026-2027', NuitTexte.petit) + 8;
          final tient = mini * barres.length <= c.maxWidth;
          final rangee = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, b) in barres.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                if (tient)
                  Expanded(child: _barre(context, b))
                else
                  SizedBox(width: mini, child: _barre(context, b)),
              ],
            ],
          );
          return tient
              ? rangee
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: rangee,
                );
        },
      );

  Widget _barre(
    BuildContext context,
    ({PlayerSeasonStats saison, String dit, double part, bool top}) b,
  ) {
    final couleur = b.top ? orNuit : null;
    return MergeSemantics(
      child: Column(
        children: [
          Text(
            b.dit,
            style: (b.top ? NuitTexte.texte.enFort : NuitTexte.texte.enDemi)
                .copyWith(color: couleur, height: 24 / 18),
          ),
          Container(
            height: _haut,
            width: double.infinity,
            alignment: Alignment.bottomCenter,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0x4DFFFFFF))),
            ),
            child: AnimatedContainer(
              duration: NuitMouvement.dureeDe(
                context,
                const Duration(milliseconds: 450),
              ),
              curve: NuitMouvement.doux,
              width: 34,
              height: b.part * (_haut - 1),
              decoration: BoxDecoration(
                color: couleur ?? NuitCouleurs.gris,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(8)),
              ),
            ),
          ),
          Text(
            b.saison.seasonName,
            textAlign: TextAlign.center,
            style: NuitTexte.petit,
          ),
          if (b.saison.isCurrent)
            Text(
              'en cours',
              textAlign: TextAlign.center,
              style: NuitTexte.petit.enGris,
            ),
        ],
      ),
    );
  }
}

class _MatchNuit extends StatelessWidget {
  const _MatchNuit(this.m);

  final PlayerMatchLine m;

  @override
  Widget build(BuildContext context) {
    final type = switch (m.matchType) {
      'championnat' => 'Championnat',
      'amical' => 'Amical',
      'entre_nous' => 'Entre nous',
      _ => null,
    };
    final lieu = m.isHome ? 'domicile' : 'extérieur';
    String combien(int n, String mot) => '$n $mot${n > 1 ? 's' : ''}';
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () => context.push('/matches/${m.matchId}'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 9, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.opponentName, style: NuitTexte.texte.enDemi),
                      Text(
                        nuitJourDeMatch(m.date),
                        style: NuitTexte.petit.enGris,
                      ),
                      Text(
                        type == null
                            ? (m.isHome ? 'Domicile' : 'Extérieur')
                            : '$type, $lieu',
                        style: NuitTexte.petit.enGris,
                      ),
                      if (m.goals > 0 || m.assists > 0 || m.isManOfTheMatch)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Wrap(
                            spacing: 14,
                            runSpacing: 4,
                            children: [
                              if (m.goals > 0)
                                _fait(
                                  const DessinNuit.ballon(),
                                  combien(m.goals, 'but'),
                                ),
                              if (m.assists > 0)
                                _fait(
                                  const DessinNuit.chaussure(),
                                  '${combien(m.assists, 'passe')} '
                                  '${m.assists > 1 ? 'décisives' : 'décisive'}',
                                ),
                              if (m.isManOfTheMatch)
                                _fait(
                                  const Couronne(hauteur: 14),
                                  'Homme du match',
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 62,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      m.scoreLabel.replaceFirst('-', ' – '),
                      // La couleur dit le résultat ; à l'oral, il faut le mot.
                      semanticsLabel: '${m.scoreLabel}, ${_motDe(m.result)}',
                      style: NuitTexte.grand.enFort.copyWith(
                        color: _couleurDe(m.result),
                        height: 28 / 24,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fait(Widget dessin, String mot) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          dessin,
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              mot,
              style: NuitTexte.petit.copyWith(height: 20 / 15),
            ),
          ),
        ],
      );
}
