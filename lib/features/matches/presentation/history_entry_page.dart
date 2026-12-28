import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/features/matches/presentation/widgets/history_entry_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_bulles.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/widgets/dispose_with.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/history_entry_repository.dart';
import 'package:petit_filet/features/matches/presentation/history_import_page.dart';
import 'package:petit_filet/features/matches/domain/history_match_draft.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_wheel_picker.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_fields.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ajout d'un match passé à l'historique du club, en un seul formulaire.
///
/// Seuls l'adversaire, la date et le score sont obligatoires. Le bouton
/// « Enregistrer et ajouter le suivant » garde l'effectif et avance d'une
/// semaine : c'est la saisie rapide d'une saison entière.
class HistoryEntryPage extends ConsumerStatefulWidget {
  const HistoryEntryPage({super.key});

  @override
  ConsumerState<HistoryEntryPage> createState() => _HistoryEntryPageState();
}

class _HistoryEntryPageState extends ConsumerState<HistoryEntryPage> {
  final _opponentController = TextEditingController();
  final _addressController = TextEditingController();
  final _scrollController = ScrollController();
  final _opponentFocus = FocusNode();

  HistoryEntryContext? _context;
  Object? _loadError;
  bool _loading = true;
  bool _saving = false;
  int _savedCount = 0;
  String? _lastSavedOpponent;
  HistoryMatchDraft _draft = const HistoryMatchDraft();

