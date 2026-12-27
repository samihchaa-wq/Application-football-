part of 'admin_page.dart';

/// L'effectif vu par un responsable, avec le nouveau design : une liste, et une
/// page par membre.
class _MembresNuit extends ConsumerStatefulWidget {
  const _MembresNuit({required this.choisie, required this.surChoix});

  final _UsersSection? choisie;
  final ValueChanged<_UsersSection> surChoix;

  @override
  ConsumerState<_MembresNuit> createState() => _MembresNuitState();
}

class _MembresNuitState extends ConsumerState<_MembresNuit> {
  String _cherche = '';

  void _ouvre(Widget page) => Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => page),
      );

  @override
  Widget build(BuildContext context) {
    final lecture = ref.watch(adminDashboardProvider);
    final dashboard = lecture.valueOrNull;
    if (dashboard == null) {
      return NuitPage(
        titre: 'Effectif',
        centre: true,
        enfants: [
          if (lecture.hasError && !lecture.isLoading)
            NuitPanne(
              texte: phraseDePanne(
                lecture.error!,
                'L’effectif n’a pas pu s’ouvrir. Réessaie.',
              ),
              surReessaie: () => ref.invalidate(adminDashboardProvider),
            )
          else
            const PfDelayedReveal(child: NuitSeule.attend()),
        ],
      );
    }

    final groups = groupAdminProfiles(dashboard.profiles);
    final section = _sectionVue(widget.choisie, groups);
    final (:effectif, lecture: roster, :parCompte) = _croiseEffectif(ref);
    return NuitPage(
      titre: 'Effectif',
      surTire: () => _relitMembres(ref),
      enfants: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            NuitMesures.espace,
            0,
            NuitMesures.espace,
            NuitMesures.espace,
          ),
          child: NuitDuo(
            NuitBoutonArdoise(
              'Ajouter un joueur sans compte',
              onTap: effectif == null
                  ? null
                  : () => showRosterPlayerDialog(
                        context,
                        ref,
                        seasonId: effectif.seasonId,
                      ),
            ),
            NuitBoutonArdoise(
              'Lien d’inscription',
              onTap: () => _copieLienInscription(context, ref),
            ),
          ),
        ),
        // « Nouveau compte en attente » devient lu ici, et de nouveau à chaque
        // inscription reçue ou traitée pendant que la page est ouverte.
        NotificationSeenMarker(
          key: ValueKey('pending-signups-${groups.pending.length}'),
          kinds: const ['admin_pending_signup'],
          child: NuitOnglets<_UsersSection>(
            nom: 'Les comptes',
            valeur: section,
            onChange: widget.surChoix,
            choix: [
              (_UsersSection.validated, 'Validés'),
              (
                _UsersSection.pending,
                groups.pending.isEmpty
                    ? 'En attente'
                    : 'En attente (${groups.pending.length})',
              ),
            ],
          ),
        ),
        if (section == _UsersSection.pending)
          ..._demandes(groups.pending)
        else
          ..._valides(groups.validated, effectif, roster, parCompte),
      ],
    );
  }

  List<Widget> _demandes(List<AdminProfileItem> demandes) => demandes.isEmpty
      ? const [
          NuitSeule(
            ton: NuitTon.clair,
            icone: NuitIcones.valide,
            titre: 'Aucun compte en attente',
            texte: 'Envoie le lien d’inscription à tes joueurs : leurs '
                'demandes arriveront ici.',
          ),
        ]
      : [
          for (final p in demandes)
            _ProfileCard(
              key: ValueKey(p.id),
              profile: p,
              name: p.displayName,
            ),
        ];

  List<Widget> _valides(
    List<AdminProfileItem> membres,
    _EffectifContext? effectif,
    AsyncValue<List<RosterPlayer>>? lecture,
    Map<String, RosterPlayer> parCompte,
  ) {
    final sansCompte = [
      for (final p in effectif?.roster ?? const <RosterPlayer>[])
        if (p.linkedProfileId == null) p,
    ];
    final noms = _nomsMembres(membres);
    final nomsSans = rosterNames(sansCompte);
    // Sans effectif lisible, on ne sait pas qui en fait partie : tout le monde
    // reste dans la première liste.
    final lignes = [
      for (final p in membres)
        (
          nom: noms[p.id]!,
          groupe:
              effectif == null || (parCompte[p.id]?.isActive ?? false) ? 0 : 2,
          ligne: _ligne(
            photo: parCompte[p.id],
            nom: noms[p.id]!,
            dit: [
              if (parCompte[p.id]?.isGoalkeeper ?? false) 'Gardien',
              if (parCompte[p.id]?.isCoach ?? false) 'Coach',
              if (p.role == 'admin') 'Admin',
              if (p.status == 'archived') 'Compte archivé',
              if (!p.passwordSet) 'Première connexion en attente',
            ],
            page: _PageMembreNuit(profileId: p.id),
          ),
        ),
      for (final p in sansCompte)
        (
          nom: nomsSans[p.id]!,
          groupe: p.isActive ? 1 : 2,
          ligne: _ligne(
            photo: p,
            nom: nomsSans[p.id]!,
            dit: [
              if (p.isGoalkeeper) 'Gardien',
              if (p.isCoach) 'Coach',
              'Aucun compte lié',
            ],
            page: _PageJoueurNuit(playerId: p.id),
          ),
        ),
    ]..sort((a, b) => compareNames(a.nom, b.nom));
    final seul = lignes.length <= 1;
    final vus = [
      for (final l in lignes)
        if (seul || nameContains(l.nom, _cherche)) l,
    ];
    final dedans = lignes.where((l) => l.groupe == 0).length;

    return [
      if (lecture != null && lecture.hasError)
        NuitAvis(
          texte: 'Effectif indisponible : ${humanizeError(lecture.error!)}',
        ),
      if (!seul)
        NuitRecherche(
          exemple: 'Chercher un joueur',
          surChange: (v) => setState(() => _cherche = v),
        ),
      for (final (g, titre) in [
        (0, AppFormats.counted(dedans, 'joueur')),
        (1, 'Dans l’effectif, sans compte'),
        (2, 'Hors de l’effectif'),
      ])
        if (vus.any((l) => l.groupe == g))
          NuitBulle(
            titre: titre,
            child: NuitLignes([
              for (final l in vus)
                if (l.groupe == g) l.ligne,
            ]),
          ),
      if (vus.isEmpty && !seul) const NuitAucunJoueur(),
      if (seul)
        const NuitSeule(
          ton: NuitTon.clair,
          icone: NuitIcones.groupe,
          titre: 'Tu es seul pour l’instant',
          texte: 'Envoie le lien d’inscription à tes joueurs.',
        ),
    ];
  }

  Widget _ligne({
    required RosterPlayer? photo,
    required String nom,
    required List<String> dit,
    required Widget page,
  }) =>
      NuitLigne(
        avant: _photoMembre(photo, nom, 46),
        nom: nom,
        dit: dit.isEmpty ? null : dit.join(' · '),
        onTap: () => _ouvre(page),
      );
}

