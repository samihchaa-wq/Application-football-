import 'dart:async';
import 'dart:math' as math;

import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:flutter/rendering.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/sticky_header_table.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'admin_waitlist_nuit.dart';

/// Largeur minimale des deux colonnes de chiffres. Petit téléphone ou texte
/// agrandi : elles glissent sur le côté comme les statistiques, au lieu de
/// pousser le « + » hors de l'écran.
const _minScrollableWidth = 192.0;

class AdminWaitlistPage extends ConsumerStatefulWidget {
  const AdminWaitlistPage({super.key, this.editable = true});

  /// Faux pour l'écran accessible à tout joueur depuis Paramètres : la
  /// liste s'affiche alors en lecture seule, sans réordonner ni modifier
  /// le nombre de fois en liste d'attente.
  final bool editable;

  @override
  ConsumerState<AdminWaitlistPage> createState() => _AdminWaitlistPageState();
}

class _AdminWaitlistPageState extends ConsumerState<AdminWaitlistPage> {
  SportWaitlist? _waitlist;
  List<SportWaitlistEntry> _entries = const [];
  ({String seasonPlayerId, int delta, String requestId})? _pendingAdjustment;
  bool _adjustingCount = false;
  bool _adjustmentUncertain = false;
  String? _countError;
  int _loadRevision = 0;
  bool _loading = true;
  String? _error;
  bool _noOpenSeason = false;

