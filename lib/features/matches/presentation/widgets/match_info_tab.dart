import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/match_fixture.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/match_encounter_route.dart';
import 'package:petit_filet/features/matches/presentation/widgets/kit_jersey.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/weather/presentation/match_weather_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';

/// Onglet « Info » d'une fiche de match : rendez-vous, maillot, météo et les
/// dernières rencontres contre l'adversaire. Date, heure, type et adresse sont
/// portés par la carte du match au-dessus des onglets.
class MatchInfoTab extends ConsumerWidget {
  const MatchInfoTab({super.key, required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final infoAsync = ref.watch(matchDetailedInfoProvider(matchId));
    if (NouveauDesign.actif) return _nuit(context, ref, infoAsync);
    return infoAsync.when(
      loading: () => const Center(child: PfProgressIndicator()),
      error: (_, __) => PfInlineErrorRetry(
        message: 'Infos du match indisponibles.',
        onRetry: () => ref.invalidate(matchDetailedInfoProvider(matchId)),
      ),
      data: (info) {
        final encounters = info.lastEncounters.take(_encounterSlots).toList();
        final jersey = JerseyOption.fromId(info.jerseyNote);
        final hasMeeting = info.effectiveMeetingAt != null;
        final hasJersey = info.jerseyNote != null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasMeeting || hasJersey)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasMeeting)
                      Expanded(
                        child: _InfoTile(
                          label: 'Rendez-vous',
                          child: Text(
                            AppFormats.time(info.effectiveMeetingAt!),
                            style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w400,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                    if (hasMeeting && hasJersey)
                      const SizedBox(width: AppSpacing.sectionGap),
                    if (hasJersey)
                      Expanded(
                        child: _InfoTile(
                          label: 'Maillot',
                          child: Row(
                            children: [
                              if (jersey != null) ...[
                                SizedBox(
                                  width: 36,
                                  height: 42,
                                  child: ExcludeSemantics(
                                    child: KitJersey(kit: jersey.kit),
                                  ),
                                ),
                                const SizedBox(width: 12),
                              ],
                              Flexible(
                                child: Text(
                                  jersey?.label ?? info.jerseyNote!,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            // On ne récupère la météo au coup d'envoi que quand une
            // adresse est renseignée : sinon la carte affichait la météo
            // d'un lieu par défaut (généralement Toulouse), sans rapport
            // avec le match — trompeur.
            // Le club peut aussi avoir désactivé la météo.
            if (info.kickoffAt != null &&
                info.address != null &&
                ref.watch(clubModuleEnabledProvider(ClubModule.weather)))
              MatchWeatherCard(
                matchId: matchId,
                kickoffAt: info.kickoffAt!,
                plannedDurationMinutes: 90,
              ),
            if (!info.isInternal) ...[
              const SizedBox(height: AppSpacing.sectionGap * 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  encounters.length > 1
                      ? 'Dernières rencontres'
                      : 'Dernière rencontre',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w400),
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              if (encounters.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'Aucune rencontre passée contre cet adversaire.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var index = 0; index < encounters.length; index++) ...[
                      if (index > 0) const SizedBox(width: AppSpacing.microGap),
                      Expanded(
                        child: _EncounterChip(encounter: encounters[index]),
                      ),
                    ],
                    // Cases vides : chaque score garde la largeur qu'il
                    // aurait avec cinq rencontres, même s'il est seul.
                    for (var index = encounters.length;
                        index < _encounterSlots;
                        index++) ...[
                      const SizedBox(width: AppSpacing.microGap),
                      const Expanded(child: SizedBox.shrink()),
                    ],
                  ],
                ),
            ],
          ],
        );
      },
    );
  }
}

/// L'onglet Info du nouveau design : une bulle par sujet.
extension on MatchInfoTab {
  Widget _nuit(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<MatchInfo> infos,
  ) =>
      infos.when(
        loading: () => const PfDelayedReveal(child: NuitSeule.attend()),
        error: (_, __) => NuitBulle(
          interieur: const EdgeInsets.fromLTRB(14, 26, 14, 26),
          child: Column(
            spacing: 14,
            children: [
              Text(
                'Infos du match indisponibles.',
                textAlign: TextAlign.center,
                style: NuitTexte.texte.enGris,
              ),
              NuitBouton.rouge(
                'Réessayer',
                onTap: () => ref
                  ..invalidate(matchDetailedInfoProvider(matchId))
                  ..invalidate(myMatchAvailabilityProvider(matchId)),
              ),
            ],
          ),
        ),
        data: (info) {
          final rencontres = info.lastEncounters.take(_encounterSlots).toList();
          final maillot = JerseyOption.fromId(info.jerseyNote);
          final rdv = info.effectiveMeetingAt;
          final bulles = [
            if (rdv != null)
              _petite(
                'Rendez-vous',
                Text(AppFormats.time(rdv), style: NuitTexte.grand),
              ),
            if (info.jerseyNote != null)
              _petite(
                'Maillot',
                Row(
                  spacing: 10,
                  children: [
                    if (maillot != null)
                      SizedBox(
                        width: 40,
                        height: 46,
                        child: ExcludeSemantics(
                          child: KitJersey(kit: maillot.kit),
                        ),
                      ),
                    Expanded(
                      child: Text(
                        maillot?.label ?? info.jerseyNote!,
                        style: NuitTexte.texte,
                      ),
                    ),
                  ],
                ),
              ),
          ];
          final enfants = [
            if (bulles.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  NuitMesures.espace,
                  0,
                  NuitMesures.espace,
                  NuitMesures.espace,
                ),
                child: bulles.length == 1
                    ? bulles.single
                    : IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: NuitMesures.espace,
                          children: [
                            for (final b in bulles) Expanded(child: b)
                          ],
                        ),
                      ),
              ),
            // Mêmes conditions que l'ancien dessin : une adresse connue, et
            // la météo voulue par le club.
            if (info.kickoffAt != null &&
                info.address != null &&
                ref.watch(clubModuleEnabledProvider(ClubModule.weather)))
              MatchWeatherCard(
                matchId: matchId,
                kickoffAt: info.kickoffAt!,
                plannedDurationMinutes: 90,
              ),
            if (!info.isInternal)
              NuitBulle(
                titre: rencontres.length > 1
                    ? 'Dernières rencontres'
                    : 'Dernière rencontre',
                teinte: NuitTeinte.marine,
                child: rencontres.isEmpty
                    ? Padding(
                        padding: NuitBulle.dans,
                        child: Text(
                          'Aucune rencontre passée contre cet adversaire.',
                          style: NuitTexte.texte.enGris,
                        ),
                      )
                    : _RencontresNuit(rencontres),
              ),
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, e) in enfants.indexed)
                MorceauNuit(PieceNuit.panneau, rang: i, child: e),
            ],
          );
        },
      );

  Widget _petite(String titre, Widget child) => NuitBulle(
        titre: titre,
        dehors: EdgeInsets.zero,
        interieur: const EdgeInsets.symmetric(horizontal: 14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 66),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: child,
        ),
      );
}

