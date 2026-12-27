import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/widgets/player_photo_mode_picker.dart';
import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/core/widgets/dispose_with.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/photo_crop_preview.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/theme/pf_button_styles.dart';

/// Effectif de la saison. Les membres du club y arrivent d'eux-mêmes quand
/// leur compte est validé ; on n'ajoute ici à la main que les joueurs qui n'ont
/// pas (encore) de compte.
class PlayersRegistryPage extends ConsumerWidget {
  const PlayersRegistryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seasonAsync = ref.watch(openSeasonIdProvider);

    return Scaffold(
      // Trois pages s'appelaient « Effectif » : celle-ci liste les joueurs de
      // la saison (dont ceux sans compte).
      appBar: PfAppBar(title: const Text('Joueurs de la saison')),
      body: seasonAsync.when(
        loading: () => const Center(child: PfProgressIndicator()),
        error: (error, _) => PfErrorRetry(
          message: humanizeError(error),
          onRetry: () => ref.invalidate(openSeasonIdProvider),
        ),
        data: (seasonId) {
          if (seasonId == null) {
            return const Center(
              child: PfEmptyState(
                icon: Icons.calendar_month_outlined,
                title: 'Aucune saison ouverte',
                message: 'Crée une saison dans Administration pour définir '
                    'ton effectif.',
              ),
            );
          }
          return _RosterList(seasonId: seasonId);
        },
      ),
    );
  }
}

class _RosterList extends ConsumerWidget {
  const _RosterList({required this.seasonId});

  final String seasonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rosterAsync = ref.watch(rosterProvider(seasonId));

