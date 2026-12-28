import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_bulles.dart';
import 'package:petit_filet/core/widgets/dispose_with.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/season_required_dialog.dart';
import 'dart:async';

import 'package:petit_filet/core/widgets/pf_form_validation.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/match_edit_schedule_repository.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/data/scheduled_match_creation_repository.dart';
import 'package:petit_filet/features/matches/domain/championship_round.dart';
import 'package:petit_filet/features/matches/domain/convocation_launch.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/domain/match_meeting.dart';
import 'package:petit_filet/features/matches/presentation/calendar_entry_form_page.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/convocation_launch_picker.dart';
import 'package:petit_filet/features/matches/presentation/widgets/jersey_option_tile.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_section.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_fields.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_meeting_time_picker.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_wheel_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';

class MatchFormPage extends ConsumerStatefulWidget {
  const MatchFormPage({super.key, this.match});

  final MatchModel? match;

  @override
  ConsumerState<MatchFormPage> createState() => _MatchFormPageState();
}

class _MatchFormPageState extends ConsumerState<MatchFormPage> {
  final _formKey = GlobalKey<FormState>();

  /// Après un premier envoi refusé, les erreurs disparaissent dès la saisie.
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;
  final _roundController = TextEditingController();
  final _squadSizeController = TextEditingController(text: '14');
  final _addressController = TextEditingController();
  JerseyOption? _selectedJersey;

  double? _oddsWin;
  double? _oddsDraw;
  double? _oddsLoss;

  late String _seasonId;
  late String _opponentId;
  late DateTime _kickoffAt;
  late bool _isHome;
  late String _matchType;
  late bool _isInternal;

  bool _squadDefaultApplied = false;
  bool _squadLimitLoading = false;
  bool _squadLimitLoaded = false;
  bool _rememberAddressAsDefault = true;
  bool _saving = false;
  ConvocationLaunchMode _launchMode = ConvocationLaunchMode.automatic;
  DateTime? _customLaunchAt;
  bool _launchScheduleChanged = false;
  DateTime? _meetingAt;
  int? _championshipRound;

  int _oddsRequestToken = 0;
  String? _clubHomeAddress;

  /// Photo des champs au moment où le formulaire est prêt : sert à savoir si
  /// la personne a changé quelque chose avant de quitter.
  String? _baseline;

  String _signature() => [
        _seasonId,
        _opponentId,
        _kickoffAt.toIso8601String(),
        _isHome,
        _matchType,
        _isInternal,
        _roundController.text.trim(),
        _squadSizeController.text.trim(),
        _addressController.text.trim(),
        _selectedJersey?.id,
        _meetingAt?.toIso8601String(),
        _launchMode,
        _customLaunchAt?.toIso8601String(),
        _rememberAddressAsDefault,
      ].join('|');

  /// Remet la photo de départ à jour quand une donnée chargée en retard
  /// (adresse du club, effectif) change les champs sans action de la personne.
  void _refreshBaselineIfUntouched(String before) {
    if (_baseline == before) _baseline = _signature();
  }

  bool get _hasUnsavedChanges {
    final baseline = _baseline;
    return baseline != null && baseline != _signature();
  }

  Future<void> _suggestOdds({bool keepCurrent = false}) async {
    final token = ++_oddsRequestToken;
    if (_opponentId.isEmpty) {
      setState(() {
        _oddsWin = null;
        _oddsDraw = null;
        _oddsLoss = null;
      });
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
          referenceDate: _kickoffAt,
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

  @override
  void initState() {
    super.initState();
    final match = widget.match;
    final tomorrow = ClubTime.now().add(const Duration(days: 1));
    _seasonId = match?.seasonId ?? '';
    _opponentId = match?.opponentId ?? '';
    _kickoffAt = match?.kickoffAt ??
        ClubTime.wallClock(tomorrow.year, tomorrow.month, tomorrow.day, 21);
    _isHome = match?.isHome ?? true;
    _matchType = match?.matchType ?? 'championnat';
    _isInternal = match?.isInternal ?? false;
    if (_isInternal) _isHome = true;
    _oddsWin = match?.oddsWin;
    _oddsDraw = match?.oddsDraw;
    _oddsLoss = match?.oddsLoss;
    _addressController.text = match?.address ?? '';
    _meetingAt = match?.meetingAt;
    _championshipRound = match?.championshipRound;
    _roundController.text = _championshipRound?.toString() ?? '';
    _selectedJersey = JerseyOption.fromId(match?.jerseyNote);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _baseline ??= _signature();
    });
    Future.microtask(() async {
      final home =
          await ref.read(matchesRepositoryProvider).fetchClubHomeAddress();
      if (!mounted) return;
      final before = _signature();
      setState(() => _clubHomeAddress = home);
      _prefillAddress();
      _refreshBaselineIfUntouched(before);
    });
  }

