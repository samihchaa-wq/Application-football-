part of 'merged_matches_view.dart';

/// Les rendez-vous d'un mois, dans une phase (« Terminés », « À venir »).
class _MoisNuit {
  _MoisNuit(this.genre, this.date, this.saison);

  final _FeedSectionKind genre;
  final DateTime date;

  /// La saison, quand elle commence ici.
  final String? saison;
  final entrees = <_FeedEntry>[];

  bool contient(_FeedEntry e) {
    final d = e.date.toClub();
    return _feedSectionKind(e.kind) == genre &&
        d.year == date.year &&
        d.month == date.month;
  }

  String get titre => '${AppFormats.monthLong(date)} ${date.year}';
}

List<_MoisNuit> _parMois(List<_FeedEntry> entrees) {
  final mois = <_MoisNuit>[];
  String? saison;
  for (final e in entrees) {
    if (mois.isEmpty || !mois.last.contient(e)) {
      final s = _seasonNameFor(e.date.toClub());
      mois.add(
        _MoisNuit(
          _feedSectionKind(e.kind),
          e.date.toClub(),
          s == saison ? null : s,
        ),
      );
      saison = s;
    }
    mois.last.entrees.add(e);
  }
  return mois;
}

/// Un rendez-vous passé, sans l'afficher : le calendrier en lit la hauteur.
CalendarCarteNuit _carteNuit(
  BuildContext context,
  _FeedEntry entry,
  bool isAdmin,
) =>
    switch (_buildEntryCard(entry, isAdmin)) {
      final MatchHistoryCard card => _carteJouee(context, card, isAdmin),
      final HistoricalMatchCard card => card.carte(context),
      final CalendarFeedEventCard card => card.carte(),
      final card => throw StateError('Rendez-vous non passé : $card'),
    };

CalendarCarteNuit _carteJouee(
  BuildContext context,
  MatchHistoryCard card,
  bool isAdmin,
) {
  final match = card.match;
  final own = match.ownScore;
  final adverse = match.opponentScore;
  return CalendarCarteNuit(
    ligne: card.row(context),
    genre: CalendarGenreNuit.duMatch(
      match.matchType,
      annule: match.isCancelled,
    ),
    type: match.isInternal ? '' : match.calendarTypeLabel,
    nousAGauche: match.isInternal || match.isHome,
    score:
        match.isCancelled || !match.isFinished || own == null || adverse == null
            ? null
            : (own, adverse),
    boutons: [if (card.adminActions != null) _crayon(match)],
  );
}

Widget _crayon(MatchModel match) => CalendarBoutonNuit(
      NuitIcones.crayon,
      dessous: AdminMatchOptionsButton(match: match),
    );

/// « Janvier 2027 », et « Terminés » ou « À venir » : reste en haut pendant
/// qu'on défile.
class _TeteMoisNuit extends SliverPersistentHeaderDelegate {
  _TeteMoisNuit(this.titre, this.phase, CalendarMesuresNuit m)
      : _deuxLignes = m.largeurDe(titre, _t) + 12 + m.largeurDe(phase, _p) >
            m.largeur - 2 * NuitMesures.marge,
        _titre = m.hauteurDe(titre, _t, double.infinity),
        _phase = m.hauteurDe(phase, _p, double.infinity);

  static final _t = NuitTexte.texte.enDemi.copyWith(height: 24 / 18);
  static final _p = NuitTexte.petit.enGris.copyWith(height: 24 / 15);

  final String titre;
  final String phase;
  final bool _deuxLignes;
  final double _titre;
  final double _phase;

  @override
  // Un point de plus : les deux textes sont posés sur la même ligne.
  double get minExtent => 15 + _titre + (_deuxLignes ? _phase : 0);

  @override
  double get maxExtent => minExtent;

  @override
  Widget build(BuildContext context, double cache, bool dessus) {
    final a = Semantics(header: true, child: Text(titre, style: _t));
    final b = Text(phase, style: _p);
    return Container(
      constraints: const BoxConstraints.expand(),
      color: NuitCouleurs.sol,
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 8),
      child: _deuxLignes
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [a, b],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [Expanded(child: a), b],
            ),
    );
  }

  @override
  bool shouldRebuild(covariant _TeteMoisNuit o) =>
      o.titre != titre || o.phase != phase || o.minExtent != minExtent;
}

class _SaisonNuit extends StatelessWidget {
  const _SaisonNuit(this.nom);

  final String nom;