    return rosterAsync.when(
      loading: () => const Center(child: PfProgressIndicator()),
      error: (error, _) => PfErrorRetry(
        message: humanizeError(error),
        onRetry: () => ref.invalidate(rosterProvider(seasonId)),
      ),
      data: (players) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(rosterProvider(seasonId));
          await ref.read(rosterProvider(seasonId).future);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () =>
                    _showPlayerDialog(context, ref, seasonId: seasonId),
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Ajouter un joueur sans compte'),
              ),
            ),
            const SizedBox(height: 12),
            if (players.isEmpty)
              const Card(
                child: PfEmptyState(
                  icon: Icons.groups_outlined,
                  title: 'Effectif vide',
                  compact: true,
                ),
              )
            else
              ...players.map(
                (player) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: PlayerAvatar(
                      photoUrl: player.photoUrl,
                      name: player.displayName,
                      lastName: player.lastName,
                      isGoalkeeper: player.isGoalkeeper,
                      size: 44,
                    ),
                    title: Text(rosterNames(players)[player.id]!),
                    subtitle: Text(
                      [
                        if (player.isCoach) 'Coach',
                        if (player.isGoalkeeper) 'Gardien',
                        player.linkedProfileId == null
                            ? 'Aucun compte lié'
                            : 'Lié à ${player.linkedProfileLabel ?? 'un compte'}',
                        // Le nom affiché vient du compte : on rappelle celui de
                        // la fiche quand il diffère, pour que l'admin retrouve
                        // le joueur qu'il a saisi.
                        if (player.displayName != player.rosterName)
                          'Fiche : ${player.rosterName}',
                        if (!player.isActive) 'Retiré de l’effectif',
                      ].join(' · '),
                    ),
                    trailing: PopupMenuButton<String>(
                      // Nom propre à la ligne : sinon le lecteur d'écran
                      // annonce « Afficher le menu » sur chaque joueur.
                      tooltip: 'Actions pour ${player.displayName}',
                      onSelected: (action) async {
                        final repo = ref.read(rosterRepositoryProvider);
                        try {
                          if (action == 'edit') {
                            await _showPlayerDialog(
                              context,
                              ref,
                              seasonId: seasonId,
                              existing: player,
                            );
                            return;
                          }
                          if (action == 'photo') {
                            await _chooseRosterPhoto(
                              context,
                              ref,
                              seasonId: seasonId,
                              player: player,
                            );
                            return;
                          }
                          if (action == 'link') {
                            await _showProfileLinkDialog(
                              context,
                              ref,
                              seasonId: seasonId,
                              player: player,
                              roster: players,
                            );
                            return;
                          }
                          if (action == 'unlink') {
                            final confirmed = await _confirmUnlink(
                              context,
                              player,
                            );
                            if (!confirmed) return;
                            await repo.setProfileLink(
                              seasonPlayerId: player.id,
                            );
                            ref.invalidate(rosterProvider(seasonId));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Liaison supprimée.'),
                                ),
                              );
                            }
                            return;
                          }
                          if (action == 'delete') {
                            final confirmed = await _confirmDelete(
                              context,
                              player,
                            );
                            if (!confirmed) return;
                            await repo.deletePlayer(player.id);
                          } else if (action == 'archive') {
                            await repo.setActive(id: player.id, active: false);
                          } else if (action == 'restore') {
                            await repo.setActive(id: player.id, active: true);
                          }
                          ref.invalidate(rosterProvider(seasonId));
                        } catch (error) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(humanizeError(error))),
                            );
                          }
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Modifier le joueur'),
                        ),
                        const PopupMenuItem(
                          value: 'photo',
                          child: Text('Changer la photo'),
                        ),
                        PopupMenuItem(
                          value: 'link',
                          child: Text(
                            player.linkedProfileId == null
                                ? 'Relier à un compte'
                                : 'Modifier la liaison',
                          ),
                        ),
                        if (player.linkedProfileId != null)
                          const PopupMenuItem(
                            value: 'unlink',
                            child: Text('Supprimer la liaison'),
                          ),
                        PopupMenuItem(
                          value: player.isActive ? 'archive' : 'restore',
                          child: Text(
                            player.isActive
                                ? 'Retirer de l’effectif'
                                : 'Remettre dans l’effectif',
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Supprimer'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Une photo unique partagée par toutes les tenues.
Future<void> _chooseRosterPhoto(
  BuildContext context,
  WidgetRef ref, {
  required String seasonId,
  required RosterPlayer player,
}) async {
  final choisi = await choosePlayerPhotoMode(
    context,
    current: PlayerPhotoMode.fromPhotoUrl(player.photoUrl),
  );
  if (choisi == null || !context.mounted) return;
  var mode = choisi;
  final file = await ImagePicker().pickImage(source: ImageSource.gallery);
  if (file == null) return;
  final bytes = await file.readAsBytes();
  if (!context.mounted) return;
  final cropped = await cropProfilePhoto(
    context,
    bytes,
    mode: mode,
    requireTransparent: mode == PlayerPhotoMode.player,
    isGoalkeeper: player.isGoalkeeper,
    surMode: (m) => mode = m,
  );
  if (cropped == null || !context.mounted) return;
  try {
    await ref.read(rosterRepositoryProvider).uploadPlayerPhoto(
          seasonPlayerId: player.id,
          linkedProfileId: player.linkedProfileId,
          bytes: cropped,
          fileExt: 'png',
          mode: mode,
        );
    ref.invalidate(rosterProvider(seasonId));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Photo de ${player.displayName} mise à jour.')),
      );
    }
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(humanizeError(error))));
    }
  }
}

