part of 'admin_page.dart';

final _adminHistoricalPlayersProvider =
    FutureProvider.autoDispose<List<AdminHistoricalPlayer>>((ref) {
  return ref.watch(adminRepositoryProvider).fetchHistoricalPlayers();
});

// Les trois actions « Modifier » ont un contraste lisible sur le fond nuit.
class _MemberEditButton extends StatelessWidget {
  const _MemberEditButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: AppTheme.onPrimaryButton,
        disabledBackgroundColor:
            Theme.of(context).colorScheme.surfaceContainerHighest,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        minimumSize: const Size(0, 38),
        visualDensity: VisualDensity.compact,
      ),
      onPressed: onPressed,
      child: const Text('Modifier'),
    );
  }
}

class _MemberDetailRow extends StatelessWidget {
  const _MemberDetailRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(width: 112, child: Text(label)),
          const SizedBox(width: 6),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _MemberValue extends StatelessWidget {
  const _MemberValue(this.value);

  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant),
        color: scheme.surfaceContainerHighest.withValues(alpha: .46),
      ),
      child: Text(value, maxLines: 2, overflow: TextOverflow.ellipsis),
    );
  }
}

class _ProfileCard extends ConsumerStatefulWidget {
  const _ProfileCard({
    required this.profile,
    required this.name,
    this.effectif,
    this.rosterPlayer,
    super.key,
  });

  final AdminProfileItem profile;

  /// Nom affiché dans la liste : complet pour deux homonymes.
  final String name;

  /// Null tant que l'effectif charge, ou s'il n'y a pas de saison ouverte.
  final _EffectifContext? effectif;

  /// Fiche de l'effectif reliée à ce compte, s'il en a une.
  final RosterPlayer? rosterPlayer;

  @override
  ConsumerState<_ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends ConsumerState<_ProfileCard> {
  late final TextEditingController _firstNameController;
  bool _savingFirstName = false;

  /// La validation part : le bouton attend, sans pouvoir être touché deux fois.
  bool _valide = false;

  String get _rosterFirstName =>
      widget.rosterPlayer?.firstName ?? widget.profile.firstName;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(text: _rosterFirstName);
  }