  @override
  Widget build(BuildContext context) {
    const trait = Expanded(
      child: Divider(height: 1, color: Color(0x33FFFFFF)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        children: [
          trait,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'Saison $nom',
              style: NuitTexte.petit.enGris.copyWith(height: 21 / 15),
            ),
          ),
          trait,
        ],
      ),
    );
  }
}

extension on _MergedMatchesViewState {
  List<Widget> _moisNuit(
    BuildContext context, {
    required List<_FeedEntry> entrees,
    required String? focusKey,
    required bool isAdmin,
  }) {
    final m = _mesuresNuit!;
    // Avec la place, plusieurs rendez-vous par ligne, dans le même ordre.
    final colonnes = (m.largeur / 400).floor().clamp(1, 3);
    if (colonnes == 1) {
      _mesuresCarte = m;
    } else {
      final largeur =
          (m.largeur - NuitMesures.espace * (colonnes - 1)) / colonnes;
      if (_mesuresCarte?.largeur != largeur ||
          _mesuresCarte?.echelle != m.echelle) {
        _mesuresCarte =
            CalendarMesuresNuit(largeur: largeur, echelle: m.echelle);
      }
    }
    return [
      for (final (i, mois) in _parMois(entrees).indexed) ...[
        if (i > 0) const SliverToBoxAdapter(child: SizedBox(height: 8)),
        if (mois.saison != null)
          SliverToBoxAdapter(child: _SaisonNuit(mois.saison!)),
        SliverMainAxisGroup(
          slivers: [
            SliverPersistentHeader(
              pinned: true,
              delegate: _TeteMoisNuit(
                mois.titre,
                _FeedSection.titleOf(mois.genre, isAdmin: isAdmin),
                m,
              ),
            ),
            _cartesNuit(
              context,
              mois,
              focusKey,
              isAdmin,
              _mesuresCarte!,
              colonnes,
            ),
          ],
        ),
      ],
    ];
  }

  Widget _cartesNuit(
    BuildContext context,
    _MoisNuit mois,
    String? focusKey,
    bool isAdmin,
    CalendarMesuresNuit m,
    int colonnes,
  ) {
    const ecart = NuitMesures.espace;
    final entrees = mois.entrees;
    // La hauteur d'un rendez-vous passé est connue d'avance : le calendrier va
    // droit au bon match sans construire les centaines d'anciens au-dessus.
    final hauteurs = mois.genre == _FeedSectionKind.finished
        ? [
            for (var i = 0; i < entrees.length; i += colonnes)
              ecart +
                  entrees
                      .skip(i)
                      .take(colonnes)
                      .map((e) => _carteNuit(context, e, isAdmin).hauteur(m))
                      .reduce(math.max),
          ]
        : null;
    final rang = entrees.indexWhere((e) => _entryKey(e) == focusKey);
    final vise = rang < 0 ? -1 : rang ~/ colonnes;
    if (vise >= 0) {
      _focusOffsetInList = 0;
      for (var i = 0; i < vise; i += 1) {
        _focusOffsetInList += hauteurs?[i] ?? _upcomingCardHeight;
      }
    }

    Widget dessin(BuildContext context, _FeedEntry e) =>
        switch (_buildEntryCard(e, isAdmin)) {
          final MatchHistoryCard c => _carteJouee(context, c, isAdmin),
          final c => c,
        };

    Widget ligne(BuildContext context, int i) {
      final debut = i * colonnes;
      return Padding(
        key: i == vise ? _focusMatchKey : null,
        padding: const EdgeInsets.only(bottom: ecart),
        child: hauteurs == null || _revealed
            ? colonnes == 1
                ? dessin(context, entrees[i])
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: ecart,
                    children: [
                      for (var j = debut; j < debut + colonnes; j++)
                        Expanded(
                          child: j < entrees.length
                              ? dessin(context, entrees[j])
                              : const SizedBox.shrink(),
                        ),
                    ],
                  )
            : null,
      );
    }

    return SliverPadding(
      key: vise >= 0 ? _focusListKey : null,
      padding: const EdgeInsets.symmetric(horizontal: ecart),
      sliver: hauteurs == null
          ? SliverList.builder(
              itemCount: (entrees.length / colonnes).ceil(),
              itemBuilder: ligne,
            )
          : SliverVariedExtentList(
              delegate: _KnownHeightsDelegate(ligne, hauteurs),
              itemExtentBuilder: (i, _) =>
                  i < hauteurs.length ? hauteurs[i] : null,
            ),
    );
  }
}