  @override
  void dispose() {
    _roundController.dispose();
    _squadSizeController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  /// Ouvre la liste des stades connus ; le stade choisi remplit l'adresse.
  /// On décoche « Garder cette adresse » : un stade ponctuel ne doit pas
  /// remplacer le terrain par défaut.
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

  void _prefillAddress() {
    if (_addressController.text.trim().isNotEmpty) return;
    _applyRememberedAddress();
  }

  /// Vrai dès que la personne a tapé dans le champ adresse : on ne l'écrase
  /// plus quand elle change d'adversaire ou de lieu.
  bool _addressEditedByUser = false;

  void _refreshAddressForSelection() => _applyRememberedAddress();

  void _applyRememberedAddress() {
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

  Future<void> _loadSquadLimit() async {
    final match = widget.match;
    if (match == null || _squadLimitLoading || _squadLimitLoaded) return;
    setState(() => _squadLimitLoading = true);
    final before = _signature();
    try {
      final schedule = await ref
          .read(matchEditScheduleRepositoryProvider)
          .fetchSchedule(match.id);
      final limit = _isInternal
          ? 30
          : await ref
              .read(matchesRepositoryProvider)
              .fetchSportSquadLimit(match.id);
      if (!mounted) return;
      setState(() {
        _squadSizeController.text = limit.toString();
        _launchMode = schedule.mode;
        _customLaunchAt = schedule.customAt;
        _launchScheduleChanged = false;
        _squadLimitLoaded = true;
      });
      _refreshBaselineIfUntouched(before);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(humanizeError(error))));
    } finally {
      if (mounted) setState(() => _squadLimitLoading = false);
    }
  }

  void _changeMatchKind(String? value) {
    if (value == null) return;
    if (widget.match?.isInternal ?? false) return;

    setState(() {
      if (value == 'entre_nous') {
        _isInternal = true;
        _matchType = 'entre_nous';
        _opponentId = '';
        _isHome = true;
        _oddsWin = null;
        _oddsDraw = null;
        _oddsLoss = null;
        _refreshAddressForSelection();
      } else {
        _isInternal = false;
        _matchType = value;
        _refreshAddressForSelection();
      }
    });

    if (!_isInternal && _opponentId.isNotEmpty) {
      _suggestOdds();
    }
  }

