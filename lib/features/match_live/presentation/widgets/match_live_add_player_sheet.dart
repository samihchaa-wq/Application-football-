import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/match_live/domain/match_live_add_player_options.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> showMatchLiveAddPlayerSheet(
  BuildContext context,
  WidgetRef ref, {
  required String matchId,
}) async {
  Widget sheet(BuildContext _) => _MatchLiveAddPlayerSheet(matchId: matchId);
  final addedCount = NouveauDesign.actif
      ? await nuitFeuilleLibre<int>(context, contenu: sheet)
      : await showModalBottomSheet<int>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: sheet,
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
  String? _error;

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
        _error = null;
      });

  Widget _nuit(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text('Ajouter un joueur', style: NuitTexte.grand),
          ),
          const SizedBox(height: 8),
          Text(
            'Tout joueur ajouté ici arrive directement sur le banc.',
            style: NuitTexte.texte.enGris,
          ),
          const SizedBox(height: 14),
          NuitOnglets<int>(
            dedans: true,
            choix: const [(0, 'Effectif'), (1, 'Invité')],
            valeur: _tab,
            onChange: _busy
                ? null
                : (v) => setState(() {
                      _tab = v;
                      _error = null;
                    }),
          ),
          const SizedBox(height: 10),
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
                return Column(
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
                );
              }
              return _tab == 0
                  ? _rosterNuit(snapshot.data!.roster)
                  : _guestNuit(snapshot.data!.guests);
            },
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: NuitTexte.texte.copyWith(color: NuitCouleurs.non),
                ),
              ),
            ),
          const SizedBox(height: 14),
          NuitDuo(
            NuitBouton.noir(
              'Annuler',
              onTap: _busy ? null : () => Navigator.of(context).pop(),
            ),
            NuitBouton.rouge(_submitLabel, occupe: _busy, onTap: _submit),
          ),
        ],
      );

  Widget _rosterNuit(List<MatchLiveAddPlayerOption> options) => options.isEmpty
      ? Text(
          'Tous les joueurs disponibles sont déjà dans la composition.',
          style: NuitTexte.texte.enGris,
        )
      : Column(
          children: [
            for (final option in options)
              if (option.seasonPlayerId case final id?)
                _cocheNuit(option, _selectedRosterIds, id),
          ],
        );

  Widget _guestNuit(List<MatchLiveAddPlayerOption> options) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (options.isNotEmpty) ...[
            Text('Invités déjà connus', style: NuitTexte.petit.enGris),
            for (final option in options)
              if (option.guestPlayerId case final id?)
                _cocheNuit(option, _selectedGuestIds, id),
            const SizedBox(height: 14),
            Text('Nouvel invité', style: NuitTexte.petit.enGris),
            const SizedBox(height: 8),
          ],
          NuitChamp(
            nom: 'Prénom',
            controleur: _guestFirstName,
            actif: !_busy,
            max: 80,
            majuscules: TextCapitalization.words,
            surChange: (_) => setState(() => _error = null),
          ),
          const SizedBox(height: 12),
          NuitChamp(
            nom: 'Nom (optionnel)',
            controleur: _guestLastName,
            actif: !_busy,
            max: 80,
            majuscules: TextCapitalization.words,
          ),
          const SizedBox(height: 8),
          NuitInterrupteur(
            texte: 'Gardien',
            valeur: _guestIsGoalkeeper,
            onChange: _busy
                ? null
                : (value) => setState(() {
                      _guestIsGoalkeeper = value;
                      _error = null;
                    }),
          ),
        ],
      );

  Widget _cocheNuit(
    MatchLiveAddPlayerOption option,
    Set<String> ids,
    String id,
  ) =>
      NuitCoche(
        texte: option.displayName,
        dit: option.isGoalkeeper ? 'Gardien' : null,
        avant: _PlayerAvatar(option: option),
        valeur: ids.contains(id),
        onChange: _busy ? null : (value) => _select(ids, id, value),
      );

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit(context);
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .82,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Ajouter un joueur',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_outlined),
                ),
              ],
            ),
            Text(
              'Tout joueur ajouté ici arrive directement sur le banc.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment<int>(
                  value: 0,
                  label: Text('Effectif'),
                  icon: Icon(Icons.groups_2_outlined),
                ),
                ButtonSegment<int>(
                  value: 1,
                  label: Text('Invité'),
                  icon: Icon(Icons.person_add_alt_1_outlined),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: _busy
                  ? null
                  : (values) => setState(() {
                        _tab = values.first;
                        _error = null;
                      }),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: FutureBuilder<MatchLiveAddPlayerOptions>(
                future: _optionsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: PfLoader.inline(
                          message: 'Chargement des joueurs…',
                        ),
                      ),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return _LoadError(
                      message: humanizeError(snapshot.error),
                      onRetry: () => setState(_loadOptions),
                    );
                  }

                  final options = snapshot.data!;
                  return SingleChildScrollView(
                    child: _tab == 0
                        ? _RosterPicker(
                            options: options.roster,
                            selectedIds: _selectedRosterIds,
                            busy: _busy,
                            onChanged: (id, selected) =>
                                _select(_selectedRosterIds, id, selected),
                          )
                        : _GuestPicker(
                            options: options.guests,
                            selectedIds: _selectedGuestIds,
                            busy: _busy,
                            firstNameController: _guestFirstName,
                            lastNameController: _guestLastName,
                            isGoalkeeper: _guestIsGoalkeeper,
                            onExistingChanged: (id, selected) =>
                                _select(_selectedGuestIds, id, selected),
                            onNameChanged: () => setState(() => _error = null),
                            onGoalkeeperChanged: (value) => setState(() {
                              _guestIsGoalkeeper = value;
                              _error = null;
                            }),
                          ),
                  );
                },
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_submitLabel),
            ),
          ],
        ),
      ),
    );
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
      setState(() => _error = _tab == 0
          ? 'Sélectionne au moins un joueur de l’effectif.'
          : 'Sélectionne un invité ou renseigne son prénom.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(matchLiveStateProvider(widget.matchId).notifier)
          .addPlayers(requests);
      if (mounted) closeWindow(context, requests.length);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = humanizeError(error);
        });
      }
    }
  }
}

