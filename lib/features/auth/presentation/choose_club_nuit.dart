part of 'choose_club_page.dart';

enum _Champ { code, club, court, prenom, nom, age, cgu, contrat }

/// Les mêmes étapes que l'inscription, sans l'e-mail ni le mot de passe.
extension _ChoixNuit on _ChooseClubPageState {
  bool get _cree => _mode == RegisterMode.create;

  void _va(int etape) => _redessine(() {
        _avance = etape > _etape;
        _etape = etape;
        _fautes = const {};
        _error = null;
      });

  void _corrige(_Champ champ) {
    if (_fautes.containsKey(champ)) {
      _redessine(() => _fautes = {..._fautes}..remove(champ));
    }
  }

  Map<_Champ, String> _manques() {
    final f = <_Champ, String>{};
    switch (_etape) {
      case 1 when _cree:
        final club = _clubNameController.text.trim();
        if (club.length < 2 || club.length > 80) {
          f[_Champ.club] = club.isEmpty
              ? 'Écris le nom du club.'
              : 'Le nom du club doit compter entre 2 et 80 caractères.';
        }
        if (_clubShortNameController.text.trim().length > 12) {
          f[_Champ.court] = 'Le nom court ne doit pas dépasser 12 caractères.';
        }
      case 1:
        if (!inviteCodePattern
            .hasMatch(normalizeInviteCode(_inviteCodeController.text))) {
          f[_Champ.code] = 'Saisis le code d’invitation de ton club\u00A0: '
              '8 à 12 lettres ou chiffres.';
        }
      case 2:
        if (_firstNameController.text.trim().length < 2) {
          f[_Champ.prenom] = 'Écris ton prénom.';
        }
        if (_lastNameController.text.trim().length < 2) {
          f[_Champ.nom] = 'Écris ton nom.';
        }
      case _:
        if (_ageConfirmation == null) {
          f[_Champ.age] = 'Indique si tu as 15 ans ou plus.';
        }
        if (!_acceptedTerms) {
          f[_Champ.cgu] = 'Coche cette case pour continuer.';
        }
        if (_cree && !_acceptedClubContract) {
          f[_Champ.contrat] = 'Coche cette case pour créer le club.';
        }
    }
    return f;
  }

  void _continue() {
    if (_submitting) return;
    final manques = _manques();
    if (manques.isNotEmpty) {
      _redessine(() => _fautes = manques);
    } else if (_etape < 3) {
      _va(_etape + 1);
    } else {
      _submit();
    }
  }

  Widget _nuit() => PopScope(
        canPop: _etape == 1,
        onPopInvokedWithResult: (parti, _) {
          if (!parti && !_submitting) _va(_etape - 1);
        },
        child: NuitPage(
          titre: 'Ton club',
          retour: _etape > 1,
          surRetour: () {
            if (!_submitting) _va(_etape - 1);
          },
          fixe: AuthEtapes(_etape, 3),
          bas: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error case final mot?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
                  child: AuthFaute(mot),
                ),
              NuitBouton.rouge(
                _submitting
                    ? 'En cours…'
                    : _etape < 3
                        ? 'Continuer'
                        : _cree
                            ? 'Créer mon club'
                            : 'Rejoindre le club',
                occupe: _submitting,
                onTap: _continue,
              ),
            ],
          ),
          enfants: [
            AuthGlisse(
              etape: _etape,
              avance: _avance,
              enfants: switch (_etape) {
                1 => _etapeClub(),
                2 => _etapeToi(),
                _ => [_etapeAccord()],
              },
            ),
          ],
        ),
      );

  List<Widget> _etapeClub() => [
        const Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: Center(child: AuthLogo(hauteur: 112)),
        ),
        NuitBulle(
          interieur: NuitBulle.dans,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${sansCoupe('Rejoins ton club ou crée-le.')} Un compte = un seul club\u00A0: '
                'pour jouer dans un autre club, crée un second compte.',
                style: NuitTexte.texte.enGris,
              ),
              const SizedBox(height: 16),
              NuitOnglets<RegisterMode>(
                nom: 'Rejoindre ou créer',
                dedans: true,
                choix: const [
                  (RegisterMode.join, 'Rejoindre un club'),
                  (RegisterMode.create, 'Créer un club'),
                ],
                valeur: _mode,
                onChange: (m) => _redessine(() {
                  _mode = m;
                  _fautes = const {};
                }),
              ),
              const SizedBox(height: 16),
              if (_cree) ...[
                NuitChamp(
                  champKey: const Key('choose-club-name'),
                  nom: 'Nom du club',
                  controleur: _clubNameController,
                  majuscules: TextCapitalization.words,
                  action: TextInputAction.next,
                  erreur: _fautes[_Champ.club],
                  surChange: (_) => _corrige(_Champ.club),
                ),
                const SizedBox(height: 14),
                NuitChamp(
                  nom: 'Nom court (facultatif)',
                  controleur: _clubShortNameController,
                  majuscules: TextCapitalization.characters,
                  action: TextInputAction.done,
                  erreur: _fautes[_Champ.court],
                  surChange: (_) => _corrige(_Champ.court),
                  surEnvoi: (_) => _continue(),
                ),
              ] else
                NuitChamp(
                  champKey: const Key('choose-club-code'),
                  nom: 'Code d’invitation du club',
                  controleur: _inviteCodeController,
                  majuscules: TextCapitalization.characters,
                  action: TextInputAction.done,
                  aide: (widget.initialInviteCode ?? '').trim().isEmpty
                      ? 'Un responsable du club te le donne, ou t’envoie le '
                          'lien d’inscription.'
                      : null,
                  erreur: _fautes[_Champ.code],
                  surChange: (_) => _corrige(_Champ.code),
                  surEnvoi: (_) => _continue(),
                ),
            ],
          ),
        ),
        Center(
          child: AuthLien(
            'Se déconnecter',
            onTap: () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ),
      ];

  List<Widget> _etapeToi() => [
        NuitBulle(
          titre: 'Toi',
          interieur: NuitBulle.dans,
          child: Column(
            children: [
              NuitChamp(
                nom: 'Prénom',
                controleur: _firstNameController,
                majuscules: TextCapitalization.words,
                action: TextInputAction.next,
                remplissage: const [AutofillHints.givenName],
                erreur: _fautes[_Champ.prenom],
                surChange: (_) => _corrige(_Champ.prenom),
              ),
              const SizedBox(height: 14),
              NuitChamp(
                nom: 'Nom',
                controleur: _lastNameController,
                majuscules: TextCapitalization.words,
                action: TextInputAction.done,
                remplissage: const [AutofillHints.familyName],
                erreur: _fautes[_Champ.nom],
                surChange: (_) => _corrige(_Champ.nom),
                surEnvoi: (_) => _continue(),
              ),
            ],
          ),
        ),
      ];

  Widget _etapeAccord() => ConsentFields(
        ageConfirmation: _ageConfirmation,
        acceptedTerms: _acceptedTerms,
        enabled: !_submitting,
        onAgeChanged: (v) {
          _corrige(_Champ.age);
          _redessine(() => _ageConfirmation = v);
        },
        onTermsChanged: (v) {
          _corrige(_Champ.cgu);
          _redessine(() => _acceptedTerms = v);
        },
        showClubContract: _cree,
        acceptedClubContract: _acceptedClubContract,
        onClubContractChanged: (v) {
          _corrige(_Champ.contrat);
          _redessine(() => _acceptedClubContract = v);
        },
        manqueAge: _fautes[_Champ.age],
        manqueAccord: _fautes[_Champ.cgu],
        manqueContrat: _fautes[_Champ.contrat],
      );
}