Future<void> _showProfileLinkDialog(
  BuildContext context,
  WidgetRef ref, {
  required String seasonId,
  required RosterPlayer player,
  required List<RosterPlayer> roster,
}) async {
  final repo = ref.read(rosterRepositoryProvider);
  List<LinkableProfile> profiles;
  try {
    profiles = await repo.fetchLinkableProfiles();
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(humanizeError(error))));
    }
    return;
  }

  if (!context.mounted) return;
  final currentIsAvailable = profiles.any(
    (profile) => profile.id == player.linkedProfileId,
  );
  // Compte relié devenu inactif : absent de la liste, il serait détaché sans
  // prévenir. On le dit avant l'enregistrement.
  final currentIsInactive =
      player.linkedProfileId != null && !currentIsAvailable;
  var selectedProfileId =
      currentIsAvailable ? player.linkedProfileId ?? '' : '';
  var saving = false;
  String? error;
  final linkedPlayerByProfileId = <String, String>{
    for (final rosterPlayer in roster)
      if (rosterPlayer.linkedProfileId != null)
        rosterPlayer.linkedProfileId!: rosterNames(roster)[rosterPlayer.id]!,
  };
  final playerName = rosterNames(roster)[player.id] ?? player.displayName;
  final profileNames = linkableNames(profiles);

  Future<void> relie(String profileId) async {
    await repo.setProfileLink(
      seasonPlayerId: player.id,
      profileId: profileId.isEmpty ? null : profileId,
    );
    ref.invalidate(rosterProvider(seasonId));
  }

  if (NouveauDesign.actif) {
    String? dejaRelie(LinkableProfile p) {
      final autre = linkedPlayerByProfileId[p.id];
      return autre == null || autre == playerName ? null : autre;
    }

    final choix = await nuitChoisis<String>(
      context,
      titre: 'Relier à un compte',
      texte: [
        if (profiles.isEmpty)
          'Aucun compte à relier.'
        else
          'Choisis le compte de $playerName.',
        if (currentIsInactive) 'Le compte relié aujourd’hui n’est plus actif.',
        if (profiles.any((p) => dejaRelie(p) != null))
          'Un compte déjà relié à un autre joueur passera à celui-ci.',
      ].join(' '),
      valeur: selectedProfileId,
      choix: [
        if (player.linkedProfileId != null)
          (valeur: '', nom: 'Aucun compte', dit: null),
        for (final p in profiles)
          (
            valeur: p.id,
            nom: profileNames[p.id]!,
            dit: dejaRelie(p) != null
                ? 'Déjà relié à ${dejaRelie(p)}'
                : p.username.trim().isEmpty
                    ? null
                    : 'Identifiant : ${p.username}',
          ),
      ],
    );
    if (choix == null || choix.valeur == selectedProfileId) return;
    try {
      await relie(choix.valeur);
      if (!context.mounted) return;
      nuitMot(
        context,
        choix.valeur.isEmpty
            ? '$playerName n’est plus relié à un compte.'
            : '$playerName est relié à ${profileNames[choix.valeur]}.',
      );
    } catch (exception) {
      if (context.mounted) nuitMot(context, humanizeError(exception));
    }
    return;
  }

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => PfDialogue(
        title: Text('Relier $playerName'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Choisis le compte correspondant. Si le '
                'compte est déjà relié à un autre joueur, la liaison sera '
                'déplacée vers celui-ci.',
              ),
              if (currentIsInactive) ...[
                const SizedBox(height: 12),
                Text(
                  'Le compte actuellement relié n’est plus actif. Si tu '
                  'enregistres, ${player.displayName} sera détaché de ce '
                  'compte.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              if (profiles.isEmpty)
                const Text('Aucun compte actif disponible.')
              else
                DropdownButtonFormField<String>(
                  initialValue: selectedProfileId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Pronostiqueur'),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Aucune liaison'),
                    ),
                    ...profiles.map((profile) {
                      final linkedPlayer = linkedPlayerByProfileId[profile.id];
                      final suffix =
                          linkedPlayer == null || linkedPlayer == playerName
                              ? ''
                              : ' · actuellement lié à $linkedPlayer';
                      return DropdownMenuItem(
                        value: profile.id,
                        child: Text(
                          '${profileNames[profile.id]}$suffix',
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: saving
                      ? null
                      : (value) {
                          setState(() => selectedProfileId = value ?? '');
                        },
                ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: saving || profiles.isEmpty
                ? null
                : () async {
                    setState(() {
                      saving = true;
                      error = null;
                    });
                    try {
                      await relie(selectedProfileId);
                      if (dialogContext.mounted) closeWindow(dialogContext);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              selectedProfileId.isEmpty
                                  ? 'Liaison supprimée.'
                                  : 'Liaison enregistrée.',
                            ),
                          ),
                        );
                      }
                    } catch (exception) {
                      if (!dialogContext.mounted) return;
                      setState(() {
                        saving = false;
                        error = humanizeError(exception);
                      });
                    }
                  },
            child: saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: PfProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Enregistrer'),
          ),
        ],
      ),
    ),
  );
}