  void _changeVenue(bool isHome) {
    if (_isHome == isHome) return;
    setState(() {
      _isHome = isHome;
      _refreshAddressForSelection();
    });
    _suggestOdds();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.match == null) return const CalendarEntryFormPage();
    return UnsavedChangesGuard(
      hasChanges: () => _hasUnsavedChanges,
      saving: _saving,
      confirm: NouveauDesign.actif ? nuitQuitte : confirmDiscardChanges,
      child: _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    // All creation entry points now share the richer four-choice form so
    // Championnat / Amical / Match entre nous / Événement stay consistent.
    if (widget.match == null) return const CalendarEntryFormPage();

    final state = ref.watch(matchesControllerProvider);
    final role = ref.watch(authControllerProvider).profile?.role;
    final canManage = role?.isAdmin ?? false;
    final sportsEnabled = ref.watch(sportsManagementEnabledProvider);
    final feature =
        ref.watch(featureFlagsControllerProvider).valueOrNull?.sportsManagement;
    final openSeasons = state.seasons
        .where((season) => season['status']?.toString() == 'open')
        .toList(growable: false);
    final opponents = [
      ...dedupeOpponentsByName(state.opponents, keepId: _opponentId),
    ]..sort((a, b) => compareNames('${a['name']}', '${b['name']}'));

    if (_seasonId.isEmpty && openSeasons.isNotEmpty) {
      _seasonId = openSeasons.first['id'].toString();
    }
    if (sportsEnabled && !_squadDefaultApplied) {
      _squadDefaultApplied = true;
      if (widget.match == null) {
        _squadSizeController.text = (feature?.usualSquadSize ?? 14).toString();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) => _loadSquadLimit());
      }
    }

    final seasonRounds = state.matches
        .where(
          (match) =>
              match.seasonId == _seasonId &&
              match.matchType == 'championnat' &&
              match.id != widget.match!.id,
        )
        .map((match) => match.championshipRound)
        .toList(growable: false);

    final busy = state.isLoading || _squadLimitLoading || _saving;
    if (NouveauDesign.actif) {
      return _nuit(
        sportsEnabled: sportsEnabled,
        opponents: opponents,
        seasonRounds: seasonRounds,
        canManage: canManage,
        busy: busy,
        error: state.error,
      );
    }

    return Scaffold(
      appBar: PfAppBar(
        title: Text(
          _isInternal
              ? 'Modifier · Entre nous'
              : 'Modifier · ${widget.match!.opponentName ?? 'Match'}',
        ),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: _autovalidate,
        child: ListView(
          // Tout le formulaire reste construit : le contrôle d'un champ sorti
          // de l'écran était sauté à l'enregistrement.
          scrollCacheExtent: const ScrollCacheExtent.pixels(5000),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
          children: [
            MatchFormSection(
              title: 'Match',
              children: [
                if (_isInternal)
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.groups_outlined),
                    title: Text('Match entre nous'),
                    subtitle: Text('Le type ne peut pas être changé.'),
                  )
                else ...[
                  const MatchFormLabel('Type'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: MatchChoiceButton(
                          label: 'Championnat',
                          selected: _matchType == 'championnat',
                          enabled: !busy,
                          onPressed: () => _changeMatchKind('championnat'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: MatchChoiceButton(
                          label: 'Amical',
                          selected: _matchType == 'amical',
                          enabled: !busy,
                          onPressed: () => _changeMatchKind('amical'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        flex: 4,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue:
                              _opponentId.isEmpty ? null : _opponentId,
                          decoration: const InputDecoration(
                            labelText: 'Adversaire',
                          ),
                          items: opponents
                              .map(
                                (opponent) => DropdownMenuItem<String>(
                                  value: opponent['id'].toString(),
                                  child: Text(opponent['name'].toString()),
                                ),
                              )
                              .toList(growable: false),
                          onChanged: busy ? null : _changeOpponent,
                          validator: (value) => value == null || value.isEmpty
                              ? 'Sélectionne un adversaire'
                              : null,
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
                Row(
                  children: [
                    Expanded(
                      child: MatchFormPickerTile(
                        label: 'Date',
                        value: _formatDate(_kickoffAt),
                        icon: Icons.calendar_today_outlined,
                        enabled: !busy,
                        onTap: _pickDate,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MatchFormPickerTile(
                        label: 'Heure${ClubTime.suffix}',
                        value: _formatTime(_kickoffAt),
                        icon: Icons.schedule_outlined,
                        enabled: !busy,
                        onTap: _pickTime,
                      ),
                    ),
                  ],
                ),
                if (_matchType == 'championnat' && !_isInternal)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: MatchChampionshipRoundField(
                      controller: _roundController,
                      enabled: !busy,
                      round: _championshipRound,
                      roundsOfSeason: seasonRounds,
                      // Le serveur garde la journée connue : vider le champ
                      // ne l'efface pas, autant le dire.
                      emptyHelper: widget.match?.championshipRound == null
                          ? null
                          : 'Vide\u00A0: la journée '
                              '${widget.match!.championshipRound} est gardée.',
                      onChanged: (value) =>
                          setState(() => _championshipRound = value),
                    ),
                  ),
                const SizedBox(height: 12),
                MatchMeetingTimePicker(
                  kickoffAt: _kickoffAt,
                  customMeetingAt: _meetingAt,
                  enabled: !busy,
                  onChanged: (value) => setState(() => _meetingAt = value),
                ),
                const SizedBox(height: 14),
                ConvocationLaunchPicker(
                  kickoffAt: _kickoffAt,
                  mode: _launchMode,
                  customAt: _customLaunchAt,
                  enabled: !busy,
                  opensPredictions: ref.watch(
                    clubModuleEnabledProvider(ClubModule.predictions),
                  ),
                  onModeChanged: (mode) => setState(() {
                    _launchMode = mode;
                    _launchScheduleChanged = true;
                  }),
                  onCustomAtChanged: (value) => setState(() {
                    _customLaunchAt = value;
                    _launchScheduleChanged = true;
                  }),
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
                  showRemember: !_isInternal,
                  isHome: _isHome,
                  remember: _rememberAddressAsDefault,
                  onRememberChanged: (value) =>
                      setState(() => _rememberAddressAsDefault = value),
                ),
                if (!_isInternal && sportsEnabled) ...[
                  const SizedBox(height: 4),
                  MatchSquadSizeField(
                    controller: _squadSizeController,
                    enabled: !busy,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),
            if (_saving) ...[
              const PfLinearProgressIndicator(),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: canManage && !busy ? _submit : null,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (busy) ...[
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: PfProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8)
                ],
                Text(_saving ? 'Enregistrement…' : 'Enregistrer')
              ]),
            ),
            if (state.error != null) ...[
              const SizedBox(height: 12),
              Text(
                state.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _changeOpponent(String? value) {
    setState(() {
      _opponentId = value ?? '';
      _refreshAddressForSelection();
    });
    _suggestOdds();
  }

  /// Le même formulaire, les mêmes réglages, dans le nouveau design.
  Widget _nuit({
    required bool sportsEnabled,
    required List<Map<String, dynamic>> opponents,
    required List<int?> seasonRounds,
    required bool canManage,
    required bool busy,
    required String? error,
  }) {
    final adversaire = opponents
        .where((o) => '${o['id']}' == _opponentId)
        .map((o) => '${o['name']}')
        .firstOrNull;
    return Form(
      key: _formKey,
      autovalidateMode: _autovalidate,
      child: NuitPage(
        titre: _isInternal
            ? 'Modifier · Entre nous'
            : 'Modifier · ${widget.match!.opponentName ?? 'Match'}',
        surRetour: () => Navigator.maybePop(context),
        bas: NuitBouton.rouge(
          _saving ? 'Enregistrement…' : 'Enregistrer',
          occupe: busy,
          onTap: canManage ? _submit : null,
        ),
        enfants: [
          if (error != null) NuitAvis(texte: error),
          if (!_isInternal) ...[
            NuitBulleType<String>(
              choix: const [
                ('championnat', 'Championnat'),
                ('amical', 'Amical'),
              ],
              valeur: _matchType,
              onChange: busy ? null : _changeMatchKind,
            ),
            NuitBulleMatch(
              adversaire: adversaire ??
                  (_opponentId == widget.match!.opponentId
                      ? widget.match!.opponentName ?? ''
                      : ''),
              aAdversaire: () => _opponentId.isNotEmpty,
              onAdversaire: busy
                  ? null
                  : () async {
                      final id = await nuitAdversaire(context, ref, opponents);
                      if (id != null && mounted) _changeOpponent(id);
                    },
              domicile: _isHome,
              onDomicile: busy ? null : _changeVenue,
              maillot: _selectedJersey,
              onMaillot: busy
                  ? null
                  : (option) => setState(() => _selectedJersey = option),
            ),
          ],
          ADroite(
              child: NuitBulleQuand(
            debut: _kickoffAt,
            onDate: busy ? null : _pickDate,
            onHeure: busy ? null : _pickTime,
            suite: [
              MatchMeetingTimePicker(
                kickoffAt: _kickoffAt,
                customMeetingAt: _meetingAt,
                enabled: !busy,
                onChanged: (value) => setState(() => _meetingAt = value),
              ),
              if (_matchType == 'championnat' && !_isInternal)
                NuitJournee(
                  journee: _championshipRound,
                  prises: seasonRounds,
                  onChange: busy
                      ? null
                      : (v) => setState(() {
                            _championshipRound = v;
                            _roundController.text = '$v';
                          }),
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
                  kickoffAt: _kickoffAt,
                  mode: _launchMode,
                  customAt: _customLaunchAt,
                  enabled: !busy,
                  opensPredictions: !_isInternal &&
                      ref.watch(
                        clubModuleEnabledProvider(ClubModule.predictions),
                      ),
                  onModeChanged: (mode) => setState(() {
                    _launchMode = mode;
                    _launchScheduleChanged = true;
                  }),
                  onCustomAtChanged: (value) => setState(() {
                    _customLaunchAt = value;
                    _launchScheduleChanged = true;
                  }),
                ),
                if (!_isInternal && sportsEnabled)
                  NuitLigneCompteur(
                    nom: 'Joueurs convoqués',
                    compteur: NuitCompteur(
                      nom: 'Joueurs convoqués',
                      valeur: _squadLimitLoaded
                          ? int.tryParse(_squadSizeController.text)
                          : null,
                      min: 1,
                      max: 30,
                      onChange: busy || !_squadLimitLoaded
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
            showRemember: !_isInternal,
            isHome: _isHome,
            remember: _rememberAddressAsDefault,
            onRememberChanged: (value) =>
                setState(() => _rememberAddressAsDefault = value),
          ),
        ],
      ),
    );
  }

  Future<void> _createOpponent() async {
    final controller = TextEditingController();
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
    final messenger = ScaffoldMessenger.of(context);
    final created = await ref
        .read(matchesControllerProvider.notifier)
        .createOpponent(trimmedName);
    if (!mounted) return;
    final error = created.error;
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    final id = created.id;
    if (id == null) return;
    setState(() {
      _isInternal = false;
      if (_matchType == 'entre_nous') _matchType = 'championnat';
      _opponentId = id;
    });
    await _suggestOdds();
  }

  Future<void> _pickDate() async {
    final previousKickoff = _kickoffAt;
    final today = DateUtils.dateOnly(ClubTime.now());
    final firstDate = DateUtils.dateOnly(_kickoffAt).isBefore(today)
        ? DateUtils.dateOnly(_kickoffAt)
        : today;
    final date = await MatchWheelPicker.pickDate(
      context: context,
      initialDate: _kickoffAt,
      firstDate: firstDate,
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (date == null || !mounted) return;
    setState(() {
      _kickoffAt = ClubTime.wallClock(
        date.year,
        date.month,
        date.day,
        _kickoffAt.hour,
        _kickoffAt.minute,
      );
      _repairCustomLaunchIfNeeded();
      _repairMeetingAt(previousKickoffAt: previousKickoff);
    });
    // Match déjà créé : la date ne change pas ses cotes.
    if (widget.match == null && !_isInternal && _opponentId.isNotEmpty) {
      await _suggestOdds(keepCurrent: true);
    }
  }

  Future<void> _pickTime() async {
    final previousKickoff = _kickoffAt;
    final time = await MatchWheelPicker.pickTime(
      context: context,
      initialDateTime: _kickoffAt,
    );
    if (time == null || !mounted) return;
    setState(() {
      _kickoffAt = ClubTime.wallClock(
        _kickoffAt.year,
        _kickoffAt.month,
        _kickoffAt.day,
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
      kickoffAt: _kickoffAt,
      customMeetingAt: _meetingAt,
    );
  }

  void _repairCustomLaunchIfNeeded() {
    if (_launchMode != ConvocationLaunchMode.custom ||
        _customLaunchAt == null ||
        _customLaunchAt!.isBefore(_kickoffAt)) {
      return;
    }
    _customLaunchAt = suggestedCustomConvocationLaunchAt(kickoffAt: _kickoffAt);
    _launchScheduleChanged = true;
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
    if (!validateAndRevealFirstError(_formKey.currentState!)) {
      setState(() => _autovalidate = AutovalidateMode.always);
      return;
    }

    final pastError = pastKickoffError(_kickoffAt);
    if (pastError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(pastError)));
      return;
    }

    final meetingError = validateCustomMeetingAt(
      kickoffAt: _kickoffAt,
      customMeetingAt: _meetingAt,
    );
    if (meetingError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(meetingError)));
      return;
    }

    if (_launchScheduleChanged) {
      final launchError = validateConvocationLaunch(
        mode: _launchMode,
        kickoffAt: _kickoffAt,
        customAt: _customLaunchAt,
      );
      if (launchError != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(launchError)));
        return;
      }
    }

    final notifier = ref.read(matchesControllerProvider.notifier);
    final stateBeforeSave = ref.read(matchesControllerProvider);
    final address = _addressController.text.trim();

    if (widget.match == null) {
      await _createScheduledMatch(address: address);
      return;
    }

    var roundSaved = true;
    setState(() => _saving = true);
    try {
      final repository = ref.read(matchEditScheduleRepositoryProvider);
      if (_isInternal) {
        await repository.updateInternalMatch(
          id: widget.match!.id,
          seasonId: _seasonId,
          kickoffAt: _kickoffAt,
          expectedUpdatedAt: widget.match!.updatedAt!,
          address: address.isEmpty ? null : address,
          meetingAt: _meetingAt,
          launchMode: _launchScheduleChanged ? _launchMode : null,
          customLaunchAt: _launchScheduleChanged ? _customLaunchAt : null,
        );
      } else {
        final oddsWin = _oddsWin ?? (ClubRules.oddsDisabled ? 1.0 : null);
        final oddsDraw = _oddsDraw ?? (ClubRules.oddsDisabled ? 1.0 : null);
        final oddsLoss = _oddsLoss ?? (ClubRules.oddsDisabled ? 1.0 : null);
        if (oddsWin == null || oddsDraw == null || oddsLoss == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Choisis un adversaire pour calculer les cotes.',
              ),
            ),
          );
          return;
        }

        final sportsEnabled = ref.read(sportsManagementEnabledProvider);
        // Limite d'effectif jamais relue : le champ affiche encore 14 par
        // défaut. L'envoyer écraserait la vraie limite du match.
        if (sportsEnabled && !_squadLimitLoaded) {
          unawaited(_loadSquadLimit());
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'La limite d\u2019effectif n\u2019a pas pu être lue. '
                'Réessaie dans un instant : rien n\u2019a été modifié.',
              ),
            ),
          );
          return;
        }
        final squadSizeLimit =
            sportsEnabled ? int.parse(_squadSizeController.text.trim()) : null;
        await repository.updateMatch(
          id: widget.match!.id,
          seasonId: _seasonId,
          opponentId: _opponentId,
          kickoffAt: _kickoffAt,
          isHome: _isHome,
          status: widget.match!.status,
          oddsWin: oddsWin,
          oddsDraw: oddsDraw,
          oddsLoss: oddsLoss,
          expectedUpdatedAt: widget.match!.updatedAt!,
          squadSizeLimit: squadSizeLimit,
          address: address.isEmpty ? null : address,
          rememberAddressAsDefault: _rememberAddressAsDefault,
          matchType: _matchType,
          jerseyNote: _selectedJersey?.id,
          meetingAt: _meetingAt,
          launchMode: _launchScheduleChanged ? _launchMode : null,
          customLaunchAt: _launchScheduleChanged ? _customLaunchAt : null,
        );
        // La journée du championnat est fixée par la ligue : on réécrit celle
        // qui est affichée. Un match qui quitte le championnat perd la sienne
        // côté serveur, il n'y a alors rien à envoyer.
        final chosenRound = _championshipRound;
        if (_matchType == 'championnat' &&
            chosenRound != null &&
            chosenRound != widget.match!.championshipRound) {
          final matches = ref.read(matchesRepositoryProvider);
          try {
            await matches.setMatchChampionshipRound(
              matchId: widget.match!.id,
              round: chosenRound,
            );
          } catch (_) {
            roundSaved = false;
          }
        }
      }

      await notifier.load(
        seasonId: stateBeforeSave.selectedSeasonId,
        allSeasons: stateBeforeSave.includesAllSeasons,
        forceRefresh: true,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            roundSaved ? 'Match enregistré.' : championshipRoundNotSaved,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(humanizeError(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _createScheduledMatch({required String address}) async {
    setState(() => _saving = true);
    try {
      final repository = ref.read(scheduledMatchCreationRepositoryProvider);
      if (_isInternal) {
        await repository.createInternalMatch(
          seasonId: _seasonId,
          kickoffAt: _kickoffAt,
          launchMode: _launchMode,
          customLaunchAt: _customLaunchAt,
          meetingAt: _meetingAt,
          address: address.isEmpty ? null : address,
        );
      } else {
        final oddsWin = _oddsWin ?? (ClubRules.oddsDisabled ? 1.0 : null);
        final oddsDraw = _oddsDraw ?? (ClubRules.oddsDisabled ? 1.0 : null);
        final oddsLoss = _oddsLoss ?? (ClubRules.oddsDisabled ? 1.0 : null);
        if (oddsWin == null || oddsDraw == null || oddsLoss == null) {
          throw StateError(
            'Choisis un adversaire pour calculer les cotes.',
          );
        }
        final sportsEnabled = ref.read(sportsManagementEnabledProvider);
        final squadSizeLimit =
            sportsEnabled ? int.parse(_squadSizeController.text.trim()) : null;
        await repository.createMatch(
          seasonId: _seasonId,
          opponentId: _opponentId,
          kickoffAt: _kickoffAt,
          isHome: _isHome,
          oddsWin: oddsWin,
          oddsDraw: oddsDraw,
          oddsLoss: oddsLoss,
          launchMode: _launchMode,
          customLaunchAt: _customLaunchAt,
          meetingAt: _meetingAt,
          squadSizeLimit: squadSizeLimit,
          address: address.isEmpty ? null : address,
          rememberAddressAsDefault: _rememberAddressAsDefault,
          matchType: _matchType,
          jerseyNote: _selectedJersey?.id,
        );
      }
      await ref
          .read(matchesControllerProvider.notifier)
          .load(allSeasons: true, forceRefresh: true);
      if (!mounted) return;
      Navigator.pop(context);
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
