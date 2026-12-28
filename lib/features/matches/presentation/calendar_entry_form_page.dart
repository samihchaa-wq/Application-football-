import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_bulles.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/core/widgets/dispose_with.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/features/matches/presentation/widgets/season_required_dialog.dart';
import 'package:petit_filet/core/widgets/pf_form_validation.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/club_events_repository.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/data/scheduled_match_creation_repository.dart';
import 'package:petit_filet/features/matches/domain/championship_round.dart';
import 'package:petit_filet/features/matches/domain/club_event.dart';
import 'package:petit_filet/features/matches/domain/convocation_launch.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/domain/match_meeting.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/convocation_launch_picker.dart';
import 'package:petit_filet/features/matches/presentation/widgets/jersey_option_tile.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_fields.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_section.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_meeting_time_picker.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_wheel_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/theme/pf_button_styles.dart';

enum _CalendarEntryKind { championnat, amical, internal, event }

String _normalizeOpponentSearch(String value) {
  var normalized = value.toLowerCase().trim();
  const replacements = <String, String>{
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ä': 'a',
    'ã': 'a',
    'å': 'a',
    'ç': 'c',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ñ': 'n',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'ö': 'o',
    'õ': 'o',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'œ': 'oe',
    'æ': 'ae',
  };
  for (final entry in replacements.entries) {
    normalized = normalized.replaceAll(entry.key, entry.value);
  }
  return normalized
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

int? _opponentMatchScore(String name, String query) {
  final normalizedName = _normalizeOpponentSearch(name);
  final normalizedQuery = _normalizeOpponentSearch(query);
  if (normalizedQuery.isEmpty) return 0;
  if (normalizedName == normalizedQuery) return 0;
  if (normalizedName.startsWith(normalizedQuery)) {
    return 10 + (normalizedName.length - normalizedQuery.length);
  }

  final words = normalizedName.split(' ');
  for (var index = 0; index < words.length; index++) {
    if (words[index].startsWith(normalizedQuery)) return 20 + index;
  }

  final containsAt = normalizedName.indexOf(normalizedQuery);
  if (containsAt >= 0) return 40 + containsAt;

  var queryIndex = 0;
  var gaps = 0;
  var previousMatch = -1;
  var nameIndex = 0;
  while (nameIndex < normalizedName.length &&
      queryIndex < normalizedQuery.length) {
    if (normalizedName[nameIndex] == normalizedQuery[queryIndex]) {
      if (previousMatch >= 0) gaps += nameIndex - previousMatch - 1;
      previousMatch = nameIndex;
      queryIndex += 1;
    }
    nameIndex += 1;
  }
  if (queryIndex == normalizedQuery.length) return 80 + gaps;
  return null;
}

class CalendarEntryFormPage extends ConsumerStatefulWidget {
  const CalendarEntryFormPage({super.key, this.event});

  final ClubEvent? event;

  @override
  ConsumerState<CalendarEntryFormPage> createState() =>
      _CalendarEntryFormPageState();
}

class _CalendarEntryFormPageState extends ConsumerState<CalendarEntryFormPage> {
  final _formKey = GlobalKey<FormState>();

  /// Après un premier envoi refusé, les erreurs disparaissent dès la saisie.
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;
  final _eventTitleController = TextEditingController();
  final _addressController = TextEditingController();
  final _squadSizeController = TextEditingController(text: '14');
  final _roundController = TextEditingController();

  late _CalendarEntryKind _kind;
  late DateTime _startsAt;
  late final DateTime _initialStartsAt;
  String _seasonId = '';
  String _opponentId = '';
  bool _isHome = true;
  bool _rememberAddressAsDefault = true;
  bool _saving = false;

  /// Champ de recherche de l'adversaire (créé par l'Autocomplete) : sert à
  /// repérer un nom tapé mais pas encore choisi.
  TextEditingController? _opponentTextController;
  bool _squadDefaultApplied = false;
  bool _championshipRoundDefaultApplied = false;
  int? _championshipRound;
  String? _clubHomeAddress;
  JerseyOption? _selectedJersey;
  bool _jerseyChosen = false;

  /// Nouveau design : le premier maillot du club tant que le coach n'en a pas
  /// choisi un autre, que le match soit à domicile ou non.
  JerseyOption? get _jersey => _jerseyChosen || !NouveauDesign.actif
      ? _selectedJersey
      : ClubKits.enabled.firstOrNull?.slot;
  double? _oddsWin;
  double? _oddsDraw;
  double? _oddsLoss;
  int _oddsRequestToken = 0;

  ConvocationLaunchMode _launchMode = ConvocationLaunchMode.automatic;
  DateTime? _customLaunchAt;
  DateTime? _meetingAt;

  bool get _isEvent => _kind == _CalendarEntryKind.event;
  bool get _isInternal => _kind == _CalendarEntryKind.internal;
  bool get _isNormalMatch => !_isEvent && !_isInternal;
  bool get _isChampionship => _kind == _CalendarEntryKind.championnat;
  String get _matchType =>
      _kind == _CalendarEntryKind.amical ? 'amical' : 'championnat';

  Iterable<int?> _championshipRoundsOfSeason(List<MatchModel> matches) {
    return matches
        .where(
          (match) =>
              match.seasonId == _seasonId && match.matchType == 'championnat',
        )
        .map((match) => match.championshipRound);
  }

  int _suggestedRound(List<MatchModel> matches) =>
      suggestedChampionshipRoundAfterLatest(
        matches
            .where(
              (match) =>
                  match.seasonId == _seasonId &&
                  match.matchType == 'championnat',
            )
            .map(
              (match) =>
                  (kickoffAt: match.kickoffAt, round: match.championshipRound),
            ),
      );

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    final tomorrow = ClubTime.now().add(const Duration(days: 1));
    _kind = event == null
        ? _CalendarEntryKind.championnat
        : _CalendarEntryKind.event;
    _startsAt = event?.startsAt ??
        ClubTime.wallClock(tomorrow.year, tomorrow.month, tomorrow.day, 21);
    _initialStartsAt = _startsAt;
    _seasonId = event?.seasonId ?? '';
    _eventTitleController.text = event?.title ?? '';
    _addressController.text = event?.location ?? '';

    Future.microtask(() async {
      final controller = ref.read(matchesControllerProvider.notifier);
      if (ref.read(matchesControllerProvider).seasons.isEmpty) {
        await controller.load(allSeasons: true);
      }
      if (!mounted) return;
      final home =
          await ref.read(matchesRepositoryProvider).fetchClubHomeAddress();
      if (!mounted) return;
      setState(() => _clubHomeAddress = home);
      if (widget.event == null && !_isEvent) _prefillAddress();
    });
  }

  @override
  void dispose() {
    _eventTitleController.dispose();
    _addressController.dispose();
    _squadSizeController.dispose();
    _roundController.dispose();
    super.dispose();
  }

  /// Vrai si la personne a déjà saisi quelque chose dans un nouvel ajout.
  /// Sert à ne pas perdre la saisie d'un retour arrière involontaire.
  bool get _hasUnsavedInput =>
      widget.event == null &&
      (_eventTitleController.text.trim().isNotEmpty ||
          _addressEditedByUser ||
          _opponentId.isNotEmpty ||
          (_opponentTextController?.text.trim().isNotEmpty ?? false) ||
          _startsAt != _initialStartsAt);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(matchesControllerProvider);
    final isAdmin = ref.watch(isAdminViewProvider);
    final sportsEnabled = ref.watch(sportsManagementEnabledProvider);
    final feature =
        ref.watch(featureFlagsControllerProvider).valueOrNull?.sportsManagement;
    final seasons = widget.event == null
        ? state.seasons
            .where((season) => season['status']?.toString() == 'open')
            .toList(growable: false)
        : state.seasons;
    final opponents = [
      ...dedupeOpponentsByName(state.opponents, keepId: _opponentId),
    ]..sort((a, b) => compareNames('${a['name']}', '${b['name']}'));

    if (_seasonId.isEmpty && seasons.isNotEmpty) {
      _seasonId = seasons.first['id'].toString();
    }
    if (sportsEnabled && !_squadDefaultApplied) {
      _squadDefaultApplied = true;
      _squadSizeController.text = (feature?.usualSquadSize ?? 14).toString();
    }
    final seasonRounds =
        _championshipRoundsOfSeason(state.matches).toList(growable: false);
    if (!_championshipRoundDefaultApplied &&
        _seasonId.isNotEmpty &&
        !state.isLoading) {
      _championshipRoundDefaultApplied = true;
      _championshipRound = _suggestedRound(state.matches);
      _roundController.text = _championshipRound.toString();
    }

    final busy = _saving || state.isLoading;
    if (NouveauDesign.actif) {
      return _nuit(
        seasons: seasons,
        opponents: opponents,
        seasonRounds: seasonRounds,
        sportsEnabled: sportsEnabled,
        canManage: isAdmin,
        busy: busy,
      );
    }

    return UnsavedChangesGuard(
      hasChanges: () => _hasUnsavedInput,
      saving: _saving,
      child: Scaffold(
        appBar: PfAppBar(
          title: Text(
            widget.event == null ? 'Nouvel événement' : 'Modifier l’événement',
          ),
          actions: [
            if (widget.event != null && isAdmin)
              IconButton(
                tooltip: 'Supprimer l’événement',
                onPressed: busy ? null : _confirmDeleteEvent,
                icon: const Icon(Icons.delete_outlined),
              ),
          ],
        ),
        body: Form(
          key: _formKey,
          autovalidateMode: _autovalidate,
          child: ListView(
            // Tout le formulaire reste construit : un champ sorti de l'écran
            // était détruit, son texte effacé et son contrôle sauté.
            scrollCacheExtent: const ScrollCacheExtent.pixels(5000),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
            children: [
              if (widget.event == null && _isEvent) ...[
                MatchFormSection(
                  title: 'Type',
                  children: [
                    _EntryKindPicker(
                      value: _kind,
                      enabled: !busy,
                      onChanged: _changeKind,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              if (_isEvent)
                ..._buildEventFields(busy: busy, seasons: seasons)
              else
                ..._buildMatchFields(
                  opponents: opponents,
                  seasonRounds: seasonRounds,
                  sportsEnabled: sportsEnabled,
                  canManage: isAdmin,
                  busy: busy,
                ),
              const SizedBox(height: 24),
              if (_saving) ...[
                const PfLinearProgressIndicator(),
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: isAdmin && !busy ? _submit : null,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (busy) ...[
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: PfProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8)
                  ],
                  Text(
                    _saving
                        ? 'Enregistrement…'
                        : widget.event == null
                            ? 'Ajouter'
                            : 'Enregistrer',
                  )
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Le même formulaire, les mêmes réglages, dans le nouveau design.
  Widget _nuit({
    required List<Map<String, dynamic>> seasons,
    required List<Map<String, dynamic>> opponents,
    required List<int?> seasonRounds,
    required bool sportsEnabled,
    required bool canManage,
    required bool busy,
  }) {
    final neuf = widget.event == null;
    final choixSaisons = [
      for (final s in seasons) ('${s['id']}', '${s['name']}'),
    ];
    final saison = choixSaisons.where((s) => s.$1 == _seasonId).firstOrNull;
    final adversaire = opponents
        .where((o) => '${o['id']}' == _opponentId)
        .map((o) => '${o['name']}')
        .firstOrNull;
    return UnsavedChangesGuard(
      hasChanges: () => _hasUnsavedInput,
      saving: _saving,
      confirm: nuitQuitte,
      child: Form(
        key: _formKey,
        autovalidateMode: _autovalidate,
        child: NuitPage(
          titre: neuf ? 'Nouvel événement' : 'Modifier l’événement',
          surRetour: () => Navigator.maybePop(context),
          bas: NuitBouton.rouge(
            _saving
                ? 'Enregistrement…'
                : !neuf
                    ? 'Enregistrer'
                    : _isEvent
                        ? 'Ajouter l’événement'
                        : 'Ajouter le match',
            occupe: busy,
            onTap: canManage ? _submit : null,
          ),
          enfants: [
            if (neuf)
              NuitBulleType<_CalendarEntryKind>(
                choix: const [
                  (_CalendarEntryKind.championnat, 'Championnat'),
                  (_CalendarEntryKind.amical, 'Amical'),
                  (_CalendarEntryKind.internal, 'Match entre nous'),
                  (_CalendarEntryKind.event, 'Événement'),
                ],
                valeur: _kind,
                onChange: busy ? null : _changeKind,
              ),
            if (_isEvent) ...[
              NuitBulle(
                titre: 'Événement',
                teinte: NuitTeinte.or,
                interieur: NuitBulle.dans,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!neuf) ...[
                      NuitChoix(
                        nom: 'Saison',
                        valeur: saison?.$2 ?? 'Sélectionne une saison',
                        onTap: busy || choixSaisons.isEmpty
                            ? null
                            : () async {
                                final choix = await nuitUnChoix<String>(
                                  context,
                                  titre: 'Saison',
                                  choix: choixSaisons,
                                  valeur: _seasonId,
                                );
                                if (mounted && choix != null) {
                                  setState(() => _seasonId = choix.$1);
                                }
                              },
                      ),
                      const SizedBox(height: 14),
                    ],
                    NuitChamp(
                      nom: 'Nom de l’événement',
                      controleur: _eventTitleController,
                      actif: !busy,
                      max: 120,
                      action: TextInputAction.next,
                      majuscules: TextCapitalization.sentences,
                      validateur: (v) => (v ?? '').trim().isEmpty
                          ? 'Écris le nom de l’événement.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    NuitAdresse(
                      nom: 'Lieu de rendez-vous',
                      controleur: _addressController,
                      actif: !busy,
                      validateur: (v) => (v ?? '').trim().isEmpty
                          ? 'Indique le lieu de rendez-vous.'
                          : null,
                    ),
                  ],
                ),
              ),
              ADroite(
                  child: NuitBulleQuand(
                teinte: NuitTeinte.or,
                debut: _startsAt,
                onDate: busy ? null : _pickDate,
                onHeure: busy ? null : _pickTime,
              )),
              if (!neuf && canManage)
                NuitBoutonPage(
                  'Supprimer l’événement',
                  onTap: busy ? null : _confirmDeleteEvent,
                ),
            ] else ...[
              if (_isNormalMatch)
                NuitBulleMatch(
                  adversaire: adversaire ?? '',
                  aAdversaire: () => _opponentId.isNotEmpty,
                  onAdversaire: busy
                      ? null
                      : () async {
                          final id =
                              await nuitAdversaire(context, ref, opponents);
                          if (id != null && mounted) await _selectOpponent(id);
                        },
                  domicile: _isHome,
                  onDomicile: busy ? null : _changeVenue,
                  maillot: _jersey,
                  onMaillot: busy
                      ? null
                      : (option) => setState(() {
                            _selectedJersey = option;
                            _jerseyChosen = true;
                          }),
                ),
              ADroite(
                  child: NuitBulleQuand(
                debut: _startsAt,
                onDate: busy ? null : _pickDate,
                onHeure: busy ? null : _pickTime,
                suite: [
                  MatchMeetingTimePicker(
                    kickoffAt: _startsAt,
                    customMeetingAt: _meetingAt,
                    enabled: !busy,
                    onChanged: (value) => setState(() => _meetingAt = value),
                  ),
                  if (_isChampionship)
                    NuitJournee(
                      journee: _championshipRound,
                      prises: seasonRounds,
                      onChange: busy
                          ? null
                          : (v) => setState(() => _championshipRound = v),
                    ),
                ],
              )),
              ADroite(
                  child: NuitBulle(
                titre: 'Convocations',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ConvocationLaunchPicker(
                      kickoffAt: _startsAt,
                      mode: _launchMode,
                      customAt: _customLaunchAt,
                      enabled: !busy,
                      onModeChanged: (mode) =>
                          setState(() => _launchMode = mode),
                      onCustomAtChanged: (value) =>
                          setState(() => _customLaunchAt = value),
                      opensPredictions: _isNormalMatch &&
                          ref.watch(
                            clubModuleEnabledProvider(ClubModule.predictions),
                          ),
                    ),
                    if (_isNormalMatch && sportsEnabled)
                      NuitLigneCompteur(
                        nom: 'Joueurs convoqués',
                        compteur: NuitCompteur(
                          nom: 'Joueurs convoqués',
                          valeur: int.tryParse(_squadSizeController.text),
                          min: 1,
                          max: 30,
                          onChange: busy
                              ? null
                              : (v) => setState(
                                    () => _squadSizeController.text = '$v',
                                  ),
                        ),
                      ),
                  ],
                ),
              )),
              MatchAddressFields(
                controller: _addressController,
                enabled: !busy,
                onEdited: () => _addressEditedByUser = true,
                onPickVenue: () => _pickVenue(canManage),
                showRemember: _isNormalMatch,
                isHome: _isHome,
                remember: _rememberAddressAsDefault,
                onRememberChanged: (value) =>
                    setState(() => _rememberAddressAsDefault = value),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildEventFields({
    required bool busy,
    required List<Map<String, dynamic>> seasons,
  }) {
    return [
      MatchFormSection(
        title: 'Événement',
        children: [
          // Seule la modification d'un événement permet de changer de
          // saison : à l'ajout, la saison ouverte est choisie d'office.
          if (widget.event != null) ...[
            DropdownButtonFormField<String>(
              initialValue: _seasonId.isEmpty ? null : _seasonId,
              decoration: const InputDecoration(labelText: 'Saison'),
              items: seasons
                  .map(
                    (season) => DropdownMenuItem<String>(
                      value: season['id'].toString(),
                      child: Text(season['name'].toString()),
                    ),
                  )
                  .toList(growable: false),
              onChanged: busy
                  ? null
                  : (value) => setState(() => _seasonId = value ?? ''),
              validator: (value) => value == null || value.isEmpty
                  ? 'Sélectionne une saison'
                  : null,
            ),
            const SizedBox(height: 14),
          ],
          TextFormField(
            controller: _eventTitleController,
            enabled: !busy,
            autofocus: widget.event == null,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Nom de l’événement'),
            validator: (raw) {
              final value = raw?.trim() ?? '';
              if (value.isEmpty) return 'Écris le nom de l’événement';
              if (value.length > 120) return '120 caractères maximum';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _addressController,
            enabled: !busy,
            textCapitalization: TextCapitalization.words,
            keyboardType: TextInputType.multiline,
            minLines: 1,
            maxLines: 3,
            maxLength: 300,
            buildCounter: (context,
                    {required currentLength, required isFocused, maxLength}) =>
                null,
            decoration: const InputDecoration(
              labelText: 'Lieu de rendez-vous',
            ),
            validator: (raw) {
              final value = raw?.trim() ?? '';
              if (value.isEmpty) return 'Indique le lieu de rendez-vous';
              if (value.length > 300) return '300 caractères maximum';
              return null;
            },
          ),
          const SizedBox(height: 12),
          _dateTimeRow(busy: busy),
        ],
      ),
    ];
  }

  Widget _dateTimeRow({required bool busy}) {
    return Row(
      children: [
        Expanded(
          child: MatchFormPickerTile(
            label: 'Date',
            value: _formatDate(_startsAt),
            icon: Icons.calendar_today_outlined,
            enabled: !busy,
            onTap: _pickDate,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: MatchFormPickerTile(
            label: 'Heure${ClubTime.suffix}',
            value: _formatTime(_startsAt),
            icon: Icons.schedule_outlined,
            enabled: !busy,
            onTap: _pickTime,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildMatchFields({
    required List<Map<String, dynamic>> opponents,
    required List<int?> seasonRounds,
    required bool sportsEnabled,
    required bool canManage,
    required bool busy,
  }) {
    var selectedOpponentName = '';
    if (_opponentId.isNotEmpty) {
      for (final opponent in opponents) {
        if (opponent['id'].toString() == _opponentId) {
          selectedOpponentName = opponent['name'].toString();
          break;
        }
      }
    }

    return [
      // Mêmes blocs, dans le même ordre que l'écran « Modifier » :
      // Type / adversaire / lieu / maillot, puis dates, puis adresse.
      MatchFormSection(
        title: 'Match',
        children: [
          _EntryKindPicker(
            value: _kind,
            enabled: !busy,
            onChanged: _changeKind,
          ),
          if (!_isInternal) ...[
            const SizedBox(height: 14),
            Builder(
              builder: (opponentSectionContext) => Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    flex: 4,
                    child: _buildOpponentSearch(
                      opponents: opponents,
                      selectedOpponentName: selectedOpponentName,
                      sectionContext: opponentSectionContext,
                      busy: busy,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MatchAddOpponentButton(
                      onPressed: busy ? null : _createOpponent,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_isNormalMatch) ...[
            const SizedBox(height: 14),
            const MatchFormLabel('Lieu'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: MatchChoiceButton(
                    label: 'Domicile',
                    selected: _isHome,
                    enabled: !busy,
                    onPressed: () => _changeVenue(true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MatchChoiceButton(
                    label: 'Extérieur',
                    selected: !_isHome,
                    enabled: !busy,
                    onPressed: () => _changeVenue(false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const MatchFormLabel('Maillot'),
            const SizedBox(height: 8),
            JerseyOptionPicker(
              selected: _selectedJersey,
              onChanged: busy
                  ? null
                  : (option) => setState(() => _selectedJersey = option),
            ),
          ],
        ],
      ),
      const SizedBox(height: 14),
      MatchFormSection(
        title: 'Quand',
        children: [
          _dateTimeRow(busy: busy),
          if (_isChampionship)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: MatchChampionshipRoundField(
                controller: _roundController,
                enabled: !busy,
                round: _championshipRound,
                roundsOfSeason: seasonRounds,
                onChanged: (value) =>
                    setState(() => _championshipRound = value),
              ),
            ),
          const SizedBox(height: 12),
          MatchMeetingTimePicker(
            kickoffAt: _startsAt,
            customMeetingAt: _meetingAt,
            enabled: !busy,
            onChanged: (value) => setState(() => _meetingAt = value),
          ),
          const SizedBox(height: 14),
          ConvocationLaunchPicker(
            kickoffAt: _startsAt,
            mode: _launchMode,
            customAt: _customLaunchAt,
            enabled: !busy,
            onModeChanged: (mode) => setState(() => _launchMode = mode),
            onCustomAtChanged: (value) =>
                setState(() => _customLaunchAt = value),
            opensPredictions: false,
          ),
        ],
      ),
      const SizedBox(height: 14),
      MatchFormSection(
        title: 'Lieu',
        children: [
          MatchAddressFields(
            controller: _addressController,
            enabled: !busy,
            onEdited: () => _addressEditedByUser = true,
            onPickVenue: () => _pickVenue(canManage),
            showRemember: _isNormalMatch,
            isHome: _isHome,
            remember: _rememberAddressAsDefault,
            onRememberChanged: (value) =>
                setState(() => _rememberAddressAsDefault = value),
          ),
          if (_isNormalMatch && sportsEnabled) ...[
            const SizedBox(height: 4),
            MatchSquadSizeField(
              controller: _squadSizeController,
              enabled: !busy,
            ),
          ],
        ],
      ),
    ];
  }

  Widget _buildOpponentSearch({
    required List<Map<String, dynamic>> opponents,
    required String selectedOpponentName,
    required BuildContext sectionContext,
    required bool busy,
  }) {
    return Autocomplete<Map<String, dynamic>>(
      initialValue: TextEditingValue(text: selectedOpponentName),
      displayStringForOption: (opponent) => opponent['name'].toString(),
      optionsBuilder: (textEditingValue) {
        final query = textEditingValue.text.trim();
        if (query.isEmpty) return opponents.take(8);

        final ranked = <MapEntry<int, Map<String, dynamic>>>[];
        for (final opponent in opponents) {
          final score = _opponentMatchScore(opponent['name'].toString(), query);
          if (score != null) ranked.add(MapEntry(score, opponent));
        }
        ranked.sort((a, b) {
          final byScore = a.key.compareTo(b.key);
          if (byScore != 0) return byScore;
          return compareNames('${a.value['name']}', '${b.value['name']}');
        });
        return ranked.take(8).map((entry) => entry.value);
      },
      fieldViewBuilder: (context, textController, focusNode, onFieldSubmitted) {
        _opponentTextController = textController;
        return TextFormField(
          controller: textController,
          focusNode: focusNode,
          enabled: !busy,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          // Même libellé que le menu « Adversaire » de l'écran « Modifier » ;
          // ici on tape pour chercher dans la liste.
          decoration: const InputDecoration(labelText: 'Adversaire'),
          onTap: () => _scrollOpponentSearchIntoView(sectionContext),
          onFieldSubmitted: (_) => onFieldSubmitted(),
          onChanged: (value) {
            if (_opponentId.isEmpty) return;
            if (_normalizeOpponentSearch(value) ==
                _normalizeOpponentSearch(selectedOpponentName)) {
              return;
            }
            setState(() {
              _opponentId = '';
              _oddsWin = null;
              _oddsDraw = null;
              _oddsLoss = null;
            });
          },
          validator: (value) {
            if (!_isNormalMatch || _opponentId.isNotEmpty) return null;
            if (value?.trim().isNotEmpty ?? false) {
              return 'Choisis l’équipe dans la liste, ou touche + pour '
                  'l’ajouter';
            }
            return opponents.isEmpty
                ? 'Écris le nom de l’adversaire'
                : 'Sélectionne un adversaire';
          },
        );
      },
      onSelected: (opponent) => _selectOpponent(opponent['id'].toString()),
    );
  }

  Future<void> _selectOpponent(String id) {
    setState(() {
      _opponentId = id;
      _refreshAddressForSelection();
    });
    return _suggestOdds();
  }

  /// Nom tapé sans toucher ni la liste ni le « + » : une équipe déjà connue est
  /// reprise, une équipe à laquelle rien ne ressemble est ajoutée. Un club tout
  /// neuf n'a encore aucun adversaire à sélectionner.
  ///
  /// Faux si l'ajout a échoué (message déjà affiché).
  Future<bool> _useTypedOpponent() async {
    final typed = _opponentTextController?.text.trim() ?? '';
    if (typed.isEmpty) return true;
    final similar = ref
        .read(matchesControllerProvider)
        .opponents
        .where((team) =>
            _opponentMatchScore(team['name'].toString(), typed) != null)
        .toList(growable: false);
    if (similar.isEmpty) return _addOpponent(typed);
    for (final team in similar) {
      final name = team['name'].toString();
      if (_normalizeOpponentSearch(name) == _normalizeOpponentSearch(typed)) {
        _opponentTextController?.text = name;
        await _selectOpponent(team['id'].toString());
        break;
      }
    }
    return true;
  }

  /// Ouvre la liste des stades connus ; le stade choisi remplit l'adresse et
  /// décoche « Garder cette adresse » (un stade ponctuel ne remplace pas le
  /// terrain par défaut).
  Future<void> _pickVenue(bool canAdd) async {
    final venue = await pickClubVenue(
      context: context,
      ref: ref,
      canAdd: canAdd,
    );
    if (venue == null || !mounted) return;
    setState(() {
      _addressController.text = venue.address;
      _addressEditedByUser = true;
      _rememberAddressAsDefault = false;
    });
  }

  void _scrollOpponentSearchIntoView(BuildContext sectionContext) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !sectionContext.mounted) return;
      Scrollable.ensureVisible(
        sectionContext,
        alignment: 0.02,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _changeKind(_CalendarEntryKind? kind) {
    if (kind == null || kind == _kind) return;
    setState(() {
      _kind = kind;
      _rememberAddressAsDefault = _isNormalMatch;
      if (_isInternal) {
        _opponentId = '';
        _isHome = true;
        _oddsWin = null;
        _oddsDraw = null;
        _oddsLoss = null;
      }
      if (_isEvent) {
        _addressController.clear();
        _addressEditedByUser = false;
        _meetingAt = null;
      } else {
        _applyRememberedAddress();
      }
    });
    if (_isNormalMatch && _opponentId.isNotEmpty) _suggestOdds();
  }

  void _changeVenue(bool isHome) {
    if (_isHome == isHome) return;
    setState(() {
      _isHome = isHome;
      _refreshAddressForSelection();
    });
    _suggestOdds();
  }

  Future<void> _suggestOdds({bool keepCurrent = false}) async {
    final token = ++_oddsRequestToken;
    if (!_isNormalMatch || _opponentId.isEmpty) {
      if (mounted) {
        setState(() {
          _oddsWin = null;
          _oddsDraw = null;
          _oddsLoss = null;
        });
      }
      return;
    }
    // Changer seulement la date garde les cotes affichées : si le calcul rate,
    // l'admin n'est pas bloqué par un faux « Choisis un adversaire ».
    if (!keepCurrent) {
      setState(() {
        _oddsWin = null;
        _oddsDraw = null;
        _oddsLoss = null;
      });
    }
    final odds = await ref.read(matchesRepositoryProvider).previewMatchOdds(
          opponentId: _opponentId,
          isHome: _isHome,
          referenceDate: _startsAt,
        );
    if (!mounted || token != _oddsRequestToken) return;
    setState(() {
      if (odds != null) {
        _oddsWin = odds.win;
        _oddsDraw = odds.draw;
        _oddsLoss = odds.loss;
      }
    });
  }

  void _prefillAddress() {
    if (_addressController.text.trim().isNotEmpty) return;
    _applyRememberedAddress();
  }

  /// Vrai dès que la personne a tapé dans le champ adresse : on ne l'écrase
  /// plus quand elle change d'adversaire ou de lieu.
  bool _addressEditedByUser = false;

  void _refreshAddressForSelection() => _applyRememberedAddress();

  void _applyRememberedAddress() {
    if (_isEvent) return;
    if (_addressEditedByUser && _addressController.text.trim().isNotEmpty) {
      return;
    }
    String? remembered;
    if (_isHome) {
      remembered = _clubHomeAddress;
    } else if (_opponentId.isNotEmpty) {
      final opponent = ref.read(matchesControllerProvider).opponents.firstWhere(
            (item) => item['id'].toString() == _opponentId,
            orElse: () => const <String, dynamic>{},
          );
      remembered = opponent['address']?.toString().trim();
    }
    _addressController.text = remembered ?? '';
  }

  Future<void> _createOpponent() async {
    // Reprend le nom déjà tapé dans le champ de recherche.
    final controller = TextEditingController(
      text: _opponentTextController?.text.trim() ?? '',
    );
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => DisposeWith(
        onDispose: controller.dispose,
        child: PfDialogue(
          scrollable: true,
          title: const Text('Nouvel adversaire'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nom'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final trimmedName = name.trim();
    final alreadyExists = ref
        .read(matchesControllerProvider)
        .opponents
        .any((opponent) => opponent['name']?.toString() == trimmedName);
    if (alreadyExists) {
      final createAnyway = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => PfDialogue(
              scrollable: true,
              title: const Text('Adversaire déjà existant'),
              content: Text(
                'Une équipe nommée «\u00A0$trimmedName\u00A0» existe déjà. '
                'Tu peux quand même créer un nouvel adversaire avec exactement le même nom.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Créer quand même'),
                ),
              ],
            ),
          ) ??
          false;
      if (!createAnyway || !mounted) return;
    }
    await _addOpponent(trimmedName);
  }

  Future<bool> _addOpponent(String name) async {
    final messenger = ScaffoldMessenger.of(context);
    final created =
        await ref.read(matchesControllerProvider.notifier).createOpponent(name);
    if (!mounted) return false;
    final id = created.id;
    if (id == null) {
      messenger.showSnackBar(
        SnackBar(content: Text(created.error ?? 'Adversaire non ajouté.')),
      );
      return false;
    }
    // Le champ de recherche affiche le nom créé : sans cela, l'adversaire
    // était bien choisi mais le champ restait vide.
    _opponentTextController?.text = name;
    await _selectOpponent(id);
    return mounted;
  }

  Future<void> _pickDate() async {
    final previousKickoff = _startsAt;
    final today = DateUtils.dateOnly(ClubTime.now());
    final firstDate = widget.event == null
        ? today
        : DateUtils.dateOnly(_startsAt).isBefore(today)
            ? DateUtils.dateOnly(_startsAt)
            : today;
    final date = await MatchWheelPicker.pickDate(
      context: context,
      initialDate: _startsAt,
      firstDate: firstDate,
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (date == null || !mounted) return;
    setState(() {
      _startsAt = ClubTime.wallClock(
        date.year,
        date.month,
        date.day,
        _startsAt.hour,
        _startsAt.minute,
      );
      _repairCustomLaunchIfNeeded();
      _repairMeetingAt(previousKickoffAt: previousKickoff);
    });
    if (_isNormalMatch && _opponentId.isNotEmpty) {
      await _suggestOdds(keepCurrent: true);
    }
  }

  Future<void> _pickTime() async {
    final previousKickoff = _startsAt;
    final time = await MatchWheelPicker.pickTime(
      context: context,
      initialDateTime: _startsAt,
    );
    if (time == null || !mounted) return;
    setState(() {
      _startsAt = ClubTime.wallClock(
        _startsAt.year,
        _startsAt.month,
        _startsAt.day,
        time.hour,
        time.minute,
      );
      _repairCustomLaunchIfNeeded();
      _repairMeetingAt(previousKickoffAt: previousKickoff);
    });
  }

  void _repairMeetingAt({required DateTime previousKickoffAt}) {
    _meetingAt = preserveCustomMeetingTime(
      previousKickoffAt: previousKickoffAt,
      kickoffAt: _startsAt,
      customMeetingAt: _meetingAt,
    );
  }

  void _repairCustomLaunchIfNeeded() {
    if (_launchMode != ConvocationLaunchMode.custom ||
        _customLaunchAt == null ||
        _customLaunchAt!.isBefore(_startsAt)) {
      return;
    }
    _customLaunchAt = suggestedCustomConvocationLaunchAt(kickoffAt: _startsAt);
  }

  Future<void> _submit() async {
    if (_seasonId.isEmpty) {
      final created = await showSeasonRequiredDialog(context);
      if (created && mounted) {
        await ref
            .read(matchesControllerProvider.notifier)
            .load(allSeasons: true, forceRefresh: true);
      }
      return;
    }
    if (_isNormalMatch && _opponentId.isEmpty) {
      setState(() => _saving = true);
      final ready = await _useTypedOpponent();
      if (!mounted) return;
      setState(() => _saving = false);
      if (!ready) return;
    }
    if (!validateAndRevealFirstError(_formKey.currentState!)) {
      setState(() => _autovalidate = AutovalidateMode.always);
      return;
    }

    if (widget.event == null) {
      final pastError = _isEvent
          ? pastKickoffError(_startsAt)
          : newMatchKickoffError(_startsAt);
      if (pastError != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(pastError)));
        return;
      }
      if (!_isEvent) {
        final meetingError = validateCustomMeetingAt(
          kickoffAt: _startsAt,
          customMeetingAt: _meetingAt,
        );
        if (meetingError != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(meetingError)));
          return;
        }
        final launchError = validateConvocationLaunch(
          mode: _launchMode,
          kickoffAt: _startsAt,
          customAt: _customLaunchAt,
        );
        if (launchError != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(launchError)));
          return;
        }
      }
    }

    var roundSaved = true;
    setState(() => _saving = true);
    try {
      if (_isEvent) {
        final repository = ref.read(clubEventsRepositoryProvider);
        final title = _eventTitleController.text.trim();
        final location = _addressController.text.trim();
        final event = widget.event;
        if (event == null) {
          await repository.createEvent(
            seasonId: _seasonId,
            title: title,
            startsAt: _startsAt,
            location: location,
          );
        } else {
          await repository.updateEvent(
            id: event.id,
            seasonId: _seasonId,
            title: title,
            startsAt: _startsAt,
            location: location,
          );
        }
        ref.invalidate(clubEventsProvider);
      } else if (_isInternal) {
        await ref
            .read(scheduledMatchCreationRepositoryProvider)
            .createInternalMatch(
              seasonId: _seasonId,
              kickoffAt: _startsAt,
              launchMode: _launchMode,
              customLaunchAt: _customLaunchAt,
              meetingAt: _meetingAt,
              address: _addressController.text.trim().isEmpty
                  ? null
                  : _addressController.text.trim(),
            );
        await ref
            .read(matchesControllerProvider.notifier)
            .load(allSeasons: true, forceRefresh: true);
      } else {
        final win = _oddsWin ?? (ClubRules.oddsDisabled ? 1.0 : null);
        final draw = _oddsDraw ?? (ClubRules.oddsDisabled ? 1.0 : null);
        final loss = _oddsLoss ?? (ClubRules.oddsDisabled ? 1.0 : null);
        if (win == null || draw == null || loss == null) {
          throw StateError(
            'Choisis un adversaire pour calculer les cotes.',
          );
        }
        final currentSportsEnabled = ref.read(sportsManagementEnabledProvider);
        final squadSizeLimit = currentSportsEnabled
            ? int.parse(_squadSizeController.text.trim())
            : null;
        final creation = ref.read(scheduledMatchCreationRepositoryProvider);
        final matchId = await creation.createMatch(
          seasonId: _seasonId,
          opponentId: _opponentId,
          kickoffAt: _startsAt,
          isHome: _isHome,
          oddsWin: win,
          oddsDraw: draw,
          oddsLoss: loss,
          launchMode: _launchMode,
          customLaunchAt: _customLaunchAt,
          meetingAt: _meetingAt,
          squadSizeLimit: squadSizeLimit,
          address: _addressController.text.trim().isEmpty
              ? null
              : _addressController.text.trim(),
          rememberAddressAsDefault: _rememberAddressAsDefault,
          matchType: _matchType,
          jerseyNote: _jersey?.id,
        );
        final chosenRound = _championshipRound;
        if (_isChampionship && chosenRound != null) {
          final matches = ref.read(matchesRepositoryProvider);
          try {
            await matches.setMatchChampionshipRound(
              matchId: matchId,
              round: chosenRound,
            );
          } catch (_) {
            roundSaved = false;
          }
        }
        await ref
            .read(matchesControllerProvider.notifier)
            .load(allSeasons: true, forceRefresh: true);
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context, true);
      if (!roundSaved) {
        messenger.showSnackBar(
          const SnackBar(content: Text(championshipRoundNotSaved)),
        );
      } else if (NouveauDesign.actif) {
        messenger.showSnackBar(
          SnackBar(
            persist: false,
            content: Text(
              !_isEvent
                  ? 'Match ajouté au calendrier.'
                  : widget.event == null
                      ? 'Événement ajouté au calendrier.'
                      : 'Événement enregistré.',
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(humanizeError(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDeleteEvent() async {
    final event = widget.event;
    if (event == null) return;
    final confirmed = NouveauDesign.actif
        ? await nuitQuestion(
            context,
            titre: 'Supprimer cet événement\u00A0?',
            texte: 'Il disparaît du calendrier pour tout le monde. Cette '
                'action est irréversible.',
            oui: 'Supprimer l’événement',
          )
        : await showDialog<bool>(
              context: context,
              builder: (dialogContext) => PfDialogue(
                scrollable: true,
                title: const Text('Supprimer cet événement\u00A0?'),
                content: const Text('Cette action est irréversible.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Annuler'),
                  ),
                  FilledButton(
                    style: PfButtonStyles.danger,
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Supprimer'),
                  ),
                ],
              ),
            ) ??
            false;
    if (!confirmed || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(clubEventsRepositoryProvider).deleteEvent(event.id);
      ref.invalidate(clubEventsProvider);
      if (!mounted) return;
      if (NouveauDesign.actif) nuitMot(context, 'Événement supprimé.');
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(humanizeError(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _formatDate(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';

  String _formatTime(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}

class _EntryKindPicker extends StatelessWidget {
  const _EntryKindPicker({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final _CalendarEntryKind value;
  final bool enabled;
  final ValueChanged<_CalendarEntryKind?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MatchFormLabel('Type'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: MatchChoiceButton(
                label: 'Championnat',
                selected: value == _CalendarEntryKind.championnat,
                enabled: enabled,
                onPressed: () => onChanged(_CalendarEntryKind.championnat),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MatchChoiceButton(
                label: 'Amical',
                selected: value == _CalendarEntryKind.amical,
                enabled: enabled,
                onPressed: () => onChanged(_CalendarEntryKind.amical),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: MatchChoiceButton(
                label: 'Match entre nous',
                selected: value == _CalendarEntryKind.internal,
                enabled: enabled,
                onPressed: () => onChanged(_CalendarEntryKind.internal),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MatchChoiceButton(
                label: 'Événement',
                selected: value == _CalendarEntryKind.event,
                enabled: enabled,
                onPressed: () => onChanged(_CalendarEntryKind.event),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