Future<bool> _confirmUnlink(BuildContext context, RosterPlayer player) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => PfDialogue(
          scrollable: true,
          title: const Text('Supprimer la liaison\u00A0?'),
          content: Text(
            '${player.displayName} ne sera plus relié au compte '
            '${player.linkedProfileLabel ?? 'sélectionné'}. Le joueur et les '
            'pronostics existants sont conservés.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              style: PfButtonStyles.danger,
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Supprimer la liaison'),
            ),
          ],
        ),
      ) ??
      false;
}

Future<bool> _confirmDelete(BuildContext context, RosterPlayer player) async {
  if (NouveauDesign.actif) {
    return nuitQuestion(
      context,
      titre: 'Supprimer ${player.displayName}\u00A0?',
      texte: 'Impossible s’il a déjà des matchs ou des statistiques : '
          'retire-le alors de l’effectif, rien n’est perdu.',
      oui: 'Supprimer le joueur',
    );
  }
  final typed = TextEditingController();
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => DisposeWith(
          onDispose: typed.dispose,
          child: StatefulBuilder(
            builder: (context, setState) {
              final matches = typed.text.trim().toLowerCase() ==
                  player.firstName.trim().toLowerCase();
              return PfDialogue(
                scrollable: true,
                title: Text('Supprimer ${player.displayName} ?'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Le joueur est retiré définitivement de l’effectif. '
                      'Impossible s’il a déjà des matchs ou des statistiques : '
                      'utilise alors «\u00A0Retirer de l’effectif\u00A0», qui ne '
                      'supprime rien.',
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: typed,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: 'Retape «\u00A0${player.firstName}\u00A0»',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Annuler'),
                  ),
                  FilledButton(
                    style: PfButtonStyles.danger,
                    onPressed: matches
                        ? () => Navigator.pop(dialogContext, true)
                        : null,
                    child: const Text('Supprimer'),
                  ),
                ],
              );
            },
          ),
        ),
      ) ??
      false;
}

