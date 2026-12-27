import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/auth/presentation/auth_nuit.dart';
import 'package:petit_filet/core/security/password_policy.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/two_factor_prompt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

class ForcedPasswordChangePage extends ConsumerStatefulWidget {
  const ForcedPasswordChangePage({super.key});

  @override
  ConsumerState<ForcedPasswordChangePage> createState() =>
      _ForcedPasswordChangePageState();
}

class _ForcedPasswordChangePageState
    extends ConsumerState<ForcedPasswordChangePage> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscure = true;
  bool _isVerifyingRecovery = false;
  bool _recoveryTokenVerified = false;
  String? _recoveryError;

  /// Sous chaque champ, ce qui ne va pas (nouveau design).
  String? _erreurSecret;
  String? _erreurEncore;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<bool> _verifyRecoveryToken(Uri uri) async {
    if (_recoveryTokenVerified) return true;

    final tokenHash = uri.queryParameters['token_hash'];
    if (tokenHash == null || tokenHash.isEmpty) {
      // Sans jeton, aucun droit de changer le mot de passe : une session déjà
      // ouverte (téléphone prêté) ne suffit pas, sinon on contournerait la
      // demande de l'ancien mot de passe du Profil. Les liens envoyés par
      // l'appli portent toujours un jeton.
      setState(() {
        _recoveryError =
            'Ce lien de réinitialisation est incomplet ou n’est plus valide. '
            'Refais la demande avec «\u00A0Mot de passe oublié\u00A0» sur l’écran de '
            'connexion.';
      });
      return false;
    }

    setState(() {
      _isVerifyingRecovery = true;
      _recoveryError = null;
    });
    try {
      final response = await Supabase.instance.client.auth.verifyOTP(
        tokenHash: tokenHash,
        type: OtpType.recovery,
      );
      if (response.session == null) {
        throw const AuthException(
          'Aucune session créée après validation du lien de récupération.',
        );
      }
      if (!mounted) return false;
      setState(() {
        _isVerifyingRecovery = false;
        _recoveryTokenVerified = true;
      });
      return true;
    } on AuthException {
      if (!mounted) return false;
      setState(() {
        _isVerifyingRecovery = false;
        _recoveryError =
            'Ce lien a expiré ou a déjà été utilisé. Demandes-en un nouveau '
            'avec «\u00A0Mot de passe oublié\u00A0?\u00A0», ou à un administrateur.';
      });
      return false;
    } catch (_) {
      if (!mounted) return false;
      setState(() {
        _isVerifyingRecovery = false;
        _recoveryError =
            'Le lien n’a pas pu être vérifié. Vérifie ta connexion et réessaie.';
      });
      return false;
    }
  }

  Future<void> _submit() async {
    final password = _passwordController.text;
    final passwordError = PasswordPolicy.validate(password);
    if (NouveauDesign.actif) {
      final encore = password == _confirmController.text
          ? null
          : 'Les deux mots de passe ne correspondent pas.';
      setState(() {
        _erreurSecret = passwordError;
        _erreurEncore = passwordError == null ? encore : null;
      });
      if (passwordError != null || encore != null) return;
    }
    if (passwordError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(passwordError)),
      );
      return;
    }
    if (password != _confirmController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Les deux mots de passe ne correspondent pas.'),
        ),
      );
      return;
    }

    final uri = GoRouterState.of(context).uri;
    final isRecovery = uri.queryParameters['recovery'] == '1';
    if (isRecovery && !await _verifyRecoveryToken(uri)) return;
    if (!mounted) return;
    // Compte protégé par un code : sans lui, le serveur refuse le changement.
    if (!await confirmTwoFactorForSensitiveAction(context, ref)) return;
    if (!mounted) return;

    final success = await ref
        .read(authControllerProvider.notifier)
        .updatePassword(password);
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nouveau mot de passe enregistré.')),
      );
      if (isRecovery) {
        context.go('/matches');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final isRecovery =
        GoRouterState.of(context).uri.queryParameters['recovery'] == '1';
    final isBusy = state.isBusy || _isVerifyingRecovery;
    final error = _recoveryError ?? state.error;

    if (NouveauDesign.actif) {
      return _nuit(state, isRecovery, isBusy, error ?? '');
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Nouveau mot de passe',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isRecovery
                            ? 'Choisis maintenant ton nouveau mot de passe.'
                            : 'Tu es connecté avec un mot de passe temporaire. '
                                'Choisis maintenant ton mot de passe définitif.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      // Un AutofillGroup dédié + un seul champ marqué
                      // "newPassword" : avec deux champs identiquement
                      // tagués, certains navigateurs (Safari en particulier)
                      // confondent les deux champs après la confirmation et
                      // le premier redevient impossible à retoucher (le
                      // clavier ne se réaffiche plus).
                      AutofillGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _passwordController,
                              textInputAction: TextInputAction.next,
                              obscureText: _obscure,
                              autofocus: true,
                              autofillHints: const [AutofillHints.newPassword],
                              decoration: InputDecoration(
                                labelText: 'Nouveau mot de passe',
                                helperText: PasswordPolicy.helperText,
                                suffixIcon: IconButton(
                                  tooltip: _obscure
                                      ? 'Afficher le mot de passe'
                                      : 'Masquer le mot de passe',
                                  onPressed: () =>
                                      setState(() => _obscure = !_obscure),
                                  icon: Icon(
                                    _obscure
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _confirmController,
                              textInputAction: TextInputAction.done,
                              obscureText: _obscure,
                              decoration: const InputDecoration(
                                labelText: 'Confirmer le mot de passe',
                              ),
                              onSubmitted: (_) {
                                if (!isBusy) _submit();
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: isBusy ? null : _submit,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (isBusy) ...[
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: PfProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 8)
                          ],
                          Flexible(
                              child: Text(
                            _isVerifyingRecovery
                                ? 'Vérification du lien…'
                                : 'Enregistrer mon mot de passe',
                          ))
                        ]),
                      ),
                      if ((error ?? '').isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      // Lien périmé : sans cette sortie, il fallait rouvrir
                      // l'application pour en demander un autre.
                      if (isRecovery) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed:
                              isBusy ? null : () => context.go('/accueil'),
                          child: Text(
                            state.isAuthenticated
                                ? 'Revenir à l’accueil'
                                : 'Retour à la connexion',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _nuit(AuthState auth, bool lien, bool occupe, String erreur) =>
      NuitPage(
        titre: 'Nouveau mot de passe',
        // Pas de sortie : il faut le changer.
        retour: false,
        bas: NuitBouton.rouge(
          _isVerifyingRecovery
              ? 'Vérification du lien…'
              : 'Enregistrer mon mot de passe',
          occupe: occupe,
          onTap: _submit,
        ),
        enfants: [
          if (erreur.isNotEmpty) NuitAvis(texte: sansCoupe(erreur)),
          NuitBulle(
            interieur: NuitBulle.dans,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  lien
                      ? 'Choisis maintenant ton nouveau mot de passe.'
                      : 'Tu es connecté avec un mot de passe temporaire. '
                          'Choisis maintenant ton mot de passe définitif.',
                  style: NuitTexte.texte.enGris,
                ),
                const SizedBox(height: 14),
                AuthSecret(
                  nom: 'Nouveau mot de passe',
                  nomEncore: 'Confirmer le mot de passe',
                  secret: _passwordController,
                  encore: _confirmController,
                  erreur: _erreurSecret,
                  erreurEncore: _erreurEncore,
                  surChange: () {
                    if (_erreurSecret != null || _erreurEncore != null) {
                      setState(() => _erreurSecret = _erreurEncore = null);
                    }
                  },
                  surEnvoi: () {
                    if (!occupe) _submit();
                  },
                ),
              ],
            ),
          ),
          if (lien)
            Center(
              child: AuthLien(
                auth.isAuthenticated
                    ? 'Revenir à l’accueil'
                    : 'Retour à la connexion',
                onTap: occupe ? null : () => context.go('/accueil'),
              ),
            ),
        ],
      );
}
