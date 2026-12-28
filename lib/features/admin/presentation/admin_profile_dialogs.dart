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

  final aRelier = loadingError == null && availablePlayers.isNotEmpty;
  return nuitFeuille<_ProfileValidationChoice>(
    context,
    titre:
        'Valider ${profile.fullName.trim().isEmpty ? profile.displayName : profile.fullName}\u00A0?',
    texte: loadingError != null
        ? 'Effectif indisponible : $loadingError Le compte peut quand même '
            'être validé.'
        : aRelier
            ? 'Ce membre rejoint l’effectif de la saison. Si tu l’avais déjà '
                'ajouté à la main, choisis-le ici pour ne pas l’avoir deux '
                'fois.'
            : 'Ce membre rejoint l’effectif de la saison.',
    contenu: (context) => !aRelier
        ? const SizedBox.shrink()
        : StatefulBuilder(
            builder: (context, setState) => NuitLignes([
              for (final (id, nom) in [
                ('', 'Nouveau joueur'),
                for (final p in availablePlayers)
                  (
                    p.id,
                    p.fullName.isEmpty
                        ? p.displayName
                        : capitalizePersonName(p.fullName),
                  ),
              ])
                NuitRond(
                  nom: nom,
                  dit: id.isEmpty
                      ? null
                      : id == suggestedPlayerId
                          ? 'Même nom : vérifie que c’est la bonne personne.'
                          : 'Déjà dans l’effectif, sans compte',
                  choisi: selectedPlayerId == id,
                  onTap: () => setState(() => selectedPlayerId = id),
                ),
            ]),
          ),
    bas: (context) => NuitDuo(
      NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
      NuitBouton.rouge(
        'Valider ce compte',
        onTap: () => Navigator.pop(
          context,
          _ProfileValidationChoice(
            seasonPlayerId: selectedPlayerId.isEmpty ? null : selectedPlayerId,
            seasonId: seasonId,
          ),
        ),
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
    'Un lien à usage unique sera créé pour ${profile.displayName}. Il '
        'expire au bout d’une heure.',
    oui: 'Créer le lien',
  );
  if (!confirmed || !context.mounted) return;
  if (!await confirmTwoFactorForSensitiveAction(context, ref)) return;

  try {
    final link = await repository.resetAccountPassword(profile.id);
    ref.invalidate(adminDashboardProvider);
    if (!context.mounted) return;
    final copie = await showDialog<bool>(
      context: context,
      builder: (context) => NuitBoite(
        titre: 'Lien créé',
        texte: 'Envoie-le à ${profile.displayName}. Il expire au bout d’une '
            'heure et ne sert qu’une fois.',
        bas: NuitDuo(
          NuitBouton.noir('Fermer', onTap: () => Navigator.pop(context)),
          NuitBouton.rouge(
            'Copier le lien',
            onTap: () => Navigator.pop(context, true),
          ),
        ),
      ),
    );
    if (copie != true || !context.mounted) return;
    await copyLinkOrShow(
      context,
      link: link,
      title: 'Lien de réinitialisation',
      copiedMessage: 'Lien copié.',
    );
    return;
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
  required String nom,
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

  final choix = await nuitChoisis<int?>(
    context,
    titre: 'Historique du club',
    texte: 'Relie $nom aux matchs joués avant son inscription.',
    valeur: selectedId,
    choix: [
      (valeur: null, nom: 'Aucun', dit: null),
      for (final p in players)
        (
          valeur: p.id,
          nom: p.name,
          dit: '${AppFormats.counted(p.matchesPlayed, 'match', 'matchs')}, '
              '${AppFormats.counted(p.goals, 'but')}',
        ),
    ],
  );
  return choix == null || choix.valeur == selectedId
      ? null
      : _HistoricalChoice(choix.valeur);
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String message, {
  required String oui,
}) async {
  return nuitQuestion(context, titre: title, texte: message, oui: oui);
}
