part of 'auth_sign_in_page.dart';

extension _ConnexionNuit on _AuthSignInPageState {
  Widget _nuit(AuthState auth) {
    final erreur = auth.error ?? '';
    final id = _usernameController.text.trim();
    void efface(String _) => _redessine(() {});
    return AuthAccueil(
      phrase: 'L’application de gestion sportive de ton équipe.',
      enfants: [
        if (auth.notice case final mot? when erreur.isEmpty)
          NuitAvis(
            key: const Key('sign-in-notice'),
            texte: mot,
            icone: NuitIcones.check,
            or: false,
          ),
        NuitBulle(
          interieur: NuitBulle.dans,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NuitChamp(
                nom: 'E-mail ou identifiant',
                controleur: _usernameController,
                clavier: TextInputType.emailAddress,
                action: TextInputAction.next,
                remplissage: const [AutofillHints.username],
                erreur: _manque && id.isEmpty
                    ? 'Écris ton e-mail ou ton identifiant.'
                    : null,
                surChange: efface,
              ),
              const SizedBox(height: 14),
              NuitMotDePasse(
                nom: 'Mot de passe',
                controleur: _passwordController,
                action: TextInputAction.done,
                erreur: _manque && _passwordController.text.isEmpty
                    ? 'Écris ton mot de passe.'
                    : erreur.isEmpty
                        ? null
                        : erreur,
                surChange: efface,
                surEnvoi: (_) {
                  if (!auth.isLoading) _submit();
                },
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 6),
                  child: AuthLien(
                    'Mot de passe oublié\u00A0?',
                    onTap: auth.isLoading ? null : _forgotPassword,
                  ),
                ),
              ),
              NuitBouton.rouge(
                auth.isLoading ? 'Connexion…' : 'Se connecter',
                occupe: auth.isLoading,
                onTap: _submit,
              ),
              const SizedBox(height: 10),
              NuitBouton.noir(
                'Créer mon compte',
                onTap:
                    auth.isLoading ? null : () => context.go('/auth/register'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

extension _OubliNuit on _ForgotPasswordDialogState {
  Widget _nuit() => _sent
      ? NuitBoite(
          titre: 'Mot de passe oublié',
          texte: 'Si cette adresse est confirmée sur un compte, un lien vient '
              'd’être envoyé. Il est valable une heure.',
          ecart: 16,
          contenu: Text(
            'Rien reçu\u00A0? Regarde dans les courriers indésirables.',
            style: NuitTexte.texte,
          ),
          bas: NuitBouton.rouge(
            'Compris',
            onTap: () => Navigator.pop(context),
          ),
        )
      : NuitBoite(
          titre: 'Mot de passe oublié',
          texte: '${sansCoupe('Saisis l’adresse e-mail')} confirmée sur ton '
              'compte\u00A0: tu recevras un lien. Sans adresse confirmée, '
              'demande à un administrateur de réinitialiser ton mot de passe.',
          ecart: 16,
          contenu: NuitChamp(
            nom: 'Adresse e-mail',
            controleur: _controller,
            clavier: TextInputType.emailAddress,
            remplissage: const [AutofillHints.email],
            erreur: _error,
            surEnvoi: (_) => _send(),
          ),
          bas: NuitDuo(
            NuitBouton.noir(
              'Annuler',
              onTap: _sending ? null : () => Navigator.pop(context),
            ),
            NuitBouton.rouge(
              _sending ? 'Envoi…' : 'Envoyer le lien',
              occupe: _sending,
              onTap: _send,
            ),
          ),
        );
}