  /// Anciens joueurs ajoutés pendant cette saisie.
  final List<HistoryPlayer> _extraPlayers = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _opponentController.dispose();
    _addressController.dispose();
    _scrollController.dispose();
    _opponentFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final context =
          await ref.read(historyEntryRepositoryProvider).fetchContext();
      if (!mounted) return;
      setState(() {
        _context = context;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _loading = false;
      });
    }
  }

  List<HistoryPlayer> get _allPlayers {
    final seen = <String>{};
    return [
      for (final player in [...?_context?.players, ..._extraPlayers])
        if (seen.add(player.key)) player,
    ];
  }

  int _formationResets = 0;

  /// Nouveau design : ce qui manque, écrit sous la case concernée.
  String? _manque;
  final _adversaireKey = GlobalKey();
  final _dateKey = GlobalKey();

  void _update(HistoryMatchDraft Function(HistoryMatchDraft) change) {
    setState(() => _draft = change(_draft));
  }

  /// Changer de dispositif retire les titulaires déjà placés : on le dit
  /// avant, au lieu de les vider sans prévenir.
  Future<void> _changeFormation(String? code) async {
    if (_draft.starters.isNotEmpty && code != _draft.formation) {
      final confirmed = NouveauDesign.actif
          ? await nuitQuestion(
              context,
              titre: 'Changer de dispositif\u00A0?',
              texte: 'Les titulaires déjà placés seront retirés de la '
                  'composition.',
              oui: 'Changer de dispositif',
            )
          : await showDialog<bool>(
              context: context,
              builder: (dialogContext) => PfDialogue(
                scrollable: true,
                title: const Text('Changer de dispositif\u00A0?'),
                content: const Text(
                  'Les titulaires déjà placés seront retirés de la composition.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text('Annuler'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    child: const Text('Changer'),
                  ),
                ],
              ),
            );
      if (confirmed != true || !mounted) {
        // Reconstruit la liste pour qu'elle affiche de nouveau le dispositif
        // d'avant.
        if (mounted) setState(() => _formationResets++);
        return;
      }
    }
    _update(
      (d) => code == null
          ? d.copyWith(clearFormation: true, starters: const [])
          : d.copyWith(formation: code, starters: const []),
    );
  }

  Future<void> _pickDate() async {
    final last = _context!.lastAllowedDate;
    final picked = await MatchWheelPicker.pickDate(
      context: context,
      initialDate: _draft.date ?? last,
      firstDate: DateTime(1950),
      lastDate: last,
      title: 'Date du match',
      choisi: _draft.date != null,
    );
    if (picked != null) _update((d) => d.copyWith(date: picked));
  }

  Future<void> _addFormerPlayer() async {
    if (NouveauDesign.actif) {
      final nom = await nuitAncienJoueur(
        context,
        dejaLa: (nom) => _allPlayers.contains(HistoryPlayer.former(nom)),
      );
      if (nom != null && mounted) _placeFormer(nom);
      return;
    }
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => DisposeWith(
        onDispose: controller.dispose,
        child: PfDialogue(
          scrollable: true,
          title: const Text('Ancien joueur'),
          content: TextField(
            key: const Key('history-former-player-name'),
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Prénom et nom',
            ),
            onSubmitted: (value) => Navigator.pop(dialogContext, value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: const Text('Ajouter'),
            ),
          ],
        ),
      ),
    );
    final clean = name?.trim() ?? '';
    if (clean.length < 2 || !mounted) return;
    _placeFormer(clean);
  }

  void _placeFormer(String clean) {
    final player = HistoryPlayer.former(clean);
    setState(() {
      if (!_allPlayers.contains(player)) _extraPlayers.add(player);
      if (!_draft.present.contains(player)) {
        _draft = _draft.togglePresent(player);
      }
    });
  }

  Future<void> _save({required bool addAnother}) async {
    final context = _context;
    if (context == null || _saving) return;
    final draft = _draft.copyWith(
      opponent: _opponentController.text,
      address: _addressController.text,
    );
    final missing = draft.missingRequirement(context.lastAllowedDate);
    if (missing != null) {
      if (NouveauDesign.actif) {
        _signale(missing, adversaire: draft.opponent.trim().length < 2);
      } else {
        _showMessage(missing);
      }
      return;
    }

    setState(() => _saving = true);
    final container = ProviderScope.containerOf(this.context, listen: false);
    try {
      await container.read(historyEntryRepositoryProvider).addMatch(draft);
      // Le calendrier relit les archives au lieu d'attendre son cache.
      refreshHistoricalArchives(container);
      if (!mounted) return;
      _savedCount += 1;
      final opponent = draft.opponent.trim();
      if (!context.opponents.contains(opponent)) {
        _context = HistoryEntryContext(
          lastAllowedDate: context.lastAllowedDate,
          players: context.players,
          opponents: [...context.opponents, opponent],
        );
      }
      if (addAnother) {
        setState(() {
          _draft = draft.nextQuickEntry(context.lastAllowedDate);
          _opponentController.clear();
          _addressController.clear();
        });
        // Confirmation dans le formulaire plutôt qu'en bandeau : le bandeau
        // masquerait les boutons pendant qu'on enchaîne les matchs.
        ScaffoldMessenger.of(this.context).hideCurrentSnackBar();
        _lastSavedOpponent = opponent;
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      } else {
        _showMessage('Match contre $opponent ajouté à l’historique.');
        // pop et non maybePop : l'enregistrement est encore en cours ici, et
        // la garde ne laisse pas sortir pendant qu'on enregistre.
        Navigator.of(this.context).pop();
      }
    } catch (error) {
      if (mounted) _showMessage(humanizeError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Vrai si quelque chose a été saisi et pas encore enregistré. Les joueurs
  /// présents reportés d'un match au suivant ne comptent pas.
  bool _hasUnsavedInput() =>
      _opponentController.text.trim().isNotEmpty ||
      _addressController.text.trim().isNotEmpty ||
      _draft.scoreFor != 0 ||
      _draft.scoreAgainst != 0 ||
      _draft.goals.isNotEmpty ||
      _draft.manOfTheMatch != null;

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      hasChanges: _hasUnsavedInput,
      saving: _saving,
      confirm: NouveauDesign.actif ? nuitQuitte : confirmDiscardChanges,
      child: NouveauDesign.actif
          ? _nuit()
          : Scaffold(
              appBar: PfAppBar(title: const Text('Ajouter un match passé')),
              body: _body(context),
            ),
    );
  }

  void _signale(String manque, {required bool adversaire}) {
    setState(() => _manque = manque);
    final cible = adversaire ? _adversaireKey : _dateKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = cible.currentContext;
      if (c != null && c.mounted) {
        Scrollable.ensureVisible(
          c,
          alignment: .4,
          duration: NuitMouvement.dureeDe(c, const Duration(milliseconds: 250)),
        );
      }
    });
  }

  Future<void> _nuitAdversaire() async {
    final nom = await nuitListe<String>(
      context,
      titre: 'Contre qui\u00A0?',
      vide: 'Aucune équipe trouvée.',
      choix: [for (final n in _context!.opponents) NuitChoixListe(n, n)],
      ajoute: (_, saisi) async => saisi,
    );
    if (nom == null || !mounted) return;
    setState(() {
      _opponentController.text = nom;
      _manque = null;
    });
  }

  Future<void> _nuitDispositif() async {
    final choix = await nuitUnChoix<String?>(
      context,
      titre: 'Dispositif',
      valeur: _draft.formation,
      choix: [
        (null, 'Pas de composition'),
        for (final f in footballFormations) (f.code, f.code),
      ],
    );
    if (choix == null || choix.$1 == _draft.formation || !mounted) return;
    await _changeFormation(choix.$1);
  }

  Future<void> _nuitPoste(FootballFormationSlot slot, String poste) async {
    if (_draft.present.isEmpty) {
      nuitMot(context, 'Choisis d’abord les joueurs présents.');
      return;
    }
    final actuel = _titulaire(slot);
    final places = {
      for (final s in _draft.starters)
        if (s.player != actuel) s.player,
    };
    final choix = await nuitUnChoix<HistoryPlayer?>(
      context,
      titre: poste,
      valeur: actuel,
      choix: [
        (null, 'Personne'),
        for (final p in _draft.present)
          if (!places.contains(p)) (p, p.displayName),
      ],
    );
    if (choix != null && mounted) _place(slot, choix.$1);
  }

  /// Le même formulaire, les mêmes réglages, dans le nouveau design.
  Widget _nuit() {
    final pret = !_loading && _loadError == null && _context != null;
    return NuitPage(
      titre: 'Ajouter des matchs passés',
      surRetour: () => Navigator.maybePop(context),
      defilement: _scrollController,
      centre: !pret,
      bas: pret
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NuitBouton.rouge(
                  _saving ? 'Enregistrement…' : 'Enregistrer',
                  key: const Key('history-save'),
                  occupe: _saving,
                  onTap: () => _save(addAnother: false),
                ),
                const SizedBox(height: 8),
                NuitBouton.noir(
                  'Enregistrer et ajouter le suivant',
                  key: const Key('history-save-next'),
                  onTap: _saving ? null : () => _save(addAnother: true),
                ),
              ],
            )
          : null,
      enfants: _loading
          ? const [NuitSeule.attend()]
          : !pret
              ? [
                  NuitSeule(
                    ton: NuitTon.clair,
                    icone: NuitIcones.sansReseau,
                    titre: 'Chargement impossible',
                    texte: humanizeError(_loadError),
                    bouton: NuitBouton.noir('Réessayer', onTap: _load),
                  ),
                ]
              : _nuitCorps(),
    );
  }

  List<Widget> _nuitCorps() {
    final adversaire = _opponentController.text.trim();
    final date = _draft.date;
    final present = _draft.present;
    final formation = formationForCodeOrNull(_draft.formation);
    final dAbord = Padding(
      padding: NuitBulle.dans,
      child: Text(
        'Choisis d’abord les joueurs présents.',
        style: NuitTexte.texte,
      ),
    );
    final fauteAdversaire = _manque != null && adversaire.length < 2;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
        child: Text(
          _lastSavedOpponent == null
              ? 'Seuls l’adversaire, la date et le score sont obligatoires.'
              : 'Match contre $_lastSavedOpponent ajouté. Au suivant\u00A0: '
                  'mêmes joueurs, une semaine plus tard.',
          style: NuitTexte.texte.enGris,
        ),
      ),
      NuitBoutonPage(
        'Importer plusieurs matchs depuis un fichier',
        dehors: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const HistoryImportPage()),
        ),
      ),
      NuitBulle(
        titre: 'Match',
        teinte: NuitTeinte.marine,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NuitChoix(
                    key: _adversaireKey,
                    nom: 'Adversaire',
                    valeur: adversaire,
                    erreur: fauteAdversaire ? _manque : null,
                    onTap: _nuitAdversaire,
                  ),
                  const SizedBox(height: 8),
                  NuitChoix(
                    key: _dateKey,
                    nom: 'Date',
                    valeur: date == null
                        ? null
                        : nuitMajuscule(nuitJourSemaine(date)),
                    icone: NuitIcones.calendarMonth,
                    erreur: fauteAdversaire ? null : _manque,
                    onTap: () async {
                      await _pickDate();
                      if (mounted) setState(() => _manque = null);
                    },
                  ),
                ],
              ),
            ),
            NuitTuiles<bool>(
              choix: const [(true, 'Domicile'), (false, 'Extérieur')],
              valeur: _draft.isHome,
              onChange: (v) => _update((d) => d.copyWith(isHome: v)),
            ),
            NuitTuiles<bool>(
              choix: const [(false, 'Championnat'), (true, 'Amical')],
              valeur: _draft.isFriendly,
              onChange: (v) => _update((d) => d.copyWith(isFriendly: v)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
              child: NuitAdresse(
                nom: 'Lieu, facultatif',
                controleur: _addressController,
              ),
            ),
          ],
        ),
      ),
      NuitBulle(
        titre: 'Score',
        teinte: NuitTeinte.marine,
        child: NuitScorePasse(
          club: ClubIdentity.name,
          adversaire: adversaire.isEmpty ? 'Adversaire' : adversaire,
          pour: _draft.scoreFor,
          contre: _draft.scoreAgainst,
          onPour: (v) => _update((d) => d.setScoreFor(v)),
          onContre: (v) => _update((d) => d.copyWith(scoreAgainst: v)),
        ),
      ),
      NuitBulle(
        titre: present.isEmpty
            ? 'Joueurs présents'
            : 'Joueurs présents, ${present.length}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NuitTetes(
              joueurs: _allPlayers,
              choisi: present.contains,
              cle: 'history-present',
              onTap: (p) => _update((d) => d.togglePresent(p)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: NuitBouton.noir(
                'Ancien joueur',
                icone: NuitIcones.ajouter,
                onTap: _addFormerPlayer,
              ),
            ),
          ],
        ),
      ),
      if (_draft.scoreFor > 0)
        NuitBulle(
          titre: 'Buteurs, ${_draft.assignedGoals} sur ${_draft.scoreFor}',
          teinte: NuitTeinte.vert,
          child: present.isEmpty
              ? dAbord
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    NuitLignes([
                      for (final p in present)
                        NuitLigneCompteur(
                          nom: p.displayName,
                          avant: tetePassee(p, 42),
                          compteur: NuitCompteur(
                            nom: p.displayName,
                            valeur: _draft.goals[p.key] ?? 0,
                            max: _draft.assignedGoals >= _draft.scoreFor
                                ? _draft.goals[p.key] ?? 0
                                : 99,
                            plusKey: ValueKey('history-goals-plus-${p.key}'),
                            onChange: (v) => _update((d) => d.setGoals(p, v)),
                          ),
                        ),
                    ]),
                    const NuitPrecision(
                      'Tu peux laisser un but sans buteur\u00A0: contre son '
                      'camp, oubli…',
                      haut: 10,
                    ),
                  ],
                ),
        ),
      NuitBulle(
        titre: 'Homme du match',
        child: present.isEmpty
            ? dAbord
            : NuitTetes(
                joueurs: present,
                un: true,
                cle: 'history-motm',
                choisi: (p) => p == _draft.manOfTheMatch,
                onTap: (p) => _update(
                  (d) => p == d.manOfTheMatch
                      ? d.copyWith(clearManOfTheMatch: true)
                      : d.copyWith(manOfTheMatch: p),
                ),
              ),
      ),
      NuitBullePliable(
        titre: 'Composition, facultatif',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: NuitChoix(
                nom: 'Dispositif',
                valeur: formation?.code ?? 'Pas de composition',
                onTap: _nuitDispositif,
              ),
            ),
            if (formation != null) ...[
              NuitLignes([
                for (final slot in formation.slots)
                  NuitLigne(
                    key: ValueKey('history-slot-${slot.label}'),
                    nom: nomDuPoste(slot.label, formation),
                    etat: _titulaire(slot)?.displayName ?? 'Choisir',
                    onTap: () =>
                        _nuitPoste(slot, nomDuPoste(slot.label, formation)),
                  ),
              ]),
              const NuitPrecision(
                'Les présents qui ne sont pas placés seront sur le banc.',
                haut: 10,
              ),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _body(BuildContext context) {
    if (_loading) return const Center(child: PfProgressIndicator());
    final entryContext = _context;
    if (_loadError != null || entryContext == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(humanizeError(_loadError), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }

    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text(
                'Seuls l’adversaire, la date et le score sont obligatoires. '
                'Le reste peut être complété si tu t’en souviens.',
                style: theme.textTheme.bodySmall,
              ),
              if (_savedCount > 0) ...[
                const SizedBox(height: 8),
                Text(
                  [
                    if (_lastSavedOpponent != null)
                      'Match contre $_lastSavedOpponent ajouté. Au suivant : '
                          'même effectif, une semaine plus tard.',
                    _savedCount == 1
                        ? '1 match ajouté pendant cette saisie.'
                        : '$_savedCount matchs ajoutés pendant cette saisie.',
                  ].join(' '),
                  key: const Key('history-saved-count'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton(
                key: const Key('history-open-import'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const HistoryImportPage(),
                  ),
                ),
                child:
                    const Text('Importer plusieurs matchs depuis un fichier'),
              ),
              const SizedBox(height: 12),
              _section(theme, 'Affiche', _posterFields(entryContext)),
              _section(theme, 'Score', [_scoreRow(theme)]),
              _section(theme, 'Joueurs présents', _presentFields(theme)),
              if (_draft.scoreFor > 0)
                _section(theme, 'Buteurs', _scorerFields(theme)),
              _section(theme, 'Homme du match', _motmFields(theme)),
              _compositionSection(theme),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  key: const Key('history-save'),
                  onPressed: _saving ? null : () => _save(addAnother: false),
                  child: Text(_saving ? 'Enregistrement…' : 'Enregistrer'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const Key('history-save-next'),
                  onPressed: _saving ? null : () => _save(addAnother: true),
                  child: const Text('Enregistrer et ajouter le suivant'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _section(ThemeData theme, String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  List<Widget> _posterFields(HistoryEntryContext entryContext) {
    final date = _draft.date;
    return [
      RawAutocomplete<String>(
        textEditingController: _opponentController,
        focusNode: _opponentFocus,
        optionsBuilder: (value) {
          final query = value.text.trim();
          // La liste s'ouvre dès l'appui, comme pour un match à venir.
          if (query.isEmpty) return entryContext.opponents.take(8);
          return entryContext.opponents
              .where((name) => nameContains(name, query))
              .take(8);
        },
        fieldViewBuilder: (context, controller, focusNode, onSubmit) {
          return TextField(
            key: const Key('history-opponent'),
            controller: controller,
            focusNode: focusNode,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Adversaire',
            ),
            onSubmitted: (_) => onSubmit(),
          );
        },
        optionsViewBuilder: (context, onSelected, options) {
          return Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxHeight: 240, maxWidth: 360),
                child: ListView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  children: [
                    for (final option in options)
                      ListTile(
                        title: Text(option),
                        onTap: () => onSelected(option),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        key: const Key('history-date'),
        onPressed: _pickDate,
        child: Text(date == null ? 'Choisir la date' : _formatDate(date)),
      ),
      const SizedBox(height: 12),
      Row(
        key: const Key('history-home'),
        children: [
          Expanded(
            child: MatchChoiceButton(
              label: 'Domicile',
              selected: _draft.isHome,
              enabled: true,
              onPressed: () => _update((d) => d.copyWith(isHome: true)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: MatchChoiceButton(
              label: 'Extérieur',
              selected: !_draft.isHome,
              enabled: true,
              onPressed: () => _update((d) => d.copyWith(isHome: false)),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        key: const Key('history-type'),
        children: [
          Expanded(
            child: MatchChoiceButton(
              label: 'Championnat',
              selected: !_draft.isFriendly,
              enabled: true,
              onPressed: () => _update((d) => d.copyWith(isFriendly: false)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: MatchChoiceButton(
              label: 'Amical',
              selected: _draft.isFriendly,
              enabled: true,
              onPressed: () => _update((d) => d.copyWith(isFriendly: true)),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      TextField(
        key: const Key('history-address'),
        controller: _addressController,
        decoration: const InputDecoration(
          labelText: 'Lieu (facultatif)',
        ),
      ),
    ];
  }

  Widget _scoreRow(ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: _Stepper(
            key: const Key('history-score-for'),
            label: ClubIdentity.shortName,
            value: _draft.scoreFor,
            onChanged: (value) => _update((d) => d.setScoreFor(value)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text('–', style: theme.textTheme.headlineSmall),
        ),
        Expanded(
          child: _Stepper(
            key: const Key('history-score-against'),
            label: 'Adversaire',
            value: _draft.scoreAgainst,
            onChanged: (value) =>
                _update((d) => d.copyWith(scoreAgainst: value.clamp(0, 99))),
          ),
        ),
      ],
    );
  }

  List<Widget> _presentFields(ThemeData theme) {
    final players = _allPlayers;
    return [
      Text(
        'Touche les joueurs qui étaient là.',
        style: theme.textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final player in players)
            FilterChip(
              key: ValueKey('history-present-${player.key}'),
              label: Text(player.displayName),
              selected: _draft.present.contains(player),
              onSelected: (_) => _update((d) => d.togglePresent(player)),
            ),
          ActionChip(
            key: const Key('history-add-former'),
            label: const Text('Ancien joueur'),
            onPressed: _addFormerPlayer,
          ),
        ],
      ),
      if (_draft.present.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          '${_draft.present.length} présent${_draft.present.length > 1 ? 's' : ''}',
          style: theme.textTheme.bodySmall,
        ),
      ],
    ];
  }

  List<Widget> _scorerFields(ThemeData theme) {
    if (_draft.present.isEmpty) {
      return [
        Text(
          'Coche d’abord les joueurs présents pour choisir les buteurs.',
          style: theme.textTheme.bodySmall,
        ),
      ];
    }
    return [
      Text(
        'Buts attribués : ${_draft.assignedGoals} sur ${_draft.scoreFor}. '
        'Tu peux en laisser sans buteur (contre son camp, oubli…).',
        style: theme.textTheme.bodySmall,
      ),
      const SizedBox(height: 4),
      for (final player in _draft.present)
        Row(
          key: ValueKey('history-goals-${player.key}'),
          children: [
            Expanded(child: Text(player.displayName)),
            IconButton.outlined(
              icon: const Icon(Icons.remove),
              tooltip: 'Retirer',
              onPressed: (_draft.goals[player.key] ?? 0) == 0
                  ? null
                  : () => _update(
                        (d) =>
                            d.setGoals(player, (d.goals[player.key] ?? 0) - 1),
                      ),
            ),
            SizedBox(
              width: 24,
              child: Text(
                '${_draft.goals[player.key] ?? 0}',
                textAlign: TextAlign.center,
              ),
            ),
            IconButton.outlined(
              key: ValueKey('history-goals-plus-${player.key}'),
              icon: const Icon(Icons.add),
              tooltip: 'Ajouter',
              onPressed: _draft.assignedGoals >= _draft.scoreFor
                  ? null
                  : () => _update(
                        (d) =>
                            d.setGoals(player, (d.goals[player.key] ?? 0) + 1),
                      ),
            ),
          ],
        ),
    ];
  }

  List<Widget> _motmFields(ThemeData theme) {
    if (_draft.present.isEmpty) {
      return [
        Text(
          'Coche d’abord les joueurs présents.',
          style: theme.textTheme.bodySmall,
        ),
      ];
    }
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final player in _draft.present)
            ChoiceChip(
              key: ValueKey('history-motm-${player.key}'),
              label: Text(player.displayName),
              selected: _draft.manOfTheMatch == player,
              onSelected: (selected) => _update(
                (d) => selected
                    ? d.copyWith(manOfTheMatch: player)
                    : d.copyWith(clearManOfTheMatch: true),
              ),
            ),
        ],
      ),
    ];
  }

  Widget _compositionSection(ThemeData theme) {
    final formation = formationForCodeOrNull(_draft.formation);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        key: const Key('history-composition'),
        title: Text('Composition', style: theme.textTheme.titleMedium),
        subtitle: const Text('Facultatif : les titulaires et leur poste.'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          if (_draft.present.isEmpty)
            Text(
              'Coche d’abord les joueurs présents.',
              style: theme.textTheme.bodySmall,
            )
          else ...[
            KeyedSubtree(
              key: ValueKey('history-formation-reset-$_formationResets'),
              child: DropdownButtonFormField<String?>(
                key: const Key('history-formation'),
                initialValue: formation?.code,
                decoration: const InputDecoration(labelText: 'Dispositif'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Pas de composition'),
                  ),
                  for (final option in footballFormations)
                    DropdownMenuItem<String?>(
                      value: option.code,
                      child: Text(option.code),
                    ),
                ],
                onChanged: (code) => _changeFormation(code),
              ),
            ),
            if (formation != null) ...[
              const SizedBox(height: 8),
              Text(
                'Les présents qui ne sont pas placés seront sur le banc.',
                style: theme.textTheme.bodySmall,
              ),
              for (final slot in formation.slots) _slotRow(slot),
            ],
          ],
        ],
      ),
    );
  }

  HistoryPlayer? _titulaire(FootballFormationSlot slot) => _draft.starters
      .where((starter) => starter.slotLabel == slot.label)
      .map((starter) => starter.player)
      .firstOrNull;

  void _place(FootballFormationSlot slot, HistoryPlayer? player) => _update(
        (d) => d.placeStarter(
          slotLabel: slot.label,
          xPct: slot.position.dx * 100,
          yPct: slot.position.dy * 100,
          player: player,
        ),
      );

  Widget _slotRow(FootballFormationSlot slot) {
    final current = _titulaire(slot);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          SizedBox(width: 48, child: Text(slot.label)),
          Expanded(
            child: DropdownButton<HistoryPlayer?>(
              key: ValueKey('history-slot-${slot.label}'),
              isExpanded: true,
              value: current,
              hint: const Text('—'),
              items: [
                const DropdownMenuItem<HistoryPlayer?>(
                  value: null,
                  child: Text('—'),
                ),
                for (final player in _draft.present)
                  DropdownMenuItem<HistoryPlayer?>(
                    value: player,
                    child: Text(player.displayName),
                  ),
              ],
              onChanged: (player) => _place(slot, player),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall,
          overflow: TextOverflow.ellipsis,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.outlined(
              icon: const Icon(Icons.remove),
              tooltip: 'Retirer',
              onPressed: value <= 0 ? null : () => onChanged(value - 1),
            ),
            // Petit téléphone : le score rétrécit, les boutons restent entiers.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('$value', style: theme.textTheme.headlineSmall),
              ),
            ),
            IconButton.outlined(
              icon: const Icon(Icons.add),
              tooltip: 'Ajouter',
              onPressed: value >= 99 ? null : () => onChanged(value + 1),
            ),
          ],
        ),
      ],
    );
  }
}

String _formatDate(DateTime date) {
  const days = [
    'lundi',
    'mardi',
    'mercredi',
    'jeudi',
    'vendredi',
    'samedi',
    'dimanche'
  ];
  const months = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];
  return '${days[date.weekday - 1]} ${AppFormats.dayOfMonth(date.day)} ${months[date.month - 1]} ${date.year}';
}