/// Trois rencontres par ligne ; deux, puis une, quand le texte est agrandi.
class _RencontresNuit extends StatelessWidget {
  const _RencontresNuit(this.rencontres);

  final List<MatchEncounter> rencontres;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(10),
        child: LayoutBuilder(
          builder: (context, c) {
            final echelle = MediaQuery.textScalerOf(context).scale(1);
            // Le mot le plus long d'une date : « septembre 2026 ».
            final parLigne =
                ((c.maxWidth + 8) / (92 * echelle + 8)).floor().clamp(1, 3);
            return Column(
              spacing: 8,
              children: [
                for (var i = 0; i < rencontres.length; i += parLigne)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        for (var j = i; j < i + parLigne; j++)
                          Expanded(
                            child: j < rencontres.length
                                ? _RencontreNuit(rencontres[j])
                                : const SizedBox.shrink(),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      );
}

class _RencontreNuit extends StatelessWidget {
  const _RencontreNuit(this.rencontre);

  final MatchEncounter rencontre;

  @override
  Widget build(BuildContext context) {
    final ecart = rencontre.ownScore - rencontre.opponentScore;
    final (couleur, mot) = ecart > 0
        ? (NuitCouleurs.gagne, 'Victoire')
        : ecart == 0
            ? (NuitCouleurs.nul, 'Nul')
            : (NuitCouleurs.perdu, 'Défaite');
    final route = matchEncounterRoute(
      encounterId: rencontre.id,
      isHistorical: rencontre.isHistorical,
    );
    final date = rencontre.date;
    return Semantics(
      container: true,
      button: route != null,
      hint: route == null ? null : 'Ouvrir ce match',
      child: Material(
        color: NuitCouleurs.sol,
        borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
        child: NuitAppui(
          echelle: .95,
          onTap: route == null ? null : () => context.push(route),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (date != null)
                  Text(
                    nuitJourEnMots(date.toClub(), annee: true),
                    textAlign: TextAlign.center,
                    style: NuitTexte.petit.copyWith(height: 18 / 15),
                  ),
                Text(
                  rencontre.scoreLabel.replaceAll('–', ' – '),
                  style: NuitTexte.grand.enFort
                      .copyWith(color: couleur, height: 29 / 24),
                ),
                Text(
                  mot,
                  style:
                      NuitTexte.petit.copyWith(color: couleur, height: 18 / 15),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Nombre de dernières rencontres affichées sur une ligne.
const _encounterSlots = 5;

/// Petite carte « libellé + valeur » (rendez-vous, maillot).
class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 15.5,
                color: Theme.of(context).textTheme.bodyMedium?.color,
              ),
            ),
            const SizedBox(height: AppSpacing.microGap),
            child,
          ],
        ),
      ),
    );
  }
}

class _EncounterChip extends StatelessWidget {
  const _EncounterChip({required this.encounter});

  final MatchEncounter encounter;

  @override
  Widget build(BuildContext context) {
    final color = MatchFixture.resultColor(
      encounter.ownScore,
      encounter.opponentScore,
    );
    final route = matchEncounterRoute(
      encounterId: encounter.id,
      isHistorical: encounter.isHistorical,
    );
    final dateLabel =
        encounter.date == null ? null : AppFormats.date(encounter.date!);
    final chip = Container(
      constraints: const BoxConstraints(minHeight: 62),
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: .7), width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dateLabel != null) ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                dateLabel,
                maxLines: 1,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            const SizedBox(height: 3),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              encounter.scoreLabel,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w400,
                fontSize: 20,
              ),
            ),
          ),
        ],
      ),
    );
    if (route == null) return chip;
    return Semantics(
      button: true,
      label: 'Ouvrir ce match',
      child: InkWell(
        onTap: () => context.push(route),
        borderRadius: BorderRadius.circular(8),
        child: chip,
      ),
    );
  }
}
