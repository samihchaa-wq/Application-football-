import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/domain/club_start_progress.dart';
import 'package:petit_filet/features/matches/presentation/widgets/guide_accueil_nuit.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _hiddenKey = 'pf-club-start-guide-hidden';

/// Le guide a été masqué sur cet appareil (« Masquer le guide »).
final clubStartGuideHiddenProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_hiddenKey) ?? false;
  } catch (_) {
    return false;
  }
});

/// Avancement du club, lu à partir des données déjà chargées par
/// l'administration (comptes, saison ouverte) et de la fiche du club.
final clubStartProgressProvider =
    FutureProvider.autoDispose.family<ClubStartProgress, bool>((
  ref,
  hasMatches,
) async {
  final dashboard = await ref.watch(adminDashboardProvider.future);
  final club = await ref.watch(myClubProvider.future);
  return ClubStartProgress(
    hasLogo: (club.logoPath ?? '').isNotEmpty,
    hasOpenSeason: dashboard.openSeasonId != null,
    hasMatches: hasMatches,
    activeMembers: dashboard.profiles
        .where((profile) => profile.status == 'active')
        .length,
  );
});

/// Vrai tant que le guide a quelque chose à dire : ni masqué, ni terminé.
final clubStartGuideVisibleProvider =
    Provider.autoDispose.family<bool, bool>((ref, hasMatches) {
  final hidden = ref.watch(clubStartGuideHiddenProvider).valueOrNull ?? true;
  final progress = ref.watch(clubStartProgressProvider(hasMatches)).valueOrNull;
  return !hidden && progress != null && !progress.complete;
});

/// Carte « Bien démarrer » de l'accueil et du Calendrier, pour l'administrateur d'un club
/// qui n'a pas encore de saison, de match ou de joueurs inscrits.
class ClubStartGuide extends ConsumerWidget {
  const ClubStartGuide({
    super.key,
    required this.hasMatches,
    required this.onCreateMatch,
    this.surAccueil = false,
  });

  final bool hasMatches;
  final VoidCallback onCreateMatch;

  /// Le nouveau design en fait une version plus légère sur l'accueil.
  final bool surAccueil;

