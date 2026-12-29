part of 'profile_page.dart';

/// Profil.
extension _ProfilNuit on _ProfilePageState {
  Widget _nuit() {
    final auth = ref.watch(authControllerProvider);
    final p = auth.profile;
    final occupe = auth.isBusy || _envoiePhoto;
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
        ValueListenableBuilder(
          valueListenable: KitPhotos.revision,
          builder: (context, _, __) => _photos(p?.photoUrl, occupe),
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
                dit: 'Ton joueur dans la Brésilienne.',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MonAvatarPage(
                      depart: avatar,
                      joueur: p?.id ?? 'moi',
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

  /// Une photo, ou une par maillot si le club le propose.
  Widget _photos(String? photo, bool occupe) {
    final aPhoto = (photo ?? '').isNotEmpty;
    if (!KitPhotos.perKit) {
      return NuitBulle(
        titre: 'Ma photo',
        child: NuitLignes([
          NuitLigne(
            icone: NuitIcones.photo,
            nom: aPhoto ? 'Changer ma photo' : 'Mettre une photo',
            dit: KitPhotos.drawnKit
                ? 'Sans fond, le maillot du club se met par-dessus.'
                : 'Avec ou sans fond, elle s’affiche telle quelle.',
            onTap: occupe ? null : _changePhoto,
          ),
        ]),
      );
    }
    final premier = KitPhotos.defaultKit;
    return NuitBulle(
      titre: 'Mes photos',
      child: NuitLignes([
        for (final kit in ClubKits.enabled)
          () {
            final principal = kit.slot == premier.slot;
            final mise = principal
                ? aPhoto
                : KitPhotos.specific(photo, kit.slot) != null;
            return NuitLigne(
              key: ValueKey('photo-${kit.slot.id}'),
              avant: PlayerAvatar(
                photoUrl: mise ? photo : null,
                kit: kit,
                size: 46,
              ),
              nom: kit.label,
              dit: principal
                  ? 'Ta photo par défaut, affichée partout.'
                  : !aPhoto
                      ? 'Mets d’abord la photo « ${premier.label} ».'
                      : mise
                          ? 'Affichée quand le match se joue avec ce maillot.'
                          : 'Pas de photo : c’est celle par défaut qui '
                              's’affiche.',
              etat: mise ? 'Changer' : 'Ajouter',
              onTap: occupe || (!principal && !aPhoto)
                  ? null
                  : () => _changePhoto(kit: principal ? null : kit),
            );
          }(),
      ]),
    );
  }
}
