import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/auth/presentation/auth_nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_auth_surface.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/pf_status_banner.dart';
import 'package:petit_filet/features/auth/data/account_email_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

part 'auth_sign_in_nuit.dart';

class AuthSignInPage extends ConsumerStatefulWidget {
  const AuthSignInPage({super.key, this.initialIdentifier});

  /// Identifiant déjà connu (compte qui vient d'être créé).
  final String? initialIdentifier;

  @override
  ConsumerState<AuthSignInPage> createState() => _AuthSignInPageState();
}

class _AuthSignInPageState extends ConsumerState<AuthSignInPage> {
  late final _usernameController =
      TextEditingController(text: widget.initialIdentifier);
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  /// Ce qui manque, sous chaque champ (nouveau design).
  bool _manque = false;

  void _redessine(VoidCallback f) => setState(f);

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      return setState(() => _manque = true);
    }
    await ref
        .read(authControllerProvider.notifier)
        .signIn(username: username, password: password);
  }

  Future<void> _forgotPassword() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const ForgotPasswordDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final error = authState.error;
    return _nuit(authState);
  }
}

/// Titre du bandeau d'erreur de connexion.
@visibleForTesting
String signInErrorTitle(String error) => error == 'Ce compte n’est pas actif.'
    ? 'Accès refusé'
    : 'Connexion impossible';

/// Texte du bandeau, sans répéter son titre : « Connexion impossible » en
/// titre suivi de « Connexion impossible. Vérifie ton identifiant… » disait
/// deux fois la même chose.
@visibleForTesting
String signInErrorDetail(String error) {
  final title = signInErrorTitle(error);
  final repeated = '$title. ';
  if (error.startsWith(repeated) && error.length > repeated.length) {
    return error.substring(repeated.length);
  }
  return error;
}

/// Mot de passe oublié : un lien est envoyé à l'adresse e-mail confirmée du
/// compte. La réponse est la même que l'adresse soit connue ou non.
class ForgotPasswordDialog extends ConsumerStatefulWidget {
  const ForgotPasswordDialog({super.key});

  @override
  ConsumerState<ForgotPasswordDialog> createState() =>
      _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends ConsumerState<ForgotPasswordDialog> {
  final _controller = TextEditingController();
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    // Le clavier reste actif même quand le bouton est désactivé.
    if (!mounted || _sending || _sent) return;
    final email = _controller.text.trim();
    if (!looksLikeEmail(email)) {
      setState(() => _error = 'Saisis une adresse e-mail valide.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(accountEmailRepositoryProvider)
          .requestPasswordReset(email);
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (mounted) {
        // Les StateError de ce dépôt portent déjà un message en français ;
        // toute autre erreur (réseau, serveur) passe par la traduction au lieu
        // d'afficher son texte technique.
        setState(
          () => _error =
              error is StateError ? error.message : humanizeError(error),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}
