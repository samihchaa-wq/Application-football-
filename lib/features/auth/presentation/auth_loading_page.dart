import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AuthLoadingPage extends ConsumerStatefulWidget {
  const AuthLoadingPage({super.key});

  @override
  ConsumerState<AuthLoadingPage> createState() => _AuthLoadingPageState();
}

class _AuthLoadingPageState extends ConsumerState<AuthLoadingPage> {
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      final auth = ref.read(authControllerProvider);
      final shouldRetry = auth.profile?.isPending == true ||
          (auth.hasSession && auth.profile == null && auth.error != null);
      if (shouldRetry && !auth.isLoading) {
        unawaited(ref.read(authControllerProvider.notifier).refreshProfile());
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final profileUnavailable =
        auth.hasSession && auth.profile == null && auth.error != null;

    if (NouveauDesign.actif) return _nuit(auth, profileUnavailable);

    if (profileUnavailable) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Connexion temporairement indisponible',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w400),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Ta session est toujours active, mais ton profil ne se '
                      'charge pas. Réessaie.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: auth.isLoading
                          ? null
                          : () => ref
                              .read(authControllerProvider.notifier)
                              .refreshProfile(),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (auth.isLoading) ...[
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: PfProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 8)
                        ],
                        Flexible(child: const Text('Réessayer'))
                      ]),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: auth.isLoading
                          ? null
                          : () => ref
                              .read(authControllerProvider.notifier)
                              .signOut(),
                      child: const Text('Se déconnecter'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (auth.profile?.isPending != true) {
      return const Scaffold(
        body: Center(
          child: PfLoader.page(
            message: 'Préparation de ton espace…',
            semanticLabel: 'Préparation de ton espace',
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Compte en attente de validation',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w400,
                        ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Un responsable doit encore accepter ton inscription.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: auth.isLoading
                        ? null
                        : () => ref
                            .read(authControllerProvider.notifier)
                            .refreshProfile(),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (auth.isLoading) ...[
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: PfProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8)
                      ],
                      Flexible(child: const Text('Vérifier maintenant'))
                    ]),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: auth.isLoading
                        ? null
                        : () =>
                            ref.read(authControllerProvider.notifier).signOut(),
                    child: const Text('Se déconnecter'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _nuit(AuthState auth, bool panne) {
    final attente = auth.profile?.isPending == true;
    if (!panne && !attente) {
      return const NuitPage(
        titre: '',
        retour: false,
        centre: true,
        enfants: [NuitSeule.attend(titre: 'Préparation de ton espace…')],
      );
    }
    final controleur = ref.read(authControllerProvider.notifier);
    return NuitPage(
      titre: '',
      retour: false,
      centre: true,
      enfants: [
        if (panne)
          const NuitSeule(
            ton: NuitTon.clair,
            icone: NuitIcones.erreur,
            titre: 'Connexion temporairement indisponible',
            texte: 'Ta session est toujours active, mais ton profil ne se '
                'charge pas. Réessaie.',
          )
        else
          const NuitSeule(
            ton: NuitTon.clair,
            icone: NuitIcones.hourglass,
            titre: 'Compte en attente de validation',
            texte: 'Un responsable doit encore accepter ton inscription.',
          ),
      ],
      bas: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NuitBouton.rouge(
            panne ? 'Réessayer' : 'Vérifier maintenant',
            occupe: auth.isLoading,
            onTap: controleur.refreshProfile,
          ),
          const SizedBox(height: 8),
          NuitBouton.noir(
            'Se déconnecter',
            onTap: auth.isLoading ? null : controleur.signOut,
          ),
        ],
      ),
    );
  }
}
