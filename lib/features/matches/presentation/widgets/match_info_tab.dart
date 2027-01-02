import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/widgets/kit_jersey.dart';
import 'package:petit_filet/features/matches/presentation/widgets/ligne_de_rencontres.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/weather/presentation/match_weather_card.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';

/// Onglet « Info » d'une fiche de match : rendez-vous, maillot et météo sur une
/// ligne, puis les dernières rencontres contre l'adversaire. Date, heure, type
/// et adresse sont portés par la carte du match au-dessus des onglets.
class MatchInfoTab extends ConsumerWidget {
  const MatchInfoTab({super.key, required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final infoAsync = ref.watch(matchDetailedInfoProvider(matchId));
    return _nuit(context, ref, infoAsync);
  }
}

/// L'onglet Info : une bulle par sujet.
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
          // Une adresse connue, et la météo voulue par le club.
          final meteo = info.kickoffAt != null &&
                  info.address != null &&
                  ref.watch(clubModuleEnabledProvider(ClubModule.weather))
              ? meteoAMontrer(
                  ref,
                  matchId: matchId,
                  kickoffAt: info.kickoffAt!,
                )
              : null;
          final bulles = [
            if (rdv != null)
              _petite(
                'Rendez-vous',
                Text(AppFormats.time(rdv), style: NuitTexte.grand),
              ),
            if (info.jerseyNote != null)
              _petite(
                'Maillot',
                Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    if (maillot != null)
                      SizedBox(
                        width: 40,
                        height: 46,
                        child: ExcludeSemantics(
                          child: KitJersey(kit: maillot.kit),
                        ),
                      ),
                    Text(
                      maillot?.label ?? info.jerseyNote!,
                      textAlign: TextAlign.center,
                      style: NuitTexte.texte,
                    ),
                  ],
                ),
              ),
            if (meteo != null)
              _petite('Météo', MeteoCourte(meteo), teinte: NuitTeinte.ciel),
          ];
          // Trois bulles de front, sauf si l'écran est trop étroit pour le
          // texte (très petit téléphone, ou texte agrandi).
          final deFront = bulles.length < 3 ||
              MediaQuery.sizeOf(context).width >=
                  340 * MediaQuery.textScalerOf(context).scale(1);
          final enfants = [
            if (bulles.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  NuitMesures.espace,
                  0,
                  NuitMesures.espace,
                  NuitMesures.espace,
                ),
                child: !deFront
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: NuitMesures.espace,
                        children: bulles,
                      )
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
            if (meteo != null)
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri.https('open-meteo.com', '/'),
                    ),
                    child: Text('Open-Meteo', style: NuitTexte.petit),
                  ),
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri.https('creativecommons.org', '/licenses/by/4.0/'),
                    ),
                    child: Text('CC BY 4.0 · arrondi', style: NuitTexte.petit),
                  ),
                ],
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
                    : LigneDeRencontres(rencontres),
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

  Widget _petite(
    String titre,
    Widget child, {
    NuitTeinte teinte = NuitTeinte.ardoise,
  }) =>
      NuitBulle(
        titre: titre,
        titreCentre: true,
        teinte: teinte,
        dehors: EdgeInsets.zero,
        interieur: const EdgeInsets.symmetric(horizontal: 14),
        child: Container(
          // La hauteur du maillot et de son nom : l'heure reste au milieu.
          constraints: const BoxConstraints(minHeight: 87),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: child,
        ),
      );
}

/// Nombre de dernières rencontres affichées sur une ligne.
const _encounterSlots = 5;
