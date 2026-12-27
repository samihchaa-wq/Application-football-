import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/auth/presentation/auth_nuit.dart';
import 'package:petit_filet/core/widgets/pf_auth_surface.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/auth/data/account_email_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Confirmations déjà lancées pendant cette session, par jeton. Le lien ne
/// sert qu'une fois : si la page se relance (même jeton, quelques secondes
/// plus tard), elle reprend la réponse de la première demande au lieu d'en
/// refaire une, qui afficherait « lien déjà utilisé » après un succès.
final confirmEmailAttemptsProvider =
    Provider<Map<String, Future<bool>>>((ref) => {});

/// Page ouverte par le lien reçu par e-mail : elle confirme l'adresse. Elle
/// fonctionne connecté ou non, depuis n'importe quel appareil : le lien porte
/// lui-même la preuve.
class ConfirmEmailPage extends ConsumerStatefulWidget {
  const ConfirmEmailPage({super.key, required this.token});

  final String? token;

  @override
  ConsumerState<ConfirmEmailPage> createState() => _ConfirmEmailPageState();
}

enum _ConfirmState { checking, confirmed, invalid, failed }

class _ConfirmEmailPageState extends ConsumerState<ConfirmEmailPage> {
  _ConfirmState _state = _ConfirmState.checking;

  @override
  void initState() {
    super.initState();
    _confirm();
  }

  Future<void> _confirm() async {
    final token = widget.token;
    if (token == null || token.isEmpty) {
      setState(() => _state = _ConfirmState.invalid);
      return;
    }
    setState(() => _state = _ConfirmState.checking);
    try {
      final attempts = ref.read(confirmEmailAttemptsProvider);
      final attempt = attempts[token] ??=
          ref.read(accountEmailRepositoryProvider).confirm(token);
      final bool confirmed;
      try {
        confirmed = await attempt;
      } catch (_) {
        // Une panne ne doit pas bloquer le nouvel essai : on l'oublie.
        attempts.remove(token);
        rethrow;
      }
      if (!mounted) return;
      if (confirmed) {
        // Le profil affiché dans l'application doit montrer l'adresse
        // confirmée.
        if (ref.read(authControllerProvider).isAuthenticated) {
          await ref.read(authControllerProvider.notifier).refreshProfile();
        }
        if (!mounted) return;
      }
      setState(
        () => _state =
            confirmed ? _ConfirmState.confirmed : _ConfirmState.invalid,
      );
    } catch (_) {
      if (mounted) setState(() => _state = _ConfirmState.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (title, message) = switch (_state) {
      _ConfirmState.checking => (
          'Confirmation en cours…',
          'Un instant.',
        ),
      _ConfirmState.confirmed => (
          'Adresse confirmée',
          'Tu pourras retrouver ton compte par e-mail si tu perds ton mot de '
              'passe.',
        ),
      _ConfirmState.invalid => (
          'Lien invalide',
          'Ce lien a déjà servi, a expiré ou est incomplet. Demande un nouveau '
              'lien depuis ton profil.',
        ),
      _ConfirmState.failed => (
          'Confirmation impossible',
          'La confirmation n’a pas pu aboutir pour l’instant. Réessaie dans un '
              'moment.',
        ),
    };

    if (NouveauDesign.actif) {
      final attend = _state == _ConfirmState.checking;
      return AuthAccueil(
        enfants: [
          NuitSeule(
            icone: switch (_state) {
              _ConfirmState.checking => null,
              _ConfirmState.confirmed => NuitIcones.check,
              _ConfirmState.invalid => NuitIcones.lien,
              _ConfirmState.failed => NuitIcones.erreur,
            },
            titre: title,
            texte: sansCoupe(message),
            ton: NuitTon.clair,
            bouton: attend
                ? null
                : _state == _ConfirmState.failed
                    ? NuitBouton.rouge('Réessayer', onTap: _confirm)
                    : NuitBouton.rouge(
                        ref.watch(authControllerProvider).isAuthenticated
                            ? 'Retour à l’application'
                            : 'Se connecter',
                        onTap: () => context.go('/matches'),
                      ),
          ),
        ],
      );
    }

    return PfAuthSurface(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          if (_state == _ConfirmState.checking)
            const Center(child: PfProgressIndicator())
          else if (_state == _ConfirmState.failed)
            FilledButton(onPressed: _confirm, child: const Text('Réessayer'))
          else
            FilledButton(
              onPressed: () => context.go('/matches'),
              child: Text(
                ref.watch(authControllerProvider).isAuthenticated
                    ? 'Retour à l’application'
                    : 'Se connecter',
              ),
            ),
        ],
      ),
    );
  }
}