Future<void> _showPlayerDialog(
  BuildContext context,
  WidgetRef ref, {
  required String seasonId,
  RosterPlayer? existing,
}) async {
  final firstName = TextEditingController(text: existing?.firstName ?? '');
  var isGoalkeeper = existing?.isGoalkeeper ?? false;
  var isCoach = existing?.isCoach ?? false;
  var saving = false;
  String? error;

  Future<void> enregistre(
      BuildContext dialogContext, StateSetter setState) async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (NouveauDesign.actif && firstName.text.trim().isEmpty) {
        setState(() {
          saving = false;
          error = 'Le prénom est obligatoire.';
        });
        return;
      }
      final repo = ref.read(rosterRepositoryProvider);
      if (existing == null) {
        // Même prénom déjà dans l'effectif : on prévient au
        // lieu de créer un doublon sans le dire.
        final typed = firstName.text.trim().toLowerCase();
        final roster = await ref.read(rosterProvider(seasonId).future);
        final clash = roster
            .any((player) => player.firstName.trim().toLowerCase() == typed);
        if (typed.isNotEmpty && clash) {
          setState(() {
            saving = false;
            error = NouveauDesign.actif
                ? 'Un joueur «\u00A0${firstName.text.trim()}\u00A0» '
                    'existe déjà. Ajoute une initiale, par '
                    'exemple «\u00A0${firstName.text.trim()} B.\u00A0».'
                : 'Un joueur «\u00A0${firstName.text.trim()}\u00A0» '
                    'existe déjà. Ajoute une initiale pour les '
                    'distinguer (par exemple '
                    '«\u00A0${firstName.text.trim()} M.\u00A0»).';
          });
          return;
        }
        await repo.addPlayer(
          seasonId: seasonId,
          firstName: firstName.text,
          isGoalkeeper: isGoalkeeper,
          isCoach: isCoach,
        );
      } else {
        await repo.updatePlayer(
          id: existing.id,
          firstName: firstName.text,
          isGoalkeeper: isGoalkeeper,
          isCoach: isCoach,
        );
      }
      ref.invalidate(rosterProvider(seasonId));
      if (dialogContext.mounted) closeWindow(dialogContext);
      if (NouveauDesign.actif && context.mounted) {
        nuitMot(
          context,
          existing == null
              ? '${firstName.text.trim()} ajouté à l’effectif.'
              : 'Joueur modifié.',
        );
      }
    } catch (exception) {
      if (!dialogContext.mounted) return;
      setState(() {
        saving = false;
        error = humanizeError(exception);
      });
    }
  }

  if (NouveauDesign.actif) {
    await nuitFeuilleLibre<void>(
      context,
      contenu: (dialogContext) => DisposeWith(
        onDispose: firstName.dispose,
        child: StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null
                    ? 'Ajouter un joueur sans compte'
                    : 'Modifier le joueur',
                style: NuitTexte.grand,
              ),
              if (existing == null) ...[
                const SizedBox(height: 8),
                Text(
                  'Pour un joueur qui n’utilise pas l’appli.',
                  style: NuitTexte.texte.enGris,
                ),
              ],
              const SizedBox(height: 14),
              NuitChamp(
                nom: 'Prénom',
                controleur: firstName,
                majuscules: TextCapitalization.words,
                max: 80,
                erreur: error,
                actif: !saving,
                autofocus: true,
              ),
              const SizedBox(height: 14),
              NuitInterrupteur(
                texte: 'Gardien',
                valeur: isGoalkeeper,
                onChange: saving
                    ? null
                    : (v) => setState(() {
                          isGoalkeeper = v;
                          if (v) isCoach = false;
                        }),
              ),
              const SizedBox(height: 4),
              NuitInterrupteur(
                texte: 'Coach',
                dit: 'Reste hors de la composition et de la liste d’attente.',
                valeur: isCoach,
                onChange: saving
                    ? null
                    : (v) => setState(() {
                          isCoach = v;
                          if (v) isGoalkeeper = false;
                        }),
              ),
              const SizedBox(height: 20),
              NuitDuo(
                NuitBouton.noir(
                  'Annuler',
                  onTap: saving ? null : () => Navigator.pop(dialogContext),
                ),
                NuitBouton.rouge(
                  existing == null ? 'Ajouter le joueur' : 'Enregistrer',
                  occupe: saving,
                  onTap: () => enregistre(dialogContext, setState),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => DisposeWith(
      onDispose: firstName.dispose,
      child: StatefulBuilder(
        builder: (context, setState) => PfDialogue(
          title: Text(existing == null ? 'Ajouter un joueur' : 'Modifier'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: firstName,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Prénom',
                    counterText: '',
                  ),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Gardien'),
                  value: isGoalkeeper,
                  onChanged: saving || isCoach
                      ? null
                      : (value) => setState(() => isGoalkeeper = value),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Coach'),
                  // Depuis le 15 septembre 2026, le coach est un membre comme
                  // les autres : il répond et apparaît dans l'effectif. Il reste
                  // seulement hors composition, liste d'attente et statistiques
                  // joueurs.
                  subtitle: const Text(
                    'Se déclare présent/absent, pronostique et vote comme les autres. '
                    'Reste hors composition et liste d’attente.',
                  ),
                  value: isCoach,
                  onChanged: saving
                      ? null
                      : (value) => setState(() {
                            isCoach = value;
                            if (value) isGoalkeeper = false;
                          }),
                ),
                if (error != null)
                  Text(
                    error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed:
                  saving ? null : () => enregistre(dialogContext, setState),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: PfProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Une action sur une fiche de l'effectif : `edit`, `photo`, `link`, `unlink`,
/// `archive`, `restore` ou `delete`. Vrai si la fiche n'existe plus.
Future<bool> actionJoueur(
  BuildContext context,
  WidgetRef ref,
  String action, {
  required String seasonId,
  required RosterPlayer player,
  required List<RosterPlayer> roster,
}) async {
  var fait = false;
  final repo = ref.read(rosterRepositoryProvider);
  try {
    if (action == 'edit') {
      await showRosterPlayerDialog(
        context,
        ref,
        seasonId: seasonId,
        existing: player,
      );
      return false;
    }
    if (action == 'photo') {
      await chooseRosterPhoto(
        context,
        ref,
        seasonId: seasonId,
        player: player,
      );
      return false;
    }
    if (action == 'link') {
      await _showProfileLinkDialog(
        context,
        ref,
        seasonId: seasonId,
        player: player,
        roster: roster,
      );
      return false;
    }
    if (action == 'unlink') {
      final confirmed = await _confirmUnlink(context, player);
      if (!confirmed) return false;
      await repo.setProfileLink(seasonPlayerId: player.id);
      ref.invalidate(rosterProvider(seasonId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Liaison supprimée.')),
        );
      }
      return false;
    }
    String? done;
    if (action == 'delete') {
      final confirmed = await _confirmDelete(context, player);
      if (!confirmed) return false;
      await repo.deletePlayer(player.id);
      fait = true;
      done = 'Joueur supprimé.';
    } else if (action == 'archive') {
      await repo.setActive(id: player.id, active: false);
      done = 'Joueur retiré de l’effectif.';
    } else if (action == 'restore') {
      await repo.setActive(id: player.id, active: true);
      done = 'Joueur remis dans l’effectif.';
    }
    ref.invalidate(rosterProvider(seasonId));
    if (done != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
    }
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(humanizeError(error))));
    }
  }

  return fait;
}

/// Actions d'administration d'une fiche de l'effectif. Réutilisé par l'onglet
/// Membres de l'administration.
class RosterPlayerMenu extends ConsumerWidget {
  const RosterPlayerMenu({
    super.key,
    required this.seasonId,
    required this.player,
    required this.roster,
    this.showTextLabel = false,
  });

  final String seasonId;
  final RosterPlayer player;
  final List<RosterPlayer> roster;
  final bool showTextLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      // Nom du joueur dans le libellé lu : « Modifier le joueur » seul ne
      // disait pas lequel.
      tooltip: 'Modifier ${player.displayName}',
      child: showTextLabel
          ? const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Text('Modifier'),
            )
          : null,
      onSelected: (action) => actionJoueur(
        context,
        ref,
        action,
        seasonId: seasonId,
        player: player,
        roster: roster,
      ),
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'edit', child: Text('Modifier le joueur')),
        const PopupMenuItem(value: 'photo', child: Text('Changer la photo')),
        PopupMenuItem(
          value: 'link',
          child: Text(
            player.linkedProfileId == null
                ? 'Relier à un compte'
                : 'Modifier la liaison',
          ),
        ),
        if (player.linkedProfileId != null)
          const PopupMenuItem(
            value: 'unlink',
            child: Text('Supprimer la liaison'),
          ),
        PopupMenuItem(
          value: player.isActive ? 'archive' : 'restore',
          child: Text(
            player.isActive
                ? 'Retirer de l’effectif'
                : 'Remettre dans l’effectif',
          ),
        ),
        const PopupMenuItem(value: 'delete', child: Text('Supprimer')),
      ],
    );
  }
}

/// Expose les actions d'origine depuis l'Administration reprise de l'application d'origine.
/// Elles réutilisent les mêmes dialogues et contrôles du dépôt commercial.
Future<void> showRosterPlayerDialog(
  BuildContext context,
  WidgetRef ref, {
  required String seasonId,
  RosterPlayer? existing,
}) =>
    _showPlayerDialog(context, ref, seasonId: seasonId, existing: existing);

Future<void> chooseRosterPhoto(
  BuildContext context,
  WidgetRef ref, {
  required String seasonId,
  required RosterPlayer player,
}) =>
    _chooseRosterPhoto(context, ref, seasonId: seasonId, player: player);