Widget _photoMembre(RosterPlayer? p, String nom, double taille) => p == null
    ? PlayerAvatar(photoUrl: null, name: nom, size: taille, fallbackScale: 1)
    : photoEffectif(p, taille: taille);

/// Quelqu'un attend d'être accepté.
class _DemandeNuit extends StatelessWidget {
  const _DemandeNuit({
    required this.profile,
    required this.occupe,
    required this.surValide,
    required this.surRefuse,
  });

  final AdminProfileItem profile;
  final bool occupe;
  final VoidCallback? surValide;
  final VoidCallback? surRefuse;

  @override
  Widget build(BuildContext context) {
    // Nom complet : avec le seul prénom, deux « Lina » en attente étaient
    // impossibles à distinguer.
    final nom = profile.fullName.trim().isEmpty
        ? profile.displayName
        : profile.fullName;
    return NuitBulle(
      teinte: NuitTeinte.or,
      interieur: NuitBulle.dans,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(nom, style: NuitTexte.grand),
          if (profile.username.trim().isNotEmpty)
            Text(
              'Identifiant : ${profile.username}',
              style: NuitTexte.texte.enGris,
            ),
          if (surValide != null) ...[
            const SizedBox(height: 12),
            NuitBouton.rouge(
              occupe ? 'Validation…' : 'Valider ce compte',
              lecture: 'Valider le compte de $nom',
              occupe: occupe,
              onTap: surValide,
            ),
            const SizedBox(height: 8),
            NuitBouton.noir(
              'Refuser et supprimer',
              lecture: 'Refuser et supprimer le compte de $nom',
              onTap: occupe ? null : surRefuse,
            ),
          ],
        ],
      ),
    );
  }
}

