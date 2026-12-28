import 'dart:async';

import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
import 'package:flutter/rendering.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'admin_waitlist_nuit.dart';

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

  // Les touches se suivent sans attendre la réponse. Le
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
    return _nuit();
  }
}
