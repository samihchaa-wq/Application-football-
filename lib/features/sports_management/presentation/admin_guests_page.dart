import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/sports_management/data/guest_players_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/admin_match_selection.dart';
import 'package:petit_filet/features/sports_management/domain/guest_player_models.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';

class AdminGuestsPage extends ConsumerStatefulWidget {
  const AdminGuestsPage({super.key, this.initialMatchId});

  /// Quand fourni (ouverture depuis un match), la page se cale d'emblée sur ce
  /// match au lieu du premier match à venir.
  final String? initialMatchId;

  @override
  ConsumerState<AdminGuestsPage> createState() => _AdminGuestsPageState();
}

class _AdminGuestsPageState extends ConsumerState<AdminGuestsPage> {
  List<AdminSportMatch> _matches = const [];
  String? _selectedMatchId;
  GuestCatalog _catalog = const GuestCatalog(guests: []);
  MatchGuests? _matchGuests;
  bool _showArchived = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedMatchId = widget.initialMatchId;
    Future.microtask(_loadMatches);
  }

  Future<void> _loadMatches() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final matches = await ref
          .read(sportWaitlistRepositoryProvider)
          .fetchUpcomingMatches();
      if (!mounted) return;
      final selected = _selectedMatchId != null &&
              matches.any((match) => match.id == _selectedMatchId)
          ? _selectedMatchId
          : defaultAdminMatchId(matches);
      setState(() {
        _matches = matches;
        _selectedMatchId = selected;
        _loading = false;
      });
      if (selected != null) await _loadData(selected);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = humanizeError(error);
      });
    }
  }

  Future<void> _loadData(String matchId) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ref.read(guestPlayersRepositoryProvider);
      final results = await Future.wait<Object>([
        repository.fetchCatalog(includeArchived: true),
        repository.fetchMatchGuests(matchId),
      ]);
      if (!mounted || _selectedMatchId != matchId) return;
      setState(() {
        _catalog = results[0] as GuestCatalog;
        _matchGuests = results[1] as MatchGuests;
      });
    } catch (error) {
      if (mounted) setState(() => _error = humanizeError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addExisting(GuestPlayer guest) async {
    final matchId = _selectedMatchId;
    if (matchId == null || _busy) return;
    setState(() => _busy = true);
    try {
      final matchGuests =
          await ref.read(guestPlayersRepositoryProvider).addExistingGuest(
                matchId: matchId,
                guestPlayerId: guest.id,
                reason: 'Ajout depuis le catalogue Flutter',
              );
      if (!mounted) return;
      setState(() => _matchGuests = matchGuests);
      _showMessage('${guest.displayName} ajouté au match.');
    } catch (error) {
      if (mounted) _showMessage(humanizeError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createAndAdd() async {
    final matchId = _selectedMatchId;
    if (matchId == null || _busy) return;
    final input = await nuitFeuilleLibre<_NewGuestInput>(
      context,
      contenu: (_) => const _CreeInviteNuit(),
    );
    if (input != null) await _cree(matchId, input);
    return;
  }

  Future<void> _cree(String matchId, _NewGuestInput input) async {
    setState(() => _busy = true);
    try {
      final repository = ref.read(guestPlayersRepositoryProvider);
      final matchGuests = await repository.createAndAddGuest(
        matchId: matchId,
        firstName: input.firstName,
        lastName: input.lastName,
        isGoalkeeper: input.isGoalkeeper,
        reason: 'Création d’un invité',
      );
      final catalog = await repository.fetchCatalog(includeArchived: true);
      if (!mounted) return;
      setState(() {
        _matchGuests = matchGuests;
        _catalog = catalog;
      });
      _showMessage(
        '${[
          input.firstName,
          if (input.lastName.isNotEmpty) input.lastName,
        ].join(' ')} ajouté au match.',
      );
    } catch (error) {
      if (mounted) _showMessage(humanizeError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(MatchGuestParticipant guest) async {
    final matchId = _selectedMatchId;
    if (matchId == null || _busy) return;
    final confirmed = await nuitQuestion(
      context,
      titre: 'Retirer cet invité du match\u00A0?',
      texte: '${guest.displayName} quitte la composition en cours. '
          'Celles déjà publiées ne changent pas.',
      oui: 'Retirer du match',
    );
    if (!confirmed) return;

    setState(() => _busy = true);
    try {
      final matchGuests =
          await ref.read(guestPlayersRepositoryProvider).removeGuest(
                matchId: matchId,
                participantId: guest.participantId,
                reason: 'Retrait d’un invité',
              );
      if (!mounted) return;
      setState(() => _matchGuests = matchGuests);
      _showMessage('${guest.displayName} retiré du match.');
    } catch (error) {
      if (mounted) _showMessage(humanizeError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setArchived(GuestPlayer guest, bool archived) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final catalog =
          await ref.read(guestPlayersRepositoryProvider).setArchived(
                guestPlayerId: guest.id,
                archived: archived,
                reason: archived
                    ? 'Archivage d’un invité'
                    : 'Restauration d’un invité',
              );
      if (!mounted) return;
      setState(() => _catalog = catalog);
      _showMessage(
        archived
            ? '${guest.displayName} archivé.'
            : '${guest.displayName} restauré.',
      );
    } catch (error) {
      if (mounted) _showMessage(humanizeError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickGuestPhoto(GuestPlayer guest) async {
    if (_busy) return;
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final ext = file.name.contains('.') ? file.name.split('.').last : 'jpg';
    setState(() => _busy = true);
    try {
      final repo = ref.read(guestPlayersRepositoryProvider);
      await repo.uploadGuestPhoto(
        guestPlayerId: guest.id,
        bytes: bytes,
        fileExt: ext,
      );
      final catalog = await repo.fetchCatalog(includeArchived: true);
      // La liste des invités du match affiche la même pastille : sans ce
      // rechargement, l'invité y garderait ses initiales jusqu'au prochain
      // passage sur l'écran.
      final matchId = _selectedMatchId;
      final matchGuests =
          matchId == null ? null : await repo.fetchMatchGuests(matchId);
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        if (matchGuests != null) _matchGuests = matchGuests;
      });
      _showMessage('Photo de ${guest.displayName} mise à jour.');
    } catch (error) {
      if (mounted) _showMessage(humanizeError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _choisisMatch(String value) {
    setState(() {
      _selectedMatchId = value;
      _matchGuests = null;
    });
    _loadData(value);
  }

  Future<void> _demandeMatch() async {
    if (_busy) return;
    final choix = await nuitChoisis<String>(
      context,
      titre: 'Quel match\u00A0?',
      valeur: _selectedMatchId,
      choix: [
        for (final m in _matches)
          (valeur: m.id, nom: m.title, dit: _quandNuit(m.kickoffAt)),
      ],
    );
    if (choix == null || !mounted || choix.valeur == _selectedMatchId) return;
    _choisisMatch(choix.valeur);
  }

  Future<void> _optionsNuit(GuestPlayer guest) async {
    final fait = await nuitFeuille<String>(
      context,
      titre: guest.displayName,
      contenu: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NuitBouton.noir(
            'Changer la photo',
            icone: NuitIcones.photo,
            onTap: () => Navigator.pop(context, 'photo'),
          ),
          const SizedBox(height: 8),
          NuitBouton.noir(
            'Archiver',
            onTap: () => Navigator.pop(context, 'archive'),
          ),
          const SizedBox(height: 8),
          NuitBouton.noir('Fermer', onTap: () => Navigator.pop(context)),
        ],
      ),
    );
    if (!mounted) return;
    if (fait == 'photo') await _pickGuestPhoto(guest);
    if (fait == 'archive') await _setArchived(guest, true);
  }

  Widget _photo(String? url, String prenom, String nom, bool gardien) =>
      ExcludeSemantics(
        child: PlayerAvatar(
          photoUrl: url,
          isGoalkeeper: gardien,
          size: 46,
          fallbackScale: 1,
        ),
      );

  Widget _nuit() {
    final match = _matches.where((m) => m.id == _selectedMatchId).firstOrNull;
    if (match == null) {
      return NuitPage(
        titre: 'Invités',
        centre: true,
        enfants: [
          if (_loading)
            const PfDelayedReveal(child: NuitSeule.attend())
          else if (_error != null)
            NuitPanne(texte: _error!, surReessaie: _loadMatches)
          else
            const NuitSeule(
              ton: NuitTon.clair,
              icone: NuitIcones.calendarMonth,
              titre: 'Aucun match à venir',
              texte: 'Crée un match pour y ajouter un invité.',
            ),
        ],
      );
    }
    final presents = _matchGuests?.guests;
    final deja = {for (final g in presents ?? const []) g.guestPlayerId};
    final catalogue = _showArchived ? _catalog.guests : _catalog.active;
    return NuitPage(
      titre: 'Invités',
      surTire: _loadMatches,
      bas: NuitBouton.rouge('Créer un invité', onTap: _createAndAdd),
      enfants: [
        NuitBulle(
          teinte: NuitTeinte.marine,
          child: NuitLigne(
            nom: match.title,
            dit: _quandNuit(match.kickoffAt),
            onTap: _demandeMatch,
          ),
        ),
        if (_error != null)
          NuitAvis(
            texte: _error!,
            dessous: NuitBouton.noir(
              'Réessayer',
              occupe: _busy,
              onTap: () => _loadData(match.id),
            ),
          ),
        NuitBulle(
          titre: 'Invités du match',
          teinte: NuitTeinte.vert,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (presents == null)
                Padding(
                  padding: const EdgeInsets.all(NuitMesures.marge),
                  child: _error == null
                      ? const Center(child: NuitAttend(taille: 24))
                      : const SizedBox.shrink(),
                )
              else if (presents.isEmpty)
                Padding(
                  padding: NuitBulle.dans,
                  child: Text(
                    'Aucun invité ajouté à ce match.',
                    style: NuitTexte.texte,
                  ),
                )
              else
                NuitLignes([
                  for (final g in presents)
                    NuitLigneBoutons(
                      avant: _photo(
                        g.photoUrl,
                        g.firstName,
                        g.lastName,
                        g.isGoalkeeper,
                      ),
                      nom: g.displayName,
                      dit: switch (g.selectionStatus) {
                        'starter' => 'Titulaire',
                        'substitute' => 'Banc',
                        _ => 'À placer dans la composition',
                      },
                      boutons: [
                        NuitBoutonLigne(
                          'Retirer',
                          lecture: 'Retirer ${g.displayName}',
                          onTap: () => _remove(g),
                        ),
                      ],
                    ),
                ]),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  NuitMesures.marge,
                  presents?.isNotEmpty ?? false ? 4 : 0,
                  NuitMesures.marge,
                  NuitMesures.marge,
                ),
                child: NuitBouton.noir(
                  'Ouvrir la composition',
                  onTap: () => context.push(
                    '/matches/${match.id}/composition?step=composition',
                  ),
                ),
              ),
            ],
          ),
        ),
        NuitBulle(
          titre: 'Déjà venus',
          child: NuitLignes([
            if (catalogue.isEmpty)
              Padding(
                padding: NuitBulle.dans,
                child: Text(
                  'Aucun invité pour l’instant.',
                  style: NuitTexte.texte,
                ),
              ),
            for (final g in catalogue)
              NuitLigneBoutons(
                avant: _photo(
                  g.photoUrl,
                  g.firstName,
                  g.lastName,
                  g.isGoalkeeper,
                ),
                nom: g.displayName,
                dit: !g.isGoalkeeper && g.isReusable
                    ? null
                    : [
                        if (g.isGoalkeeper) 'Gardien',
                        if (!g.isReusable) 'Archivé',
                      ].join(' · '),
                boutons: [
                  if (!g.isReusable)
                    NuitBoutonLigne(
                      'Restaurer',
                      lecture: 'Restaurer ${g.displayName}',
                      onTap: () => _setArchived(g, false),
                    )
                  else ...[
                    if (presents != null && !deja.contains(g.id))
                      NuitBoutonLigne(
                        'Ajouter',
                        lecture: 'Ajouter ${g.displayName}',
                        onTap: () => _addExisting(g),
                      ),
                    NuitBoutonLigne(
                      'Options de ${g.displayName}',
                      icone: NuitIcones.plusDe,
                      onTap: () => _optionsNuit(g),
                    ),
                  ],
                ],
              ),
            if (_catalog.archived.isNotEmpty)
              NuitInterrupteur(
                texte: 'Montrer les invités archivés',
                marge: NuitMesures.marge,
                serre: true,
                valeur: _showArchived,
                onChange: (v) => setState(() => _showArchived = v),
              ),
          ]),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

class _NewGuestInput {
  const _NewGuestInput({
    required this.firstName,
    required this.lastName,
    required this.isGoalkeeper,
  });

  final String firstName;
  final String lastName;
  final bool isGoalkeeper;
}

/// « 10 janvier, 10h00 »
String _quandNuit(DateTime value) {
  final d = value.toClub();
  return '${nuitJourEnMots(d)}, ${d.hour}h${d.minute.toString().padLeft(2, '0')}';
}

class _CreeInviteNuit extends StatefulWidget {
  const _CreeInviteNuit();

  @override
  State<_CreeInviteNuit> createState() => _CreeInviteNuitState();
}

class _CreeInviteNuitState extends State<_CreeInviteNuit> {
  final _prenom = TextEditingController();
  final _nom = TextEditingController();
  bool _gardien = false;
  String? _erreur;

  @override
  void dispose() {
    _prenom.dispose();
    _nom.dispose();
    super.dispose();
  }

  void _valide() {
    final prenom = _prenom.text.trim();
    if (prenom.isEmpty) {
      setState(() => _erreur = 'Le prénom est obligatoire.');
      return;
    }
    Navigator.pop(
      context,
      _NewGuestInput(
        firstName: prenom,
        lastName: _nom.text.trim(),
        isGoalkeeper: _gardien,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            namesRoute: true,
            child: Text('Créer un invité', style: NuitTexte.grand),
          ),
          const SizedBox(height: 14),
          NuitChamp(
            nom: 'Prénom',
            controleur: _prenom,
            max: 80,
            autofocus: true,
            erreur: _erreur,
            majuscules: TextCapitalization.words,
          ),
          const SizedBox(height: 14),
          NuitChamp(
            nom: 'Nom, facultatif',
            controleur: _nom,
            max: 80,
            majuscules: TextCapitalization.words,
          ),
          const SizedBox(height: 14),
          NuitInterrupteur(
            texte: 'Gardien',
            valeur: _gardien,
            onChange: (v) => setState(() => _gardien = v),
          ),
          const SizedBox(height: 20),
          NuitDuo(
            NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
            NuitBouton.rouge('Créer et ajouter', onTap: _valide),
          ),
        ],
      );
}
