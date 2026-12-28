part of 'pronos_hub_page.dart';

enum _LbCol { name, pronos, first, second, points }

class _LeaderboardCard extends ConsumerStatefulWidget {
  const _LeaderboardCard({
    required this.entries,
    this.previousSeason = false,
  });

  final bool previousSeason;
  final List<LeaderboardEntry> entries;

  /// Score affiché : les points de pronostic de match, affichés sur une base 100 (8,04 → 804).
  double points(LeaderboardEntry entry) => entry.matchPoints;

  @override
  ConsumerState<_LeaderboardCard> createState() => _LeaderboardCardState();
}

class _LeaderboardCardState extends ConsumerState<_LeaderboardCard> {
  _LbCol _sort = _LbCol.points;
  bool _desc = true;

  double _pronos(LeaderboardEntry e) => (e.matchPronos ?? 0).toDouble();
  double _first(LeaderboardEntry e) => e.matchBons.toDouble();
  double _second(LeaderboardEntry e) => e.matchExacts.toDouble();

  /// Valeur qui fait le classement dans la colonne actuellement triee. Le
  /// depart d'egalite du tri en est exclu, sinon aucune egalite ne serait
  /// jamais visible.
  double _sortedColumnValue(LeaderboardEntry e) => switch (_sort) {
        _LbCol.name => 0,
        _LbCol.pronos => _pronos(e),
        _LbCol.first => _first(e),
        _LbCol.second => _second(e),
        _LbCol.points => widget.points(e),
      };

  void _onSort(_LbCol col) {
    setState(() {
      if (_sort == col) {
        _desc = !_desc;
      } else {
        _sort = col;
        _desc = col != _LbCol.name;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.entries.isEmpty) {
      final title = widget.previousSeason
          ? 'Pas de pronostics la saison précédente'
          : 'Aucun point pour le moment';
      final message = widget.previousSeason
          ? 'Aucun match noté sur la saison précédente.'
          : 'Le classement se remplit dès les premiers matchs notés.';
      return NuitSeule(
        icone: NuitIcones.prono,
        titre: title,
        texte: message,
      );
    }

    final currentProfileId = ref.watch(
      authControllerProvider.select((state) => state.profile?.id),
    );
    final sorted = [...widget.entries]..sort((a, b) {
        int cmp;
        switch (_sort) {
          case _LbCol.name:
            cmp = compareNames(a.name, b.name);
          case _LbCol.pronos:
            cmp = _pronos(a).compareTo(_pronos(b));
          case _LbCol.first:
            cmp = _first(a).compareTo(_first(b));
          case _LbCol.second:
            cmp = _second(a).compareTo(_second(b));
          case _LbCol.points:
            cmp = widget.points(a).compareTo(widget.points(b));
        }
        // Départage : plus de points d'abord, puis nom.
        if (cmp == 0) cmp = widget.points(a).compareTo(widget.points(b));
        if (cmp == 0) {
          cmp = compareNames(b.name, a.name);
        }
        return _desc ? -cmp : cmp;
      });

    // Rang sportif sur la colonne triee : deux pronostiqueurs a egalite la
    // partagent. Trie par nom, la colonne n'est plus un classement mais une
    // simple position dans la liste, ou chaque ligne occupe une place propre.
    final ranks = _sort == _LbCol.name
        ? [for (var index = 0; index < sorted.length; index++) index + 1]
        : competitionRanks(sorted, _sortedColumnValue);

    return _ClassementNuit(
      tri: _sort,
      surTri: _onSort,
      lignes: [
        for (final (i, e) in sorted.indexed)
          (
            profileId: e.profileId,
            nom: capitalizePersonName(e.name),
            rang: ranks[i],
            moi: currentProfileId != null && e.profileId == currentProfileId,
            valeurs: {
              _LbCol.pronos: e.matchPronos?.toString() ?? '–',
              _LbCol.first: '${_first(e).round()}',
              _LbCol.second: '${_second(e).round()}',
              _LbCol.points: AppFormats.points(widget.points(e)),
            },
          ),
      ],
    );
  }
}
