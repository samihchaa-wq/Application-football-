part of 'auth_register_page.dart';

enum _Champ {
  code,
  club,
  court,
  prenom,
  nom,
  email,
  secret,
  encore,
  age,
  cgu,
  contrat
}

/// L'inscription en quatre étapes : ton club, toi, ton mot de passe, l'âge et
/// les conditions. Ce qui est écrit reste, qu'on avance ou qu'on revienne.
extension _InscriptionNuit on _AuthRegisterPageState {
  bool get _cree => _mode == RegisterMode.create;

  void _va(int etape) => _redessine(() {
        _avance = etape > _etape;
        _etape = etape;
        _fautes = const {};
        _formError = null;
      });

  /// Le message part dès qu'on corrige.
  void _corrige(_Champ champ) {
    if (_fautes.containsKey(champ)) {
      _redessine(() => _fautes = {..._fautes}..remove(champ));
    }
  }

  Future<void> _quitte() async {
    if (_submitting) return;
    if (_aSaisi && !await _confirmeSortie(context)) return;
    if (mounted) context.go('/auth/sign-in');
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
        for (final (champ, texte, mot) in [
          (_Champ.prenom, _firstNameController.text.trim(), 'ton prénom'),
          (_Champ.nom, _lastNameController.text.trim(), 'ton nom'),
        ]) {
          if (texte.isEmpty) {
            f[champ] = 'Écris $mot.';
          } else if (!isValidPersonName(texte)) {
            f[champ] = 'Seulement des lettres.';
          }
        }
        final email = _emailController.text.trim();
        if (email.isEmpty) {
          f[_Champ.email] = 'Indique ton adresse e-mail.';
        } else if (!looksLikeEmail(email)) {
          f[_Champ.email] = 'Cette adresse e-mail n’est pas valide.';
        }
      case 3:
        if (PasswordPolicy.validate(_passwordController.text) case final mot?) {
          f[_Champ.secret] = mot;
        } else if (_passwordController.text != _confirmController.text) {
          f[_Champ.encore] = 'Les deux mots de passe ne correspondent pas.';
        }
      case _:
        if (_ageConfirmation == null) {
          f[_Champ.age] = 'Indique si tu as 15 ans ou plus.';
        }
        if (!_acceptedTerms) {
          f[_Champ.cgu] = 'Coche cette case pour créer ton compte.';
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
    } else if (_etape < 4) {
      _va(_etape + 1);
    } else {
      _submit();
    }
  }

  Widget _nuit() => NuitPage(
        titre: _cree ? 'Créer mon club' : 'Créer mon compte',
        surRetour: () {
          if (_submitting) return;
          _etape == 1 ? _quitte() : _va(_etape - 1);
        },
        fixe: AuthEtapes(_etape, 4),
        bas: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_formError case final mot?)
              Padding(
                key: const Key('register-form-error'),
                padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
                child: AuthFaute(mot),
              ),
            NuitBouton.rouge(
              _submitting
                  ? 'Création en cours…'
                  : _etape < 4
                      ? 'Continuer'
                      : _cree
                          ? 'Créer mon club'
                          : 'Créer mon compte',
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
              3 => _etapeSecret(),
              _ => _etapeAccord(),
            },
          ),
          // Présent dès la première étape : son jeton est prêt à la fin.
          if (_captchaEnabled)
            CaptchaField(
              key: const Key('register-captcha'),
              siteKey: widget.captchaSiteKey,
              controller: _captchaController,
              onToken: (token) => _captchaToken = token,
            ),
        ],
      );

  List<Widget> _etapeClub() => [
        const Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: Center(child: AuthLogo(hauteur: 112)),
        ),
        NuitBulle(
          titre: 'Ton club',
          interieur: NuitBulle.dans,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
              SizedBox(height: _cree ? 14 : 16),
              if (_cree) ...[
                Text(
                  'Tu deviens l’administrateur du club et tu invites tes '
                  'joueurs.',
                  style: NuitTexte.texte.enGris,
                ),
                const SizedBox(height: 14),
                NuitChamp(
                  champKey: const Key('register-club-name'),
                  nom: 'Nom du club',
                  controleur: _clubNameController,
                  majuscules: TextCapitalization.words,
                  action: TextInputAction.next,
                  erreur: _fautes[_Champ.club],
                  surChange: (_) => _corrige(_Champ.club),
                ),
                const SizedBox(height: 14),
                NuitChamp(
                  champKey: const Key('register-club-short-name'),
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
                  champKey: const Key('register-invite-code'),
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
        Center(child: AuthLien('J’ai déjà un compte', onTap: _quitte)),
      ];

  List<Widget> _etapeToi() => [
        NuitBulle(
          titre: 'Toi',
          interieur: NuitBulle.dans,
          child: AutofillGroup(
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
                  action: TextInputAction.next,
                  remplissage: const [AutofillHints.familyName],
                  erreur: _fautes[_Champ.nom],
                  surChange: (_) => _corrige(_Champ.nom),
                ),
                const SizedBox(height: 14),
                NuitChamp(
                  champKey: const Key('register-email'),
                  nom: 'Adresse e-mail',
                  controleur: _emailController,
                  clavier: TextInputType.emailAddress,
                  action: TextInputAction.done,
                  remplissage: const [AutofillHints.email],
                  aide: _cree
                      ? 'Obligatoire pour créer un club\u00A0: abonnement et '
                          'récupération du compte.'
                      : 'Sert à retrouver ton compte. Un lien de confirmation '
                          'te sera envoyé.',
                  erreur: _fautes[_Champ.email],
                  surChange: (_) => _corrige(_Champ.email),
                  surEnvoi: (_) => _continue(),
                ),
              ],
            ),
          ),
        ),
      ];

  List<Widget> _etapeSecret() => [
        NuitBulle(
          titre: 'Ton mot de passe',
          interieur: NuitBulle.dans,
          child: AuthSecret(
            nom: 'Mot de passe',
            nomEncore: 'Répète le mot de passe',
            secret: _passwordController,
            encore: _confirmController,
            erreur: _fautes[_Champ.secret],
            erreurEncore: _fautes[_Champ.encore],
            surChange: () {
              _corrige(_Champ.secret);
              _corrige(_Champ.encore);
            },
            surEnvoi: _continue,
          ),
        ),
      ];

  List<Widget> _etapeAccord() => [
        ConsentFields(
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
        ),
        if (!_cree)
          const NuitAvis(
            or: false,
            icone: NuitIcones.info,
            texte: 'Le compte sera accessible après validation par un admin du '
                'club.',
          ),
      ];
}