typedef _RoleNuit = ({String nom, bool choisi, VoidCallback? onTap});

/// Tout ce qui concerne un membre, sur une page.
class _FicheMembreNuit extends StatelessWidget {
  const _FicheMembreNuit({
    required this.roles,
    required this.informations,
    required this.compte,
    this.profile,
    this.joueur,
    this.archive = false,
    this.telephone,
  });

  final AdminProfileItem? profile;
  final RosterPlayer? joueur;
  final bool archive;
  final String? telephone;
  final List<_RoleNuit> roles;
  final List<Widget> informations;
  final List<Widget> compte;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final nom = p?.displayName ?? joueur!.displayName;
    final tel = telephone;
    // Deux rôles par ligne ; en très grand texte, un seul.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.8;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NuitBulle(
          interieur: NuitBulle.dans,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _photoMembre(joueur, nom, 72),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(nom, style: NuitTexte.grand),
                        for (final mot in [
                          if (p == null)
                            'Aucun compte lié'
                          else if (p.username.trim().isNotEmpty)
                            'Identifiant : ${p.username}',
                          if (archive)
                            'Compte archivé'
                          else if (p != null && !p.passwordSet)
                            'Première connexion en attente',
                        ])
                          Text(mot, style: NuitTexte.texte),
                      ],
                    ),
                  ),
                ],
              ),
              if (tel != null) ...[
                const SizedBox(height: 14),
                NuitBouton.noir(
                  'Appeler',
                  icone: NuitIcones.appeler,
                  lecture: 'Appeler $nom',
                  onTap: () => appelleMembre(context, tel, nom),
                ),
              ],
            ],
          ),
        ),
        NuitBulle(
          titre: 'Rôle',
          interieur: const EdgeInsets.all(10),
          child: LayoutBuilder(
            builder: (context, c) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in roles)
                  SizedBox(
                    width: large ? c.maxWidth : (c.maxWidth - 8) / 2,
                    child: NuitTuile(
                      key: ValueKey('role-${r.nom.toLowerCase()}'),
                      texte: r.nom,
                      choisi: r.choisi,
                      onTap: r.onTap,
                    ),
                  ),
              ],
            ),
          ),
        ),
        NuitBulle(titre: 'Informations', child: NuitLignes(informations)),
        if (compte.isNotEmpty)
          NuitBulle(
            titre: p == null ? 'Fiche' : 'Compte',
            child: NuitLignes(compte),
          ),
      ],
    );
  }
}

/// La page d'un compte. Relit les mêmes données que la liste.
class _PageMembreNuit extends ConsumerWidget {
  const _PageMembreNuit({required this.profileId});

  final String profileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref
        .watch(adminDashboardProvider)
        .valueOrNull
        ?.profiles
        .where((p) => p.id == profileId)
        .firstOrNull;
    final (:effectif, lecture: _, :parCompte) = _croiseEffectif(ref);
    return NuitPage(
      titre: profile?.displayName ?? 'Effectif',
      enfants: [
        if (profile != null)
          _ProfileCard(
            profile: profile,
            name: profile.displayName,
            effectif: effectif,
            rosterPlayer: parCompte[profileId],
          ),
      ],
    );
  }
}

/// La page d'un joueur ajouté à la main, sans compte.
class _PageJoueurNuit extends ConsumerWidget {
  const _PageJoueurNuit({required this.playerId});

