part of 'profile_page.dart';

/// Profil, nouveau design.
extension _ProfilNuit on _ProfilePageState {
  Widget _nuit() {
    final auth = ref.watch(authControllerProvider);
    final p = auth.profile;
    final occupe = auth.isBusy;
    final attente = p?.pendingContactEmail;
    final confirme = p?.contactEmail;
    return NuitPage(
      titre: 'Profil',
      enfants: [
        if (attente != null && confirme == null)
          NuitAvis(
            icone: NuitIcones.mail,
            texte: 'Confirme ton e-mail pour pouvoir retrouver ton compte.',
            bouton: NuitBouton.noir(
              'Voir',
              large: false,
              haut: 46,
              marge: 17,
              onTap: () => _editEmail(context, p),
            ),
          ),
        NuitBulle(
          interieur: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              PlayerAvatar(
                photoUrl: p?.photoUrl,
                name: p?.displayName ?? '',
                lastName: p?.lastName,
                isGoalkeeper: p?.isGoalkeeper == true,
                size: 64,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p?.fullName.isNotEmpty == true ? p!.fullName : 'Profil',
                      style: NuitTexte.grand,
                    ),
                    if ((p?.username ?? '').isNotEmpty)
                      Text('@${p!.username}', style: NuitTexte.petit.enGris),
                    if (p != null)
                      Text(
                        p.role.isAdmin ? 'Admin' : 'Joueur',
                        style: NuitTexte.petit.enGris,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        NuitBulle(
          titre: 'Ma photo',
          child: NuitLignes([
            NuitLigne(
              icone: NuitIcones.photo,
              nom: 'Mettre une image avec fond',
              dit: 'Elle s’affiche telle quelle, dans un rond.',
              onTap: occupe ? null : () => _photoNuit(PlayerPhotoMode.other),
            ),
            NuitLigne(
              icone: NuitIcones.maillot,
              nom: 'Mettre une image sans fond',
              dit: 'Le maillot du club se met par-dessus.',
              onTap: occupe ? null : () => _photoNuit(PlayerPhotoMode.player),
            ),
          ]),
        ),
        // La base ne connaît pas encore les avatars : la ligne n'est pas là.
        if (ref.watch(monAvatarProvider).valueOrNull case final avatar?)
          NuitBulle(
            titre: 'Mon avatar',
            child: NuitLignes([
              NuitLigne(
                // Le visage a déjà de l'air autour de lui.
                avant: SizedBox(
                  width: 50,
                  height: 52,
                  child: OverflowBox(
                    maxWidth: 56,
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 2),
                      child: VisageAvatar(
                        avatar: avatar,
                        hauteur: 52,
                        gardien: p?.isGoalkeeper == true,
                      ),
                    ),
                  ),
                ),
                nom: 'Personnaliser mon avatar',
                dit: 'Il jongle sur l’accueil.',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MonAvatarPage(
                      depart: avatar,
                      gardien: p?.isGoalkeeper == true,
                    ),
                  ),
                ),
              ),
            ]),
          ),
        NuitBulle(
          titre: 'Mes informations',
          interieur: NuitBulle.dans,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NuitChamp(
                nom: 'Prénom',
                controleur: _firstNameController,
                majuscules: TextCapitalization.words,
                action: TextInputAction.next,
                remplissage: const [AutofillHints.givenName],
                erreur: _firstNameError,
                surChange: (_) => _redessine(() => _firstNameError = null),
              ),
              const SizedBox(height: 26),
              NuitChamp(
                nom: 'Nom',
                controleur: _lastNameController,
                majuscules: TextCapitalization.words,
                action: TextInputAction.next,
                remplissage: const [AutofillHints.familyName],
                erreur: _lastNameError,
                surChange: (_) => _redessine(() => _lastNameError = null),
              ),
              const SizedBox(height: 26),
              NuitChamp(
                nom: 'Surnom (optionnel)',
                controleur: _surnomController,
                majuscules: TextCapitalization.words,
                action: TextInputAction.next,
                remplissage: const [AutofillHints.nickname],
                erreur: _surnomError,
                surChange: (_) => _redessine(() => _surnomError = null),
              ),
              const SizedBox(height: 26),
              NuitChamp(
                champKey: const Key('profile-phone'),
                nom: 'Téléphone (optionnel)',
                controleur: _phoneController,
                actif: _savedDetails != null,
                clavier: TextInputType.phone,
                action: TextInputAction.done,
                remplissage: const [AutofillHints.telephoneNumber],
                aide: _detailsFailed
                    ? 'Téléphone indisponible pour le moment.'
                    : 'Visible seulement par les administrateurs du club.',
                erreur: _phoneError,
                surChange: (_) => _redessine(() => _phoneError = null),
              ),
            ],
          ),
        ),
        NuitBulle(
          titre: 'Mon compte',
          child: NuitLignes([
            NuitLigne(
              icone: NuitIcones.mail,
              nom: 'E-mail',
              dit: confirme ??
                  attente ??
                  'Pour retrouver ton compte si tu perds ton mot de passe.',
              etat: confirme != null
                  ? 'Confirmé'
                  : attente != null
                      ? 'À confirmer'
                      : 'Ajouter',
              onTap: occupe ? null : () => _editEmail(context, p),
            ),
            NuitLigne(
              icone: NuitIcones.cle,
              nom: 'Changer le mot de passe',
              onTap: occupe ? null : () => _changePassword(context),
            ),
          ]),
        ),
        const MyDataSection(),
      ],
      bas: _hasUnsavedChanges()
          ? NuitBouton.rouge(
              'Enregistrer les modifications',
              occupe: occupe,
              onTap: _saveProfile,
            )
          : null,
    );
  }

  Future<void> _photoNuit(PlayerPhotoMode mode) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (mounted) await _cadreEtEnvoie(bytes, mode);
  }
}
