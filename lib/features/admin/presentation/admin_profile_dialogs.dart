part of 'admin_page.dart';

class _ProfileValidationChoice {
  const _ProfileValidationChoice({
    required this.seasonPlayerId,
    required this.seasonId,
  });

  final String? seasonPlayerId;
  final String? seasonId;
}

class _HistoricalChoice {
  const _HistoricalChoice(this.historicalId);

  final int? historicalId;
}

/// La fiche saisie à l'avance qui porte le nom du nouveau membre, s'il n'y en
/// a qu'une. Sans elle, l'admin qui validait sans ouvrir la liste créait un
/// doublon : une fiche avec le compte, l'autre avec les présences et les stats.
RosterPlayer? _rosterPlayerNamedLike(
  AdminProfileItem profile,
  List<RosterPlayer> players,
) {
  final sameName = [
    for (final player in players)
      if (compareNames(player.fullName, profile.fullName) == 0 ||
          (player.lastName.trim().isEmpty &&
              compareNames(player.firstName, profile.firstName) == 0))
        player,
  ];
  return sameName.length == 1 ? sameName.single : null;
}

Future<_ProfileValidationChoice?> _askPlayerLink(
  BuildContext context,
  WidgetRef ref,
  AdminProfileItem profile,
) async {
  final rosterRepository = ref.read(rosterRepositoryProvider);
  String? seasonId;
  List<RosterPlayer> availablePlayers = const [];
  String? loadingError;

  try {
    seasonId = await rosterRepository.openSeasonId();
    if (seasonId != null) {
      final roster = await rosterRepository.fetchRoster(seasonId);
      availablePlayers = roster
          .where((player) => player.isActive && player.linkedProfileId == null)
          .toList();
    }
  } catch (error) {
    loadingError = humanizeError(error);
  }

  if (!context.mounted) return null;
  final suggestedPlayerId =
      _rosterPlayerNamedLike(profile, availablePlayers)?.id ?? '';
  var selectedPlayerId = suggestedPlayerId;

  return showDialog<_ProfileValidationChoice>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Valider ce membre'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Le membre rejoint automatiquement l’effectif de la saison. Si '
              'tu l’avais déjà saisi dans l’effectif avant son inscription, '
              'relie-le à sa fiche pour ne pas créer de doublon.',
            ),
            const SizedBox(height: 16),
            if (loadingError != null)
              Text(
                'Effectif indisponible : $loadingError\n'
                'Le compte peut quand même être validé.',
              )
            else if (seasonId == null || availablePlayers.isEmpty)
              const Text('Aucune fiche d’effectif sans compte à relier.')
            else
              DropdownButtonFormField<String>(
                initialValue: selectedPlayerId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Fiche déjà saisie (facultatif)',
                  helperText: selectedPlayerId.isNotEmpty &&
                          selectedPlayerId == suggestedPlayerId
                      ? 'Même nom : vérifie que c’est la bonne personne.'
                      : null,
                  helperMaxLines: 3,
                ),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text(
                      'Aucune : nouvelle fiche',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ...availablePlayers.map(
                    (player) => DropdownMenuItem(
                      value: player.id,
                      // Nom complet saisi par l'admin : avec le seul prénom,
                      // il reliait le compte au mauvais « Hugo ».
                      child: Text(
                        player.fullName.isEmpty
                            ? player.displayName
                            : capitalizePersonName(player.fullName),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (value) {
                  setState(() => selectedPlayerId = value ?? '');
                },
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              _ProfileValidationChoice(
                seasonPlayerId:
                    selectedPlayerId.isEmpty ? null : selectedPlayerId,
                seasonId: seasonId,
              ),
            ),
            child: const Text('Valider'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _resetPassword(
  BuildContext context,
  WidgetRef ref,
  AdminRepository repository,
  AdminProfileItem profile,
) async {
  final confirmed = await _confirm(
    context,
    'Réinitialiser le mot de passe\u00A0?',
    'Un lien à usage unique sera généré pour ${profile.displayName}.',
  );
  if (!confirmed || !context.mounted) return;
  if (!await confirmTwoFactorForSensitiveAction(context, ref)) return;

  try {
    final link = await repository.resetAccountPassword(profile.id);
    ref.invalidate(adminDashboardProvider);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Lien de réinitialisation'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Envoie ce lien à ${profile.displayName} :'),
            const SizedBox(height: 12),
            SelectableText(link),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: link));
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext)
                    .showSnackBar(const SnackBar(content: Text('Lien copié.')));
              }
            },
            child: const Text('Copier'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(humanizeError(error))));
  }
}

Future<_HistoricalChoice?> _pickHistorical(
  BuildContext context,
  AdminRepository repository, {
  required String profileId,
}) async {
  List<AdminHistoricalPlayer> players;
  try {
    players = await repository.fetchHistoricalPlayers();
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(humanizeError(error))));
    }
    return null;
  }
  if (!context.mounted) return null;

  int? selectedId;
  for (final player in players) {
    if (player.linkedProfileId == profileId) {
      selectedId = player.id;
      break;
    }
  }

  return showDialog<_HistoricalChoice>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Historique du club'),
        content: SizedBox(
          width: 430,
          child: DropdownButtonFormField<int?>(
            initialValue: selectedId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Fiche historique'),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('Aucun rattachement'),
              ),
              ...players.map(
                (player) => DropdownMenuItem<int?>(
                  value: player.id,
                  child: Text(
                    '${player.name} — '
                    '${AppFormats.counted(player.matchesPlayed, 'match', 'matchs')}, '
                    '${AppFormats.counted(player.goals, 'but')}',
                  ),
                ),
              ),
            ],
            onChanged: (value) => setState(() => selectedId = value),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _HistoricalChoice(selectedId)),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    ),
  );
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String message,
) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirmer'),
            ),
          ],
        ),
      ) ??
      false;
}
