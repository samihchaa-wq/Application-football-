part of 'admin_page.dart';

class _SeasonCard extends ConsumerWidget {
  const _SeasonCard({
    required this.dashboard,
    required this.onSeasonCreated,
    this.resumesEntry = false,
  });

  final AdminDashboardData dashboard;
  final VoidCallback onSeasonCreated;
  final bool resumesEntry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final openSeasons = dashboard.seasons.where(
      (item) => item.status == 'open',
    );
    final openSeason = openSeasons.isEmpty ? null : openSeasons.first;

    // La saison en cours d'abord ; l'action définitive ensuite, expliquée et
    // en taille normale. Avant, « Finir la saison » était le plus gros
    // élément de la page, au-dessus même du nom de la saison.
    if (openSeason == null) {
      if (NouveauDesign.actif) {
        return NuitBulle(
          titre: 'Saison',
          teinte: NuitTeinte.or,
          interieur: NuitBulle.dans,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text('Aucune saison ouverte', style: NuitTexte.grand),
              ),
              const SizedBox(height: 4),
              Text(
                'Ouvre une saison pour ajouter l’effectif et les matchs.',
                style: NuitTexte.texte.enGris,
              ),
              const SizedBox(height: 14),
              NuitBouton.rouge(
                'Créer une saison',
                onTap: () => _createSeason(context, ref),
              ),
            ],
          ),
        );
      }
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Saison', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _createSeason(context, ref),
                child: const Text('Créer une saison'),
              ),
            ],
          ),
        ),
      );
    }
    // En cas d'échec de lecture, le bouton reste actif : la base refuse
    // de toute façon ce qui n'est pas permis.
    final blocker =
        ref.watch(seasonArchiveBlockerProvider(openSeason.id)).value;
    void finir() => _changeStatus(
          context,
          ref,
          openSeason,
          'archived',
          title: 'Finir la saison\u00A0?',
          message: NouveauDesign.actif
              ? 'La saison ${openSeason.name} sera archivée tout de suite et '
                  'le classement final figé. C’est définitif. Tu pourras '
                  'ensuite créer une nouvelle saison.'
              : 'La saison «\u00A0${openSeason.name}\u00A0» sera archivée '
                  'immédiatement et le classement final figé. '
                  'C’est définitif. Tu pourras ensuite créer une '
                  'nouvelle saison.',
        );
    if (NouveauDesign.actif) {
      final avis = seasonEndNotice(
        openSeason,
        ServerClock.now().toClub(),
        court: true,
      );
      return NuitBulle(
        titre: 'Saison en cours',
        teinte: avis?.urgent ?? false ? NuitTeinte.or : NuitTeinte.ardoise,
        interieur: NuitBulle.dans,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(openSeason.name, style: NuitTexte.grand),
            ),
            if (avis != null) ...[
              const SizedBox(height: 4),
              Text(
                avis.text,
                style: NuitTexte.texte.enGris,
              ),
            ],
            const SizedBox(height: 14),
            NuitBouton.noir(
              'Finir la saison',
              onTap: blocker == null ? finir : null,
            ),
            if (blocker != null) ...[
              const SizedBox(height: 10),
              Text(
                blocker,
                key: const ValueKey('season-archive-blocker'),
                style: NuitTexte.texte,
              ),
            ],
          ],
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Saison ${openSeason.name}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'En cours',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.success,
                  ),
            ),
            if (seasonEndNotice(openSeason, ServerClock.now().toClub())
                case final notice?) ...[
              const SizedBox(height: 8),
              Text(
                notice.text,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: notice.urgent ? AppTheme.warning : null,
                    ),
              ),
            ],
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: blocker != null ? null : finir,
                child: const Text('Finir la saison'),
              ),
            ),
            if (blocker != null) ...[
              const SizedBox(height: 8),
              Text(
                blocker,
                key: const ValueKey('season-archive-blocker'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppTheme.warning,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _changeStatus(
    BuildContext context,
    WidgetRef ref,
    AdminSeasonItem season,
    String status, {
    required String title,
    required String message,
  }) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => PfDialogue(
            scrollable: true,
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Annuler'),
              ),
              // Action définitive : bouton rouge, comme les autres
              // suppressions de l'appli.
              FilledButton(
                style: PfButtonStyles.danger,
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Finir la saison'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    try {
      await ref
          .read(adminRepositoryProvider)
          .setSeasonStatus(season.id, status);
      ref.invalidate(adminDashboardProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(humanizeError(error))));
      }
    }
  }

  Future<void> _createSeason(BuildContext context, WidgetRef ref) async {
    final propose = suggestedNewSeasonName(
      dashboard.seasons,
      ServerClock.now().toClub(),
    );
    final name = NouveauDesign.actif
        ? await nuitFeuilleLibre<String>(
            context,
            contenu: (_) => _NouvelleSaisonNuit(propose),
          )
        : await showDialog<String>(
            context: context,
            builder: (_) => _NewSeasonDialog(initialName: propose),
          );
    if (name == null || name.trim().isEmpty) return;
    try {
      await ref.read(adminRepositoryProvider).createSeason(name);
      ref.invalidate(adminDashboardProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Saison «\u00A0${name.trim()}\u00A0» ouverte. '
              '${resumesEntry ? 'Tu peux terminer ton ajout.' : 'Ajoute maintenant ton effectif.'}',
            ),
          ),
        );
        onSeasonCreated();
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(humanizeError(error))));
      }
    }
  }
}

/// La même, dans le nouveau design : une feuille.
class _NouvelleSaisonNuit extends StatefulWidget {
  const _NouvelleSaisonNuit(this.propose);

  final String propose;

  @override
  State<_NouvelleSaisonNuit> createState() => _NouvelleSaisonNuitState();
}

class _NouvelleSaisonNuitState extends State<_NouvelleSaisonNuit> {
  late final _nom = TextEditingController(text: widget.propose);
  bool _vide = false;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  void _cree() {
    if (_nom.text.trim().isEmpty) {
      setState(() => _vide = true);
    } else {
      Navigator.pop(context, _nom.text);
    }
  }

  @override
  Widget build(BuildContext context) => NuitCorps(
        titre: 'Nouvelle saison',
        contenu: NuitChamp(
          nom: 'Nom de la saison',
          controleur: _nom,
          erreur: _vide ? 'Donne un nom à la saison.' : null,
          surChange: (_) {
            if (_vide) setState(() => _vide = false);
          },
          surEnvoi: (_) => _cree(),
        ),
        bas: NuitDuo(
          NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
          NuitBouton.rouge('Créer la saison', onTap: _cree),
        ),
      );
}

/// Fenêtre « Nouvelle saison ». Elle possède son champ de saisie : le libérer
/// depuis l'écran appelant, dès la fermeture, le détruisait pendant que la
/// fenêtre finissait de s'effacer.
class _NewSeasonDialog extends StatefulWidget {
  const _NewSeasonDialog({required this.initialName});

  final String initialName;

  @override
  State<_NewSeasonDialog> createState() => _NewSeasonDialogState();
}

class _NewSeasonDialogState extends State<_NewSeasonDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PfDialogue(
      scrollable: true,
      title: const Text('Nouvelle saison'),
      content: TextField(
        controller: _controller,
        decoration: const InputDecoration(labelText: 'Nom de la saison'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Créer'),
        ),
      ],
    );
  }
}
