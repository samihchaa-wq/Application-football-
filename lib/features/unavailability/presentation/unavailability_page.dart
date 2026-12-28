import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/unavailability/data/player_unavailability_repository.dart';
import 'package:petit_filet/features/unavailability/domain/player_unavailability.dart';
import 'package:petit_filet/features/unavailability/presentation/unavailability_form_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _UnavailabilitySection { mine, club }

/// Module Indisponibilité.
///
/// Tout le monde y déclare ses propres périodes. Les administrateurs ont en
/// plus, derrière la barre « Moi / Équipe », la lecture de toutes celles du
/// club : qui, quand il l'a saisie, quelle période et pour quelle raison.
class UnavailabilityPage extends ConsumerStatefulWidget {
  const UnavailabilityPage({super.key});

  @override
  ConsumerState<UnavailabilityPage> createState() => _UnavailabilityPageState();
}

class _UnavailabilityPageState extends ConsumerState<UnavailabilityPage> {
  _UnavailabilitySection _section = _UnavailabilitySection.mine;

  @override
  Widget build(BuildContext context) {
    final isAdminView = ref.watch(isAdminViewProvider);
    final section = isAdminView ? _section : _UnavailabilitySection.mine;
    return _NuitIndisponibilites(
      club: section == _UnavailabilitySection.club,
      onglets: isAdminView
          ? NuitOnglets<_UnavailabilitySection>(
              choix: const [
                (_UnavailabilitySection.mine, 'Moi'),
                (_UnavailabilitySection.club, 'Équipe'),
              ],
              valeur: section,
              onChange: (v) => setState(() => _section = v),
              nom: 'Moi ou l’équipe',
            )
          : null,
    );
  }
}

class _NuitIndisponibilites extends ConsumerWidget {
  const _NuitIndisponibilites({required this.club, this.onglets});

  final bool club;
  final Widget? onglets;

  /// La plus proche d'abord ; parmi les terminées, la dernière d'abord.
  static List<PlayerUnavailability> _range(Iterable<PlayerUnavailability> l) =>
      l.toList()
        ..sort((a, b) => a.isPast
            ? b.startsOn.compareTo(a.startsOn)
            : a.startsOn.compareTo(b.startsOn));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source =
        club ? clubUnavailabilitiesProvider : myUnavailabilitiesProvider;
    Future<void> relit() async {
      ref.invalidate(source);
      await ref.read(source.future);
    }

    final contenu = ref.watch(source).when(
          skipLoadingOnRefresh: true,
          loading: () => [const PfDelayedReveal(child: NuitSeule.attend())],
          error: (error, _) => [
            NuitSeule(
              icone: NuitIcones.sansReseau,
              titre: 'Chargement impossible',
              texte: humanizeError(error),
              bouton: NuitBouton.noir(
                'Réessayer',
                onTap: () => ref.invalidate(source),
              ),
            ),
          ],
          data: (periodes) => periodes.isEmpty
              ? [
                  if (club)
                    const NuitSeule(
                      icone: NuitIcones.groupe,
                      titre: 'Aucune indisponibilité déclarée',
                      texte: 'Personne n’a signalé d’absence pour le moment.',
                    )
                  else
                    const NuitSeule(
                      icone: NuitIcones.valide,
                      titre: 'Aucune indisponibilité',
                      texte: 'Tu ne seras pas convoqué pendant tes périodes '
                          'd’absence.',
                    ),
                ]
              : [
                  // Bordeaux, la couleur des absents, pour ce qui est en cours.
                  for (final (titre, teinte, garde) in [
                    (
                      'En cours',
                      NuitTeinte.bordeaux,
                      (PlayerUnavailability p) => p.isCurrent
                    ),
                    (
                      'À venir',
                      NuitTeinte.ardoise,
                      (PlayerUnavailability p) => p.isUpcoming
                    ),
                    (
                      'Terminées',
                      NuitTeinte.ardoise,
                      (PlayerUnavailability p) => p.isPast
                    ),
                  ])
                    if (_range(periodes.where(garde)) case final l
                        when l.isNotEmpty)
                      NuitBulle(
                        titre: titre,
                        teinte: teinte,
                        child: NuitLignes([
                          for (final p in l) _NuitPeriode(p, club: club),
                        ]),
                      ),
                ],
        );
    return NuitPage(
      titre: 'Indisponibilité',
      surTire: relit,
      centre:
          onglets == null && ref.watch(source).valueOrNull?.isEmpty != false,
      enfants: [if (onglets != null) onglets!, ...contenu],
      bas: club
          ? null
          : NuitBouton.rouge(
              'Déclarer une indisponibilité',
              onTap: () => showUnavailabilityFormSheet(context),
            ),
    );
  }
}

class _NuitPeriode extends ConsumerWidget {
  const _NuitPeriode(this.p, {required this.club});

  final PlayerUnavailability p;
  final bool club;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = formatUnavailabilityPeriod(p.startsOn, p.endsOn);
    final periode = t[0].toUpperCase() + t.substring(1);
    final nom = p.displayName ?? p.firstName ?? p.lastName ?? 'Joueur';
    final mots = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(club ? nom : periode, style: NuitTexte.texte.enDemi),
        if (club) ...[
          const SizedBox(height: 2),
          Text(periode, style: NuitTexte.texte.enGris),
        ],
        if (p.reason case final raison?) ...[
          const SizedBox(height: 2),
          Text(raison, style: NuitTexte.texte.enGris),
        ],
        if (club) ...[
          const SizedBox(height: 4),
          Text(
            'Saisie le ${formatUnavailabilityDay(p.createdAt.toClub())}',
            style: NuitTexte.petit.enGris,
          ),
        ] else if (!p.isPast) ...[
          const SizedBox(height: 12),
          NuitDuo(
            NuitBouton.noir(
              'Annuler',
              onTap: () => _ActesAbsence._cancel(context, ref, p),
            ),
            NuitBouton.noir(
              'Modifier',
              onTap: () => showUnavailabilityFormSheet(context, existing: p),
            ),
          ),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: club
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: PlayerAvatar(
                    photoUrl: p.photoUrl,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: mots),
              ],
            )
          : mots,
    );
  }
}

class _ActesAbsence {
  const _ActesAbsence();

  static Future<void> _cancel(
    BuildContext context,
    WidgetRef ref,
    PlayerUnavailability unavailability,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    // La page peut être quittée avant la réponse : le message restait alors
    // une erreur, pour une annulation bien faite.
    final container = ProviderScope.containerOf(context, listen: false);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => PfDialogue(
        scrollable: true,
        title: const Text('Annuler cette indisponibilité\u00A0?'),
        content: Text(
          'Tu redeviendras convocable '
          '${formatUnavailabilityPeriod(unavailability.startsOn, unavailability.endsOn)}. '
          'Les matchs concernés repasseront en attente de ta réponse.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Garder'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Annuler la période'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await container
          .read(playerUnavailabilityRepositoryProvider)
          .cancel(unavailability.id);
      container.invalidate(myUnavailabilitiesProvider);
      container.invalidate(clubUnavailabilitiesProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text('Indisponibilité annulée.')),
      );
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(humanizeError(error))));
    }
  }
}