class _RosterPicker extends StatelessWidget {
  const _RosterPicker({
    required this.options,
    required this.selectedIds,
    required this.busy,
    required this.onChanged,
  });

  final List<MatchLiveAddPlayerOption> options;
  final Set<String> selectedIds;
  final bool busy;
  final void Function(String id, bool selected) onChanged;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return const _EmptyPicker(
        message: 'Tous les joueurs disponibles sont déjà dans la composition.',
      );
    }
    return Column(
      children: [
        for (final option in options)
          if (option.seasonPlayerId case final id?)
            _PlayerCheckboxTile(
              option: option,
              selected: selectedIds.contains(id),
              busy: busy,
              onChanged: (selected) => onChanged(id, selected),
            ),
      ],
    );
  }
}

class _GuestPicker extends StatelessWidget {
  const _GuestPicker({
    required this.options,
    required this.selectedIds,
    required this.busy,
    required this.firstNameController,
    required this.lastNameController,
    required this.isGoalkeeper,
    required this.onExistingChanged,
    required this.onNameChanged,
    required this.onGoalkeeperChanged,
  });

  final List<MatchLiveAddPlayerOption> options;
  final Set<String> selectedIds;
  final bool busy;
  final TextEditingController firstNameController;
  final TextEditingController lastNameController;
  final bool isGoalkeeper;
  final void Function(String id, bool selected) onExistingChanged;
  final VoidCallback onNameChanged;
  final ValueChanged<bool> onGoalkeeperChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (options.isNotEmpty) ...[
          Text(
            'Invités déjà connus',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 4),
          for (final option in options)
            if (option.guestPlayerId case final id?)
              _PlayerCheckboxTile(
                option: option,
                selected: selectedIds.contains(id),
                busy: busy,
                onChanged: (selected) => onExistingChanged(id, selected),
              ),
          const Divider(height: 24),
        ],
        Text(
          'Nouvel invité',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: firstNameController,
          enabled: !busy,
          textCapitalization: TextCapitalization.words,
          maxLength: 80,
          onChanged: (_) => onNameChanged(),
          decoration: const InputDecoration(
            labelText: 'Prénom',
            border: OutlineInputBorder(),
            counterText: '',
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: lastNameController,
          enabled: !busy,
          textCapitalization: TextCapitalization.words,
          maxLength: 80,
          onChanged: (_) => onNameChanged(),
          decoration: const InputDecoration(
            labelText: 'Nom (optionnel)',
            border: OutlineInputBorder(),
            counterText: '',
          ),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Gardien'),
          value: isGoalkeeper,
          onChanged: busy ? null : onGoalkeeperChanged,
        ),
      ],
    );
  }
}

class _PlayerCheckboxTile extends StatelessWidget {
  const _PlayerCheckboxTile({
    required this.option,
    required this.selected,
    required this.busy,
    required this.onChanged,
  });

  final MatchLiveAddPlayerOption option;
  final bool selected;
  final bool busy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      value: selected,
      onChanged: busy ? null : (value) => onChanged(value == true),
      secondary: _PlayerAvatar(option: option),
      title: Text(
        option.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: option.isGoalkeeper ? const Text('Gardien') : null,
    );
  }
}

class _PlayerAvatar extends StatelessWidget {
  const _PlayerAvatar({required this.option});

  final MatchLiveAddPlayerOption option;

  @override
  Widget build(BuildContext context) {
    // Le PlayerAvatar partagé resigne l'URL de stockage et retombe toujours
    // sur les initiales. L'ancien CircleAvatar local consommait l'URL brute
    // (morte, car le bucket est privé) et supprimait le repli dès qu'une URL
    // était présente : les joueurs avec photo affichaient un rond vide.
    return PlayerAvatar(
      photoUrl: option.photoUrl,
      name: option.displayName,
      lastName: option.lastInitial,
      isGoalkeeper: option.isGoalkeeper,
      size: 36,
    );
  }
}

class _EmptyPicker extends StatelessWidget {
  const _EmptyPicker({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Text(message, textAlign: TextAlign.center),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            child: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }
}