  // Nouveau design : les touches se suivent sans attendre la réponse. Le
  // chiffre change tout de suite, chaque touche part à son tour, et la liste ne
  // se reclasse qu'une fois le doigt levé.
  final Map<String, int> _aEnvoyer = {};
  List<String>? _ordre;
  Timer? _reclasse;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _reclasse?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_adjustingCount) return;
    if (_pendingAdjustment != null) {
      await _submitCountAdjustment();
      return;
    }
    final revision = ++_loadRevision;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Club neuf, sans saison ouverte : la base n'a pas de liste à rendre.
      // On le dit plutôt que d'afficher une erreur « Réessayer ».
      ref.invalidate(openSeasonIdProvider);
      final seasonId =
          await ref.read(openSeasonIdProvider.future).then<String?>(
                (id) => id,
                onError: (Object _) => 'inconnu',
              );
      if (!mounted || revision != _loadRevision) return;
      if (seasonId == null) {
        setState(() {
          _noOpenSeason = true;
          _loading = false;
        });
        return;
      }
      _noOpenSeason = false;
      final repository = ref.read(sportWaitlistRepositoryProvider);
      final value = widget.editable
          ? await repository.fetchWaitlist()
          : await repository.fetchWaitlistReadOnly();
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _waitlist = value;
        _entries = List.of(value.entries);
        _loading = false;
      });
    } catch (error) {
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _error = humanizeError(error);
        _loading = false;
      });
    }
  }

  Future<void> _adjustWaitlistCount(SportWaitlistEntry entry, int delta) async {
    if (!widget.editable ||
        _loading ||
        _adjustingCount ||
        _pendingAdjustment != null ||
        (delta < 0 && entry.currentSeasonWaitlistCount == 0)) {
      return;
    }
    setState(() {
      _pendingAdjustment = (
        seasonPlayerId: entry.seasonPlayerId,
        delta: delta,
        requestId: newWaitlistCountRequestId(),
      );
      _adjustmentUncertain = false;
    });
    await _submitCountAdjustment();
  }

  Future<void> _submitCountAdjustment() async {
    final adjustment = _pendingAdjustment;
    if (adjustment == null || _adjustingCount) return;
    ++_loadRevision;
    setState(() {
      _adjustingCount = true;
      _countError = null;
    });
    try {
      final value = await ref
          .read(sportWaitlistRepositoryProvider)
          .adjustWaitlistManualCount(
            seasonPlayerId: adjustment.seasonPlayerId,
            delta: adjustment.delta,
            requestId: adjustment.requestId,
          )
          .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      setState(() {
        _waitlist = value;
        _entries = List.of(value.entries);
        _pendingAdjustment = null;
        _adjustmentUncertain = false;
      });
    } on PostgrestException catch (error) {
      _handleCountRejection(error);
    } on AuthException catch (error) {
      _handleCountRejection(error);
    } catch (_) {
      // Une réponse perdue peut cacher une écriture réussie. Le prochain
      // essai conserve exactement le même geste, jamais un second +1.
      if (!mounted) return;
      setState(() {
        _adjustmentUncertain = true;
        _countError = 'La modification n’est pas encore confirmée. '
            'Réessaie pour retrouver le classement à jour.';
      });
    } finally {
      if (mounted) setState(() => _adjustingCount = false);
    }
  }

  void _handleCountRejection(Object error) {
    if (!mounted) return;
    setState(() {
      if (_adjustmentUncertain) {
        // Un refus du nouvel essai ne prouve pas que le premier appel,
        // dont la réponse était perdue, n'a pas abouti entre-temps.
        _countError = 'La modification précédente reste à confirmer. '
            'Réessaie pour retrouver le classement à jour.';
      } else {
        _pendingAdjustment = null;
      }
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(humanizeError(error))));
  }

  StickyTableRow _tableRow(int index) {
    final entry = _entries[index];
    return StickyTableRow(
      pinned: _WaitlistPinnedRow(
        key: ValueKey('waitlist-row-${entry.seasonPlayerId}'),
        index: index,
        entry: entry,
      ),
      scrollable: _WaitlistScrollableRow(
        entry: entry,
        editable: widget.editable,
        adjustingCount: _adjustingCount || _pendingAdjustment != null,
        onIncrement: () => _adjustWaitlistCount(entry, 1),
        onDecrement: () => _adjustWaitlistCount(entry, -1),
      ),
    );
  }

  int _compte(SportWaitlistEntry e) =>
      e.currentSeasonWaitlistCount +
      (_aEnvoyer[e.seasonPlayerId] ?? 0) +
      (_pendingAdjustment?.seasonPlayerId == e.seasonPlayerId
          ? _pendingAdjustment!.delta
          : 0);

  void _touche(SportWaitlistEntry e, int delta) {
    if (!widget.editable || _loading || _countError != null) return;
    if (_compte(e) + delta < 0) return;
    setState(() {
      _ordre ??= [for (final x in _entries) x.seasonPlayerId];
      _aEnvoyer.update(
        e.seasonPlayerId,
        (v) => v + delta,
        ifAbsent: () => delta,
      );
    });
    _bientotReclasse();
    unawaited(_envoieTouches());
  }

  void _bientotReclasse() {
    _reclasse?.cancel();
    _reclasse = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      if (_adjustingCount) return _bientotReclasse();
      setState(() => _ordre = null);
    });
  }

  Future<void> _envoieTouches() async {
    while (mounted && !_adjustingCount && _pendingAdjustment == null) {
      _aEnvoyer.removeWhere((_, v) => v == 0);
      final suivant = _aEnvoyer.entries.firstOrNull;
      if (suivant == null) return;
      final delta = suivant.value.sign;
      final avant = _waitlist;
      _aEnvoyer[suivant.key] = suivant.value - delta;
      _pendingAdjustment = (
        seasonPlayerId: suivant.key,
        delta: delta,
        requestId: newWaitlistCountRequestId(),
      );
      _adjustmentUncertain = false;
      await _submitCountAdjustment();
      // Refusée ou sans réponse : les touches suivantes ne partent pas.
      if (mounted && identical(avant, _waitlist)) {
        setState(_aEnvoyer.clear);
        return;
      }
    }
  }

  Widget _nuit() {
    final waitlist = _waitlist;
    final seule = _loading && _entries.isEmpty
        ? const PfDelayedReveal(child: NuitSeule.attend())
        : _noOpenSeason
            ? const NuitSeule(
                key: Key('waitlist-no-season'),
                ton: NuitTon.clair,
                icone: NuitIcones.calendarMonth,
                titre: 'Aucune saison ouverte',
                texte: 'La liste d’attente apparaîtra dès qu’une saison sera '
                    'ouverte.',
              )
            : _error != null
                ? NuitPanne(texte: _error!, surReessaie: _load)
                : waitlist == null || _entries.isEmpty
                    ? NuitSeule(
                        ton: NuitTon.clair,
                        icone: NuitIcones.groupe,
                        titre: 'Aucun joueur dans la saison',
                        texte: widget.editable
                            ? 'Ajoute des joueurs à l’effectif pour construire '
                                'l’ordre de la liste d’attente.'
                            : 'La liste apparaîtra dès que l’effectif sera '
                                'prêt.',
                      )
                    : null;
    if (seule != null) {
      return NuitPage(titre: 'Liste d’attente', centre: true, enfants: [seule]);
    }

    // Les photos viennent de l'effectif ; sans elles, une silhouette.
    final joueurs = {
      for (final p
          in ref.watch(rosterProvider(waitlist!.seasonId)).valueOrNull ??
              const <RosterPlayer>[])
        p.id: p,
    };
    final rang = {
      for (final (i, id) in (_ordre ?? const <String>[]).indexed) id: i,
    };
    final liste = [..._entries];
    if (_ordre != null) {
      liste.sort(
        (a, b) => (rang[a.seasonPlayerId] ?? rang.length)
            .compareTo(rang[b.seasonPlayerId] ?? rang.length),
      );
    }
    final coachs = waitlist.coaches.map((c) => c.name).join(', ');
    return NuitPage(
      titre: 'Liste d’attente',
      surTire: _load,
      enfants: [
        if (_countError != null)
          NuitAvis(
            texte: _countError!,
            dessous: NuitBouton.noir(
              'Réessayer',
              occupe: _adjustingCount,
              onTap: _submitCountAdjustment,
            ),
          ),
        Padding(
          key: const ValueKey('waitlist-mode-notice'),
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Text(
            [
              _regleDeLaListe(),
              if (coachs.isNotEmpty) 'Coach : $coachs.',
            ].join(' '),
            style: NuitTexte.texte.enGris,
          ),
        ),
        NuitBulle(
          key: const ValueKey('waitlist-table'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _EntetesNuit(),
              for (final (i, e) in liste.indexed)
                _Glisse(
                  key: ValueKey('waitlist-row-${e.seasonPlayerId}'),
                  child: _LigneAttenteNuit(
                    rang: i + 1,
                    entry: e,
                    joueur: joueurs[e.seasonPlayerId],
                    nombre: _compte(e),
                    surTouche: widget.editable ? (d) => _touche(e, d) : null,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
    return Scaffold(
      appBar: PfAppBar(title: const Text('Liste d’attente')),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) {
      return const Center(child: PfProgressIndicator());
    }
    if (_noOpenSeason) {
      return const Center(
        child: PfEmptyState(
          key: Key('waitlist-no-season'),
          icon: Icons.event_busy_outlined,
          title: 'Aucune saison ouverte',
          message: 'La liste d’attente apparaîtra dès qu’une saison sera '
              'ouverte.',
        ),
      );
    }
    if (_error != null) {
      return PfErrorRetry(message: _error!, onRetry: _load);
    }

    final waitlist = _waitlist;
    if (waitlist == null || _entries.isEmpty) {
      return const Center(
        child: PfEmptyState(
          icon: Icons.format_list_numbered_outlined,
          title: 'Aucun joueur dans la saison',
          message: 'Ajoute des joueurs à l’effectif pour construire l’ordre '
              'de la liste d’attente.',
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: [
          if (_countError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(child: Text(_countError!)),
                  TextButton(
                    onPressed: _adjustingCount ? null : _submitCountAdjustment,
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          if (waitlist.coaches.isNotEmpty)
            Padding(
              key: const ValueKey('waitlist-coach-line'),
              padding: const EdgeInsets.only(bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Coach : ${waitlist.coaches.map((c) => c.name).join(', ')}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ),
          Padding(
            key: const ValueKey('waitlist-mode-notice'),
            padding: const EdgeInsets.only(bottom: 12),
            // Une seule phrase : l'effet des +1 pour ce mode. Avant, le nom du
            // mode et une règle interne (« toujours comptabilisés au coup
            // d'envoi ») précédaient l'information utile.
            child: Text(
              ClubRules.waitlistMode == WaitlistMode.adminChoice
                  ? 'L’admin choisit les joueurs retenus.'
                  : ClubRules.waitlistPriorityEnabled
                      ? 'Les +1 influencent les convocations automatiques.'
                      : 'Les +1 n’influencent pas les convocations.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // La colonne « Joueur » prend la largeur du nom le plus long
                // (plafond fixé dans sticky_header_table.dart).
                final pinnedWidth = math.max(
                  pfTablePinnedWidthForNames(
                    context,
                    _entries.map((entry) => entry.displayName),
                    // Filet vertical : sans son pixel, le nom le plus long
                    // était toujours coupé.
                    trailingWidth: 1,
                  ),
                  88.0,
                );
                return StickyHeaderTableCard(
                  key: const ValueKey('waitlist-table'),
                  onRefresh: _load,
                  minWidth: math.max(
                    constraints.maxWidth,
                    pinnedWidth + _minScrollableWidth,
                  ),
                  pinnedWidth: pinnedWidth,
                  pinnedHeader: const _WaitlistPinnedHeader(),
                  scrollableHeader: const _WaitlistScrollableHeader(),
                  rows: [
                    for (var index = 0; index < _entries.length; index++)
                      _tableRow(index),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WaitlistPinnedHeader extends StatelessWidget {
  const _WaitlistPinnedHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Text(
        'Joueur',
        textAlign: TextAlign.center,
        style: pfTableHeaderTextStyle(context),
      ),
    );
  }
}

class _WaitlistScrollableHeader extends StatelessWidget {
  const _WaitlistScrollableHeader();

  @override
  Widget build(BuildContext context) {
    final borderColor = Theme.of(context).colorScheme.outlineVariant;
    final style = pfTableHeaderTextStyle(context).copyWith(height: 1.2);
    // Grand texte : une ligne de plus plutôt que des mots coupés en deux.
    final bigText = MediaQuery.textScalerOf(context).scale(1) > 1.25;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WaitlistHeaderCell(
          flex: 16,
          label: bigText
              ? 'Présences\nsaison\npassée'
              : 'Présences\nsaison passée',
          style: style,
          borderColor: borderColor,
        ),
        _WaitlistHeaderCell(
          flex: 18,
          label: bigText
              ? 'Fois en\nattente\ncette\nsaison'
              : 'Fois en attente\ncette saison',
          style: style,
          borderColor: borderColor,
          drawRightBorder: false,
        ),
      ],
    );
  }
}

class _WaitlistHeaderCell extends StatelessWidget {
  const _WaitlistHeaderCell({
    required this.flex,
    required this.label,
    required this.style,
    required this.borderColor,
    this.drawRightBorder = true,
  });

  final int flex;
  final String label;
  final TextStyle style;
  final Color borderColor;
  final bool drawRightBorder;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
        decoration: BoxDecoration(
          border: drawRightBorder
              ? Border(right: BorderSide(color: borderColor))
              : null,
        ),
        // Le mot le plus long rapetisse au besoin, il n'est jamais coupé.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, textAlign: TextAlign.center, style: style),
        ),
      ),
    );
  }
}

class _WaitlistPinnedRow extends StatelessWidget {
  const _WaitlistPinnedRow({
    super.key,
    required this.index,
    required this.entry,
  });

  final int index;
  final SportWaitlistEntry entry;

  @override
  Widget build(BuildContext context) {
    final borderColor = Theme.of(context).colorScheme.outlineVariant;
    return Container(
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: borderColor)),
      ),
      child: Padding(
        padding: pfTablePinnedRowPadding,
        child: Row(
          children: [
            PfTableRankCell(rank: index + 1),
            Expanded(
              child: Text(
                entry.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: pfTableCellTextStyle(
                  context,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WaitlistScrollableRow extends StatelessWidget {
  const _WaitlistScrollableRow({
    required this.entry,
    required this.editable,
    required this.adjustingCount,
    required this.onIncrement,
    required this.onDecrement,
  });

  final SportWaitlistEntry entry;
  final bool editable;
  final bool adjustingCount;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    final borderColor = Theme.of(context).colorScheme.outlineVariant;
    final total = entry.previousSeasonMatchCount;
    final attendance = entry.previousSeasonAttendanceCount;
    final previousSeasonPresence = total > 0 ? '$attendance' : 'Aucune donnée';
    final waitlistCount = entry.currentSeasonWaitlistCount;
    final valueStyle = pfTableCellTextStyle(context);

    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 16,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 17),
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: borderColor)),
            ),
            child: Text(
              previousSeasonPresence,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: valueStyle,
            ),
          ),
        ),
        Expanded(
          flex: 18,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: editable
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _CompactIconButton(
                          key: ValueKey(
                            'waitlist-decrement-${entry.seasonPlayerId}',
                          ),
                          icon: Icons.remove_circle_outlined,
                          onPressed: !adjustingCount && waitlistCount > 0
                              ? onDecrement
                              : null,
                        ),
                        SizedBox(
                          width: 26,
                          child: Text(
                            '$waitlistCount',
                            key: ValueKey(
                              'waitlist-count-${entry.seasonPlayerId}',
                            ),
                            textAlign: TextAlign.center,
                            style: valueStyle,
                          ),
                        ),
                        _CompactIconButton(
                          key: ValueKey(
                            'waitlist-increment-${entry.seasonPlayerId}',
                          ),
                          icon: Icons.add_circle_outlined,
                          onPressed: adjustingCount ? null : onIncrement,
                        ),
                      ],
                    ),
                  )
                : Text(
                    '$waitlistCount',
                    key: ValueKey('waitlist-count-${entry.seasonPlayerId}'),
                    textAlign: TextAlign.center,
                    style: valueStyle,
                  ),
          ),
        ),
      ],
    );

    return content;
  }
}

class _CompactIconButton extends StatelessWidget {
  const _CompactIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
  });

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 20),
      tooltip: icon == Icons.add_circle_outlined ? 'Ajouter' : 'Retirer',
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
    );
  }
}