  Future<void> _hide(WidgetRef ref) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_hiddenKey, true);
    } catch (_) {
      // Au pire, le guide réapparaît à la prochaine ouverture.
    }
    ref.invalidate(clubStartGuideHiddenProvider);
  }

  Widget _nuit(BuildContext context, WidgetRef ref, ClubStartProgress p) =>
      NuitBulle(
        key: const Key('club-start-guide'),
        titre: 'Bien démarrer',
        droite: '${p.doneCount} sur 4',
        dehors: const EdgeInsets.only(bottom: NuitMesures.espace),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              child: Text(
                'Quatre étapes pour lancer ton club, dans cet ordre.',
                style: NuitTexte.texte.enGris,
              ),
            ),
            NuitLignes([
              _EtapeNuit(
                key: const Key('club-start-step-identity'),
                numero: 1,
                faite: p.identityDone,
                nom: 'Logo et couleurs du club',
                dit: 'Réglages du club, puis Identité et maillots.',
                onTap: () => context.push('/admin/club'),
              ),
              _EtapeNuit(
                key: const Key('club-start-step-season'),
                numero: 2,
                faite: p.seasonDone,
                nom: 'Créer la saison',
                dit: 'Sans saison ouverte, aucun match ne peut être créé.',
                onTap: () => context.push('/admin/season'),
              ),
              _EtapeNuit(
                key: const Key('club-start-step-match'),
                numero: 3,
                faite: p.matchDone,
                nom: 'Ajouter le prochain match',
                dit: p.seasonDone
                    ? 'Adversaire, date, heure et lieu.'
                    : 'Possible une fois la saison créée.',
                onTap: p.seasonDone ? onCreateMatch : null,
              ),
              _EtapeNuit(
                key: const Key('club-start-step-players'),
                numero: 4,
                faite: p.playersDone,
                nom: 'Inviter les joueurs',
                dit: 'Envoie le lien d’inscription, puis valide les comptes.',
                onTap: () => context.push('/admin'),
              ),
            ]),
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                key: const Key('club-start-guide-hide'),
                onTap: () => _hide(ref),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                  child: Align(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      'Masquer le guide',
                      style: NuitTexte.texte.copyWith(
                        decoration: TextDecoration.underline,
                        decorationColor: NuitCouleurs.encre,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress =
        ref.watch(clubStartProgressProvider(hasMatches)).valueOrNull;
    if (progress == null ||
        !ref.watch(clubStartGuideVisibleProvider(hasMatches))) {
      return const SizedBox.shrink();
    }

    if (NouveauDesign.actif) {
      return surAccueil
          ? GuideAccueilNuit(
              ou: progress,
              surCreeMatch: onCreateMatch,
              surMasque: () => _hide(ref),
            )
          : _nuit(context, ref, progress);
    }

    final theme = Theme.of(context);
    return Card(
      key: const Key('club-start-guide'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Bien démarrer',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    '${progress.doneCount}/4',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                'Quatre étapes pour lancer ton club, dans cet ordre.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 6),
            _Step(
              key: const Key('club-start-step-identity'),
              done: progress.identityDone,
              title: 'Logo et couleurs du club',
              subtitle: 'Réglages du club › Identité et maillots',
              onTap: () => context.push('/admin/club'),
            ),
            _Step(
              key: const Key('club-start-step-season'),
              done: progress.seasonDone,
              title: 'Créer la saison',
              subtitle: 'Sans saison ouverte, aucun match ne peut être créé.',
              onTap: () => context.push('/admin/season'),
            ),
            _Step(
              key: const Key('club-start-step-match'),
              done: progress.matchDone,
              enabled: progress.seasonDone,
              // « prochain » et non « premier » : un club peut avoir déjà
              // ajouté ses matchs passés.
              title: 'Ajouter le prochain match',
              subtitle: progress.seasonDone
                  ? 'Adversaire, date, heure et lieu.'
                  : 'Possible une fois la saison créée.',
              onTap: onCreateMatch,
            ),
            _Step(
              key: const Key('club-start-step-players'),
              done: progress.playersDone,
              title: 'Inviter les joueurs',
              subtitle:
                  'Envoie le lien d’inscription, puis valide les comptes.',
              onTap: () => context.push('/admin'),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('club-start-guide-hide'),
                onPressed: () => _hide(ref),
                child: const Text('Masquer le guide'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EtapeNuit extends StatelessWidget {
  const _EtapeNuit({
    required this.numero,
    required this.faite,
    required this.nom,
    required this.dit,
    required this.onTap,
    super.key,
  });

  final int numero;
  final bool faite;
  final String nom;
  final String dit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final rond = Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: NuitCouleurs.sol,
        shape: BoxShape.circle,
      ),
      child: faite
          ? const Icon(NuitIcones.check, size: 20, color: NuitCouleurs.gagne)
          : Text(
              '$numero',
              textScaler: TextScaler.noScaling,
              style: NuitTexte.petit,
            ),
    );
    if (!faite) {
      return NuitLigne(avant: rond, nom: nom, dit: dit, onTap: onTap);
    }
    return Semantics(
      label: 'Fait',
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(
          horizontal: NuitMesures.marge,
          vertical: 8,
        ),
        child: Row(
          children: [
            rond,
            const SizedBox(width: 12),
            Expanded(child: Text(nom, style: NuitTexte.texte.enGris)),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    super.key,
    required this.done,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
  });

  final bool done;
  final bool enabled;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.only(right: 8),
      dense: true,
      enabled: enabled && !done,
      leading: Icon(
        done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
        color: done ? scheme.primary : scheme.onSurfaceVariant,
      ),
      title: Text(
        title,
        style: done
            ? const TextStyle(decoration: TextDecoration.lineThrough)
            : null,
      ),
      subtitle: Text(subtitle),
      trailing: done ? null : const Icon(Icons.chevron_right_outlined),
      onTap: done || !enabled ? null : onTap,
    );
  }
}