  final String playerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:effectif, lecture: _, parCompte: _) = _croiseEffectif(ref);
    final player = effectif?.roster.where((p) => p.id == playerId).firstOrNull;
    if (effectif == null || player == null) {
      return const NuitPage(titre: 'Effectif');
    }

    // Relié à un compte pendant que la page est ouverte : elle devient celle
    // de ce compte.
    if (player.linkedProfileId case final compte?) {
      return _PageMembreNuit(profileId: compte);
    }

    Future<bool> action(String a) => actionJoueur(
          context,
          ref,
          a,
          seasonId: effectif.seasonId,
          player: player,
          roster: effectif.roster,
        );

    Future<void> change({
      String? prenom,
      bool? gardien,
      bool? coach,
    }) async {
      try {
        await ref.read(rosterRepositoryProvider).updatePlayer(
              id: player.id,
              firstName: prenom ?? player.firstName,
              isGoalkeeper: gardien ?? player.isGoalkeeper,
              isCoach: coach ?? player.isCoach,
            );
        ref.invalidate(rosterProvider(effectif.seasonId));
        if (prenom != null && context.mounted) {
          nuitMot(context, 'Prénom enregistré.');
        }
      } catch (error) {
        if (context.mounted) nuitMot(context, humanizeError(error));
      }
    }

    return NuitPage(
      titre: player.displayName,
      enfants: [
        _FicheMembreNuit(
          joueur: player,
          roles: [
            (
              nom: 'Effectif',
              choisi: player.isActive,
              onTap: () async {
                if (!player.isActive) {
                  await action('restore');
                  return;
                }
                final oui = await _confirm(
                  context,
                  'Retirer ${player.displayName} de l’effectif\u00A0?',
                  '${player.displayName} ne fera plus partie de l’effectif de '
                      'la saison. Ses statistiques et son historique sont '
                      'conservés.',
                  oui: 'Retirer de l’effectif',
                );
                if (oui && context.mounted) await action('archive');
              },
            ),
            (
              nom: 'Gardien',
              choisi: player.isGoalkeeper,
              onTap: () => change(gardien: !player.isGoalkeeper, coach: false),
            ),
            (
              nom: 'Coach',
              choisi: player.isCoach,
              onTap: () => change(coach: !player.isCoach, gardien: false),
            ),
          ],
          informations: [
            NuitLigne(
              nom: 'Prénom',
              etat: player.firstName,
              onTap: () async {
                final nom = await _demandePrenom(context, player.firstName);
                if (nom != null && nom != player.firstName.trim()) {
                  await change(prenom: nom);
                }
              },
            ),
            NuitLigne(nom: 'Photo', onTap: () => action('photo')),
          ],
          compte: [
            NuitLigne(nom: 'Relier à un compte', onTap: () => action('link')),
            NuitLigne(
              nom: 'Supprimer le joueur',
              onTap: () async {
                if (await action('delete') && context.mounted) {
                  Navigator.of(context).pop();
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// Le nouveau prénom, ou rien si la feuille est refermée.
Future<String?> _demandePrenom(BuildContext context, String actuel) {
  final prenom = TextEditingController(text: actuel);
  String? erreur;
  return nuitFeuilleLibre<String>(
    context,
    contenu: (context) => DisposeWith(
      onDispose: prenom.dispose,
      child: StatefulBuilder(
        builder: (context, redessine) {
          void envoie() {
            final nom = prenom.text.trim();
            if (nom.isEmpty) {
              redessine(() => erreur = 'Le prénom est obligatoire.');
            } else {
              Navigator.pop(context, nom);
            }
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Prénom', style: NuitTexte.grand),
              const SizedBox(height: 14),
              NuitChamp(
                nom: 'Le nom affiché dans l’appli',
                controleur: prenom,
                majuscules: TextCapitalization.words,
                max: 80,
                erreur: erreur,
                autofocus: true,
                surEnvoi: (_) => envoie(),
              ),
              const SizedBox(height: 20),
              NuitDuo(
                NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
                NuitBouton.rouge('Enregistrer', onTap: envoie),
              ),
            ],
          );
        },
      ),
    ),
  );
}
