import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/features/match_live/domain/match_live_add_player_options.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> showMatchLiveAddPlayerSheet(
  BuildContext context,
  WidgetRef ref, {
  required String matchId,
}) async {
  Widget sheet(BuildContext _) => _MatchLiveAddPlayerSheet(matchId: matchId);
  final addedCount = await nuitFeuilleLongue<int>(
    context,
    titre: 'Ajouter un joueur',
    texte: 'Tout joueur ajouté ici arrive directement sur le banc.',
    contenu: sheet,
  );

  if (addedCount == null || addedCount < 1 || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        addedCount == 1
            ? 'Joueur ajouté directement sur le banc.'
            : '$addedCount joueurs ajoutés directement sur le banc.',
      ),
    ),
  );
}

class _MatchLiveAddPlayerSheet extends ConsumerStatefulWidget {
  const _MatchLiveAddPlayerSheet({required this.matchId});

  final String matchId;

  @override
  ConsumerState<_MatchLiveAddPlayerSheet> createState() =>
      _MatchLiveAddPlayerSheetState();
}

class _MatchLiveAddPlayerSheetState
    extends ConsumerState<_MatchLiveAddPlayerSheet> {
  late Future<MatchLiveAddPlayerOptions> _optionsFuture;
  final Set<String> _selectedRosterIds = {};
  final Set<String> _selectedGuestIds = {};
  final TextEditingController _guestFirstName = TextEditingController();
  final TextEditingController _guestLastName = TextEditingController();

  int _tab = 0;
  bool _guestIsGoalkeeper = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  void _loadOptions() {
    _optionsFuture = ref
        .read(matchLiveStateProvider(widget.matchId).notifier)
        .fetchAddPlayerOptions();
  }

  @override
  void dispose() {
    _guestFirstName.dispose();
    _guestLastName.dispose();
    super.dispose();
  }

  void _select(Set<String> ids, String id, bool selected) => setState(() {
        selected ? ids.add(id) : ids.remove(id);
      });

  Widget _nuit(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),
          NuitOnglets<int>(
            dedans: true,
            choix: const [(0, 'Effectif'), (1, 'Invité')],
            valeur: _tab,
            onChange: _busy ? null : (v) => setState(() => _tab = v),
          ),
          FutureBuilder<MatchLiveAddPlayerOptions>(
            future: _optionsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: NuitAttend(taille: 30)),
                );
              }
              if (snapshot.hasError || snapshot.data == null) {
                return Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Text(
                        humanizeError(snapshot.error),
                        style: NuitTexte.texte,
                      ),
                      NuitBouton.noir(
                        'Réessayer',
                        onTap: () => setState(_loadOptions),
                      ),
                    ],
                  ),
                );
              }
              return _tab == 0
                  ? _rosterNuit(snapshot.data!.roster)
                  : _guestNuit(snapshot.data!.guests);
            },
          ),
          const SizedBox(height: 20),
          SousLeMot(
            ecart: 10,
            child:
                NuitBouton.rouge(_submitLabel, occupe: _busy, onTap: _submit),
          ),
        ],
      );

  Widget _rosterNuit(List<MatchLiveAddPlayerOption> options) => options.isEmpty
      ? Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Tous les joueurs disponibles sont déjà dans la composition.',
            style: NuitTexte.texte.enGris,
          ),
        )
      : Column(
          children: [
            for (final option in options)
              if (option.seasonPlayerId case final id?)
                _cocheNuit(option, _selectedRosterIds, id),
          ],
        );

  Widget _guestNuit(List<MatchLiveAddPlayerOption> options) {
    final style = NuitTexte.petit.enGris.copyWith(height: 21 / 15);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        if (options.isNotEmpty) ...[
          Text('Invités déjà connus', style: style),
          for (final option in options)
            if (option.guestPlayerId case final id?)
              _cocheNuit(option, _selectedGuestIds, id),
          const SizedBox(height: 14),
          Text('Nouvel invité', style: style),
        ],
        NuitChamp(
          nom: 'Prénom',
          leger: true,
          controleur: _guestFirstName,
          actif: !_busy,
          max: 80,
          majuscules: TextCapitalization.words,
          surChange: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        NuitChamp(
          nom: 'Nom (optionnel)',
          leger: true,
          controleur: _guestLastName,
          actif: !_busy,
          max: 80,
          majuscules: TextCapitalization.words,
        ),
        const SizedBox(height: 8),
        NuitInterrupteur(
          texte: 'Gardien',
          valeur: _guestIsGoalkeeper,
          occupe: _busy,
          onChange: (value) => setState(() => _guestIsGoalkeeper = value),
        ),
      ],
    );
  }

  Widget _cocheNuit(
    MatchLiveAddPlayerOption option,
    Set<String> ids,
    String id,
  ) =>
      NuitCoche(
        texte: option.displayName,
        dit: option.isGoalkeeper ? 'Gardien' : null,
        valeur: ids.contains(id),
        onChange: _busy ? null : (value) => _select(ids, id, value),
      );

  @override
  Widget build(BuildContext context) {
    return _nuit(context);
  }

  int get _selectionCount {
    if (_tab == 0) return _selectedRosterIds.length;
    return _selectedGuestIds.length +
        (_guestFirstName.text.trim().isEmpty ? 0 : 1);
  }

  String get _submitLabel {
    final count = _selectionCount;
    if (count == 0) return 'Ajouter au banc';
    return count == 1 ? 'Ajouter au banc' : 'Ajouter $count joueurs au banc';
  }

  Future<void> _submit() async {
    final options = await _optionsFuture;
    final requests = <MatchLiveAddPlayerRequest>[];

    if (_tab == 0) {
      for (final option in options.roster) {
        final id = option.seasonPlayerId;
        if (id != null && _selectedRosterIds.contains(id)) {
          requests.add(MatchLiveAddPlayerRequest.roster(id));
        }
      }
    } else {
      for (final option in options.guests) {
        final id = option.guestPlayerId;
        if (id != null && _selectedGuestIds.contains(id)) {
          requests.add(MatchLiveAddPlayerRequest.guest(id));
        }
      }
      final firstName = _guestFirstName.text.trim();
      if (firstName.isNotEmpty) {
        requests.add(
          MatchLiveAddPlayerRequest.newGuest(
            firstName: firstName,
            lastName: _guestLastName.text,
            isGoalkeeper: _guestIsGoalkeeper,
          ),
        );
      }
    }

    if (requests.isEmpty) {
      _dit(
        _tab == 0
            ? 'Sélectionne au moins un joueur de l’effectif.'
            : 'Sélectionne un invité ou renseigne son prénom.',
      );
      return;
    }

    setState(() {
      _busy = true;
    });
    try {
      await ref
          .read(matchLiveStateProvider(widget.matchId).notifier)
          .addPlayers(requests);
      if (mounted) closeWindow(context, requests.length);
    } catch (error) {
      if (mounted) {
        setState(() => _busy = false);
        _dit(humanizeError(error));
      }
    }
  }

  void _dit(String message) {
    return nuitMot(context, message);
  }
}