  @override
  void didUpdateWidget(covariant _ProfileCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous =
        oldWidget.rosterPlayer?.firstName ?? oldWidget.profile.firstName;
    if (previous != _rosterFirstName) {
      _firstNameController.text = _rosterFirstName;
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    super.dispose();
  }

  AdminProfileItem get profile => widget.profile;
  _EffectifContext? get effectif => widget.effectif;
  RosterPlayer? get rosterPlayer => widget.rosterPlayer;

  @override
  Widget build(BuildContext context) {
    final repository = ref.read(adminRepositoryProvider);
    final currentUserId = ref.watch(authControllerProvider).profile?.id;
    final policy = adminProfileActionPolicy(
      profile: profile,
      currentUserId: currentUserId,
    );
    final contactsState = ref.watch(clubMemberContactsProvider);
    final contact = contactsState.asData?.value[profile.id];
    final historicalPlayersState = ref.watch(_adminHistoricalPlayersProvider);
    final historicalPlayers = historicalPlayersState.asData?.value;
    AdminHistoricalPlayer? historicalPlayer;
    if (historicalPlayers != null) {
      for (final player in historicalPlayers) {
        if (player.linkedProfileId == profile.id) {
          historicalPlayer = player;
          break;
        }
      }
    }

    Future<bool> run(Future<void> Function() action, {String? success}) async {
      try {
        await action();
        ref.invalidate(adminDashboardProvider);
        if (success != null && context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(success)));
        }
        return true;
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(humanizeError(error))));
        }
        return false;
      }
    }

    final inRoster = rosterPlayer?.isActive ?? false;

    Future<void> toggleRoster(_EffectifContext effectif) async {
      final rosterRepository = ref.read(rosterRepositoryProvider);
      if (inRoster) {
        final confirmed = await _confirm(
          context,
          NouveauDesign.actif
              ? 'Retirer ${profile.displayName} de l’effectif\u00A0?'
              : 'Retirer de l’effectif\u00A0?',
          '${profile.displayName} ne fera plus partie de l’effectif de la '
          'saison. Son compte, ses statistiques et son historique sont '
          'conservés.',
          oui: 'Retirer de l’effectif',
        );
        if (!confirmed) return;
      }
      await run(
        () async {
          if (inRoster) {
            await rosterRepository.setActive(
              id: rosterPlayer!.id,
              active: false,
            );
          } else {
            await rosterRepository.addProfileToRoster(
              seasonId: effectif.seasonId,
              profileId: profile.id,
              firstName: profile.firstName.trim().isNotEmpty
                  ? profile.firstName
                  : profile.displayName,
              existingSeasonPlayerId: rosterPlayer?.id,
            );
          }
          ref.invalidate(rosterProvider(effectif.seasonId));
        },
        success: inRoster
            ? '${profile.displayName} est retiré de l’effectif.'
            : '${profile.displayName} est ajouté à l’effectif.',
      );
    }

    Future<void> saveFirstName() async {
      final player = rosterPlayer;
      final currentEffectif = effectif;
      if (player == null || currentEffectif == null || _savingFirstName) return;
      final name = _firstNameController.text.trim();
      if (name.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Le prénom est obligatoire.')),
        );
        return;
      }
      if (name == player.firstName.trim()) return;
      setState(() => _savingFirstName = true);
      try {
        await ref.read(rosterRepositoryProvider).updatePlayer(
              id: player.id,
              firstName: name,
              isGoalkeeper: player.isGoalkeeper,
              isCoach: player.isCoach,
            );
        ref.invalidate(rosterProvider(currentEffectif.seasonId));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                player.linkedProfileId != null && player.displayName != name
                    ? 'Prénom de la fiche enregistré. Ce joueur a un compte : '
                        'l’appli affiche «\u00A0${player.displayName}\u00A0», le nom '
                        'qu’il a choisi sur son compte.'
                    : NouveauDesign.actif
                        ? 'Prénom enregistré.'
                        : 'Prénom de la fiche joueur enregistré.',
              ),
            ),
          );
        }
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(humanizeError(error))));
        }
      } finally {
        if (mounted) setState(() => _savingFirstName = false);
      }
    }

    Future<void> updatePlayerRole({
      required bool isGoalkeeper,
      required bool isCoach,
    }) async {
      final player = rosterPlayer;
      final currentEffectif = effectif;
      if (player == null || currentEffectif == null || policy.isArchived) {
        return;
      }
      await run(() async {
        await ref.read(rosterRepositoryProvider).updatePlayer(
              id: player.id,
              firstName: player.firstName,
              isGoalkeeper: isGoalkeeper,
              isCoach: isCoach,
            );
        ref.invalidate(rosterProvider(currentEffectif.seasonId));
      });
    }

    Future<void> modifyHistoricalLink() async {
      final choice = await _pickHistorical(
        context,
        repository,
        profileId: profile.id,
        nom: profile.displayName,
      );
      if (choice == null) return;
      await run(
        () => repository.setHistoricalProfile(
          profileId: profile.id,
          historicalId: choice.historicalId,
        ),
        success: NouveauDesign.actif
            ? choice.historicalId == null
                ? 'Historique détaché.'
                : 'Historique relié.'
            : choice.historicalId == null
                ? 'Historique détaché de ${profile.displayName}.'
                : 'Historique rattaché à ${profile.displayName}.',
      );
      ref.invalidate(_adminHistoricalPlayersProvider);
    }

    Future<void> editContact() async {
      final details = await showMemberContactDialog(
        context,
        memberName: profile.displayName,
        initial: contact,
      );
      if (details == null) return;
      await run(
        () async {
          await ref
              .read(memberContactsRepositoryProvider)
              .saveForMember(profile.id, details);
          ref.invalidate(clubMemberContactsProvider);
        },
        success: !NouveauDesign.actif
            ? 'Coordonnées de ${profile.displayName} enregistrées.'
            : details.phone == null
                ? 'Numéro effacé.'
                : 'Numéro enregistré.',
      );
    }

    Future<void> archiveAccount() async {
      final nextStatus = policy.isArchived ? 'active' : 'archived';
      if (!policy.isArchived) {
        final confirmed = await _confirm(
          context,
          'Archiver ce compte\u00A0?',
          '${profile.displayName} ne pourra plus se connecter. '
              'Ses données seront conservées.',
          oui: 'Archiver le compte',
        );
        if (!confirmed) return;
      }
      await run(
        () => repository.updateProfileStatus(profile.id, nextStatus),
        success: policy.isArchived ? 'Compte réactivé.' : 'Compte archivé.',
      );
    }

    Future<void> deleteAccount() async {
      final confirmed = await _confirm(
        context,
        'Supprimer ce compte\u00A0?',
        '${profile.displayName} perd son compte et quitte l’effectif, '
            'définitivement. Ses matchs et ses statistiques restent, sous le '
            'nom «\u00A0Ancien joueur\u00A0».'
            '${NouveauDesign.actif ? ' Pour bloquer seulement la connexion, archive le compte.' : '\n\nPour bloquer uniquement la connexion, utilise '
                '«\u00A0Archiver\u00A0».'}',
        oui: 'Supprimer le compte',
      );
      if (!confirmed || !context.mounted) return;
      if (!await confirmTwoFactorForSensitiveAction(context, ref)) return;
      final fait = await run(
        () => repository.deleteAccount(profile.id),
        success: 'Compte supprimé.',
      );
      // Avec le nouveau design, le membre a sa page : elle n'a plus d'objet.
      if (fait && NouveauDesign.actif && context.mounted) {
        Navigator.of(context).pop();
      }
    }

    Future<void> changeAdmin() async {
      final granting = profile.role != 'admin';
      final titre = granting
          ? 'Donner les droits d’administrateur\u00A0?'
          : 'Retirer les droits d’administrateur\u00A0?';
      final texte = granting
          ? '${profile.displayName} pourra modifier les réglages, les matchs '
              'et les comptes du club.'
          : '${profile.displayName} ne pourra plus gérer le club.';
      final confirmed = NouveauDesign.actif
          ? await nuitQuestion(
              context,
              titre: titre,
              texte: texte,
              oui: granting ? 'Donner les droits' : 'Retirer les droits',
            )
          : await showDialog<bool>(
                context: context,
                builder: (dialogContext) => PfDialogue(
                  scrollable: true,
                  title: Text(titre),
                  content: Text(texte),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: const Text('Annuler'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: Text(granting ? 'Donner' : 'Retirer'),
                    ),
                  ],
                ),
              ) ??
              false;
      if (!confirmed || !context.mounted) return;
      await run(
        () => repository.updateProfileRole(
          profile.id,
          granting ? 'admin' : 'pronostiqueur',
        ),
        success: 'Accès de ${profile.displayName} mis à jour.',
      );
    }

    Future<void> valide() async {
      final choice = await _askPlayerLink(context, ref, profile);
      if (choice == null) return;
      setState(() => _valide = true);
      await run(
        () async {
          await repository.validateProfile(
            profile.id,
            seasonPlayerId: choice.seasonPlayerId,
          );
          final seasonId = choice.seasonId;
          if (seasonId != null) {
            ref.invalidate(rosterProvider(seasonId));
          }
        },
        success: choice.seasonPlayerId == null
            ? '${profile.displayName} peut maintenant se connecter.'
            : '${profile.displayName} est validé et relié au joueur.',
      );

      if (mounted) setState(() => _valide = false);
    }

    Future<void> refuse() async {
      final confirmed = await _confirm(
        context,
        NouveauDesign.actif
            ? 'Refuser ${profile.displayName}\u00A0?'
            : 'Refuser et supprimer ce compte\u00A0?',
        NouveauDesign.actif
            ? 'Son compte sera supprimé définitivement.'
            : '${profile.displayName} sera supprimé définitivement.',
        oui: 'Refuser et supprimer',
      );
      if (!confirmed || !context.mounted) return;
      if (!await confirmTwoFactorForSensitiveAction(
        context,
        ref,
      )) {
        return;
      }
      await run(
        () => repository.deleteAccount(profile.id),
        success: 'Compte supprimé.',
      );
    }

    if (NouveauDesign.actif) {
      if (policy.isPending) {
        return _DemandeNuit(
          profile: profile,
          occupe: _valide,
          surValide: policy.isSelf ? null : valide,
          surRefuse: policy.isSelf ? null : refuse,
        );
      }
      final player = rosterPlayer;
      final modifiable = player != null &&
          effectif != null &&
          !policy.isArchived &&
          !_savingFirstName;
      return _FicheMembreNuit(
        profile: profile,
        joueur: player,
        archive: policy.isArchived,
        telephone: contact?.phone,
        roles: [
          (
            nom: 'Effectif',
            choisi: inRoster,
            onTap: effectif == null || (policy.isArchived && !inRoster)
                ? null
                : () => toggleRoster(effectif!),
          ),
          (
            nom: 'Admin',
            choisi: profile.role == 'admin',
            onTap: policy.isSelf || policy.isArchived ? null : changeAdmin,
          ),
          (
            nom: 'Gardien',
            choisi: player?.isGoalkeeper ?? false,
            onTap: !modifiable
                ? null
                : () => updatePlayerRole(
                      isGoalkeeper: !player.isGoalkeeper,
                      isCoach: false,
                    ),
          ),
          (
            nom: 'Coach',
            choisi: player?.isCoach ?? false,
            onTap: !modifiable
                ? null
                : () => updatePlayerRole(
                      isGoalkeeper: false,
                      isCoach: !player.isCoach,
                    ),
          ),
        ],
        informations: [
          NuitLigne(
            nom: 'Prénom',
            etat: _rosterFirstName,
            onTap: !modifiable
                ? null
                : () async {
                    final nom = await _demandePrenom(context, _rosterFirstName);
                    if (nom == null) return;
                    _firstNameController.text = nom;
                    await saveFirstName();
                  },
          ),
          NuitLigne(
            nom: 'Photo',
            onTap: player == null || effectif == null
                ? null
                : () => chooseRosterPhoto(
                      context,
                      ref,
                      seasonId: effectif!.seasonId,
                      player: player,
                    ),
          ),
          NuitLigne(
            key: ValueKey<String>('member-contact-${profile.id}'),
            nom: 'Téléphone',
            etat: contactsState.isLoading
                ? 'Chargement…'
                : contactsState.hasError
                    ? 'Indisponible'
                    : describeContact(contact) ?? 'Aucun numéro',
            onTap: policy.isArchived ||
                    contactsState.isLoading ||
                    contactsState.hasError
                ? null
                : editContact,
          ),
          if (!policy.isSelf)
            NuitLigne(
              nom: 'Historique du club',
              etat: historicalPlayers == null
                  ? historicalPlayersState.hasError
                      ? 'Indisponible'
                      : 'Chargement…'
                  : historicalPlayer?.name ?? 'Aucun',
              onTap: modifyHistoricalLink,
            ),
        ],
        compte: [
          if (!policy.isSelf) ...[
            if (policy.isArchived)
              NuitLigne(nom: 'Réactiver le compte', onTap: archiveAccount)
            else ...[
              NuitLigne(
                nom: 'Réinitialiser le mot de passe',
                onTap: () => _resetPassword(context, ref, repository, profile),
              ),
              NuitLigne(nom: 'Archiver le compte', onTap: archiveAccount),
            ],
            NuitLigne(
              key: const Key('admin-member-delete'),
              nom: 'Supprimer le compte',
              onTap: deleteAccount,
            ),
          ],
        ],
      );
    }

    Widget validatedDetails() {
      final player = rosterPlayer;
      final currentEffectif = effectif;
      final canEditRoster = player != null &&
          currentEffectif != null &&
          !policy.isArchived &&
          !_savingFirstName;
      final editedName = _firstNameController.text.trim();
      final nameChanged =
          player != null && editedName != player.firstName.trim();

      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Prénom'),
                      const SizedBox(height: 6),
                      if (player == null)
                        _MemberValue(profile.firstName)
                      else
                        TextField(
                          key: ValueKey<String>(
                            'effectif-first-name-${profile.id}',
                          ),
                          controller: _firstNameController,
                          enabled: canEditRoster,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => saveFirstName(),
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Identifiant'),
                      const SizedBox(height: 6),
                      _MemberValue(
                        profile.username.isEmpty ? '—' : profile.username,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (nameChanged && canEditRoster)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: saveFirstName,
                  child: const Text('Enregistrer le prénom'),
                ),
              ),
            const Divider(height: 16),
            _MemberDetailRow(
              label: 'Rattachement',
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      historicalPlayers == null
                          ? 'Chargement…'
                          : historicalPlayer?.name ?? 'Aucun',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  if (!policy.isSelf)
                    _MemberEditButton(onPressed: modifyHistoricalLink),
                ],
              ),
            ),
            const Divider(height: 16),
            _MemberDetailRow(
              label: 'Coordonnées',
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      contactsState.isLoading
                          ? 'Chargement…'
                          : contactsState.hasError
                              ? 'Indisponibles'
                              : describeContact(contact) ?? 'Aucune',
                      key: ValueKey<String>('member-contact-${profile.id}'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  _MemberEditButton(
                    onPressed: policy.isArchived || contactsState.hasError
                        ? null
                        : editContact,
                  ),
                ],
              ),
            ),
            const Divider(height: 16),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text('Rôle'),
            ),
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: FilterChip(
                      key: const ValueKey('role-effectif'),
                      label: const Text('Effectif'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      labelPadding: EdgeInsets.zero,
                      selected: inRoster,
                      onSelected: currentEffectif == null ||
                              (policy.isArchived && !inRoster)
                          ? null
                          : (_) => toggleRoster(currentEffectif),
                    ),
                  ),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: FilterChip(
                      key: const ValueKey('role-admin'),
                      label: const Text('Admin'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      labelPadding: EdgeInsets.zero,
                      selected: profile.role == 'admin',
                      onSelected: policy.isSelf || policy.isArchived
                          ? null
                          : (_) => changeAdmin(),
                    ),
                  ),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: FilterChip(
                      key: const ValueKey('role-gardien'),
                      label: const Text('Gardien'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      labelPadding: EdgeInsets.zero,
                      selected: player?.isGoalkeeper ?? false,
                      onSelected: !canEditRoster
                          ? null
                          : (_) => updatePlayerRole(
                                isGoalkeeper: !player.isGoalkeeper,
                                isCoach: false,
                              ),
                    ),
                  ),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: FilterChip(
                      key: const ValueKey('role-coach'),
                      label: const Text('Coach'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      labelPadding: EdgeInsets.zero,
                      selected: player?.isCoach ?? false,
                      onSelected: !canEditRoster
                          ? null
                          : (_) => updatePlayerRole(
                                isGoalkeeper: false,
                                isCoach: !player.isCoach,
                              ),
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      const Text('Photo'),
                      const SizedBox(height: 8),
                      _MemberEditButton(
                        onPressed: player == null || currentEffectif == null
                            ? null
                            : () => chooseRosterPhoto(
                                  context,
                                  ref,
                                  seasonId: currentEffectif.seasonId,
                                  player: player,
                                ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    children: [
                      const Text('Mot de passe'),
                      const SizedBox(height: 8),
                      _MemberEditButton(
                        onPressed: policy.isSelf || policy.isArchived
                            ? null
                            : () => _resetPassword(
                                  context,
                                  ref,
                                  repository,
                                  profile,
                                ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!profile.passwordSet)
              const Text('Première connexion en attente'),
            if (!policy.isSelf) ...[
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: archiveAccount,
                      child: Text(policy.isArchived ? 'Réactiver' : 'Archiver'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Action rare et définitive : discrète, à côté d'Archiver
                  // qui reste le choix conseillé. Elle demande confirmation.
                  TextButton(
                    key: const Key('admin-member-delete'),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    onPressed: deleteAccount,
                    child: const Text('Supprimer'),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: policy.isPending
          ? Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        // Nom complet : avec le seul prénom, deux « Lina » en
                        // attente étaient impossibles à distinguer avant de
                        // valider (identifiant pas encore attribué).
                        child: Text(
                          profile.fullName.trim().isEmpty
                              ? profile.displayName
                              : profile.fullName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  if (profile.username.trim().isNotEmpty)
                    Text('Identifiant : ${profile.username}'),
                  if (!policy.isSelf) ...[
                    const SizedBox(height: 6),
                    _PendingProfileActions(
                      profile: profile,
                      onValidate: valide,
                      onReject: refuse,
                    ),
                  ],
                ],
              ),
            )
          : ExpansionTile(
              key: ValueKey<String>('validated-profile-${profile.id}'),
              initiallyExpanded: false,
              tilePadding: const EdgeInsets.symmetric(horizontal: 12),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              leading: rosterPlayer == null
                  ? null
                  : PlayerAvatar(
                      photoUrl: rosterPlayer!.photoUrl,
                      name: rosterPlayer!.displayName,
                      lastName: rosterPlayer!.lastName,
                      isGoalkeeper: rosterPlayer!.isGoalkeeper,
                      size: 40,
                    ),
              title: Text(
                widget.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              // La ligne repliée ne montre que le portrait et le nom.
              // Toute la ligne reste tactile pour ouvrir les options.
              trailing: const SizedBox.shrink(),
              children: [validatedDetails()],
            ),
    );
  }
}
