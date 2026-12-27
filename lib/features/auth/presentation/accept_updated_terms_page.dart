import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/consent_fields.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/legal/domain/legal_documents.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:petit_filet/features/profile/presentation/my_data_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Les CGU ou la politique de confidentialité ont changé depuis l'accord de
/// ce compte : il accepte la nouvelle version pour continuer, ou supprime son
/// compte. L'accord est enregistré comme à l'inscription (version, date,
/// déclaration d'âge).
class AcceptUpdatedTermsPage extends ConsumerStatefulWidget {
  const AcceptUpdatedTermsPage({super.key});

  @override
  ConsumerState<AcceptUpdatedTermsPage> createState() =>
      _AcceptUpdatedTermsPageState();
}

class _AcceptUpdatedTermsPageState
    extends ConsumerState<AcceptUpdatedTermsPage> {
  AgeConfirmation? _age;
  bool _accepted = false;
  bool _busy = false;
  bool _ageInitialized = false;

  /// Touché trop tôt : ce qui manque s'écrit dessous (nouveau design).
  bool _manque = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ageInitialized) return;
    _ageInitialized = true;
    // La déclaration d'âge déjà faite est reprise : la personne la confirme
    // ou la corrige.
    final previous = ref.read(authControllerProvider).profile?.ageConfirmation;
    for (final value in AgeConfirmation.values) {
      if (value.serverValue == previous) _age = value;
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _accept() async {
    final age = _age;
    if (age == null || !_accepted) {
      if (NouveauDesign.actif) setState(() => _manque = true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(personalDataRepositoryProvider).acceptTerms(
            version: legalVersion,
            ageConfirmation: age.serverValue,
          );
      // Le profil rechargé porte la nouvelle version : le routeur laisse
      // alors entrer dans l'application.
      await ref.read(authControllerProvider.notifier).refreshProfile();
    } catch (_) {
      if (mounted) {
        _showMessage('Ton accord n’a pas pu être enregistré. Réessaie.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const DeleteAccountDialog(),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(personalDataRepositoryProvider).deleteMyAccount();
      if (!mounted) return;
      await ref
          .read(authControllerProvider.notifier)
          .signOutAfterAccountDeletion();
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) _showMessage('La suppression du compte a échoué.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canAccept = !_busy && _age != null && _accepted;
    // Première connexion : aucune version n'a encore été acceptée.
    final firstTime =
        ref.watch(authControllerProvider).profile?.termsVersion == null;

    if (NouveauDesign.actif) return _nuit(firstTime);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        firstTime
                            ? 'Avant de commencer'
                            : 'Les conditions ont changé',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        firstTime
                            ? 'Pour utiliser l’application, lis les '
                                'conditions d’utilisation et la politique de '
                                'confidentialité, puis accepte-les.'
                            : 'Les conditions d’utilisation ou la politique '
                                'de confidentialité ont été mises à jour. '
                                'Pour continuer à utiliser l’application, '
                                'lis-les et accepte la nouvelle version.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Version du ${legalVersionDate(legalVersion)}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      ConsentFields(
                        ageConfirmation: _age,
                        acceptedTerms: _accepted,
                        enabled: !_busy,
                        onAgeChanged: (value) => setState(() => _age = value),
                        onTermsChanged: (value) =>
                            setState(() => _accepted = value),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        key: const Key('accept-updated-terms'),
                        onPressed: canAccept ? _accept : null,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (_busy) ...[
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: PfProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 8)
                          ],
                          Flexible(child: const Text('Accepter et continuer'))
                        ]),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Tu ne veux pas accepter\u00A0? Tu peux supprimer ton '
                        'compte, ou simplement te déconnecter.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        children: [
                          TextButton(
                            key: const Key('updated-terms-sign-out'),
                            onPressed: _busy
                                ? null
                                : () => ref
                                    .read(authControllerProvider.notifier)
                                    .signOut(),
                            child: const Text('Me déconnecter'),
                          ),
                          TextButton(
                            key: const Key('updated-terms-delete-account'),
                            style: TextButton.styleFrom(
                              foregroundColor: theme.colorScheme.error,
                            ),
                            onPressed: _busy ? null : _delete,
                            child: const Text('Supprimer mon compte'),
                          ),
                        ],
                      ),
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

  Widget _nuit(bool premiere) => NuitPage(
        titre: premiere ? 'Avant de commencer' : 'Les conditions ont changé',
        retour: false,
        bas: NuitBouton.rouge(
          'Accepter et continuer',
          key: const Key('accept-updated-terms'),
          occupe: _busy,
          onTap: _accept,
        ),
        enfants: [
          NuitBulle(
            interieur: NuitBulle.dans,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  sansCoupe(premiere
                      ? 'Pour utiliser l’application, lis les conditions '
                          'd’utilisation et la politique de confidentialité, '
                          'puis accepte-les.'
                      : 'Les conditions d’utilisation ou la politique de '
                          'confidentialité ont été mises à jour. Pour '
                          'continuer à utiliser l’application, lis-les et '
                          'accepte la nouvelle version.'),
                  style: NuitTexte.texte.enGris,
                ),
                const SizedBox(height: 8),
                Text(
                  'Version du ${nuitJourEnMots(DateTime.parse(legalVersion), annee: true)}',
                  style: NuitTexte.petit.enGris,
                ),
              ],
            ),
          ),
          ConsentFields(
            ageConfirmation: _age,
            acceptedTerms: _accepted,
            enabled: !_busy,
            onAgeChanged: (value) => setState(() => _age = value),
            onTermsChanged: (value) => setState(() => _accepted = value),
            manqueAge: _manque && _age == null
                ? 'Indique si tu as 15 ans ou plus.'
                : null,
            manqueAccord: _manque && !_accepted
                ? 'Coche cette case pour continuer.'
                : null,
          ),
          NuitBulle(
            titre: 'Tu ne veux pas accepter\u00A0?',
            interieur: NuitBulle.dans,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Tu peux supprimer ton compte, ou simplement te '
                  'déconnecter.',
                  style: NuitTexte.texte.enGris,
                ),
                const SizedBox(height: 12),
                NuitDuo(
                  NuitBouton.noir(
                    'Me déconnecter',
                    key: const Key('updated-terms-sign-out'),
                    onTap: _busy
                        ? null
                        : () =>
                            ref.read(authControllerProvider.notifier).signOut(),
                  ),
                  NuitBouton.noir(
                    'Supprimer mon compte',
                    key: const Key('updated-terms-delete-account'),
                    onTap: _busy ? null : _delete,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}
