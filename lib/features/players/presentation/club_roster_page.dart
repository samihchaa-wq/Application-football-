import 'package:petit_filet/core/widgets/copy_link_or_show.dart';
import 'package:petit_filet/core/utils/homonyms.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:url_launcher/url_launcher.dart';

/// Effectif de la saison en lecture seule, pour tous les membres : nom et
/// photo. Le téléphone n'est montré qu'aux administrateurs (et à soi-même).
/// Les admins modifient l'effectif depuis leur propre écran.
class ClubRosterPage extends ConsumerWidget {
  const ClubRosterPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seasonAsync = ref.watch(openSeasonIdProvider);
    return _RosterNuit(saison: seasonAsync);
  }
}

List<RosterPlayer> _joueursDeLaSaison(List<RosterPlayer> tous) => [
      for (final player in tous)
        if (player.isActive) player,
    ]..sort((a, b) => compareNames(a.displayName, b.displayName));

List<String> _nomsCourts(List<RosterPlayer> joueurs) => shortNames([
      for (final player in joueurs)
        (name: player.displayName, lastName: player.lastName),
    ]);

Future<void> appelleMembre(
  BuildContext context,
  String phone,
  String name,
) async {
  final uri =
      Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[ .()-]'), ''));
  final opened = await launchUrl(uri).catchError((_) => false);
  if (opened || !context.mounted) return;
  // Pas d'appli téléphone (ordinateur) : on copie le numéro.
  await copyLinkOrShow(
    context,
    link: phone,
    title: name,
    copiedMessage: 'Numéro copié : $phone',
  );
}

/// La même liste. Aucun numéro : chacun voit le sien
/// dans son Profil, un administrateur sur la page de chaque membre.
class _RosterNuit extends ConsumerStatefulWidget {
  const _RosterNuit({required this.saison});

  final AsyncValue<String?> saison;

  @override
  ConsumerState<_RosterNuit> createState() => _RosterNuitState();
}

class _RosterNuitState extends ConsumerState<_RosterNuit> {
  String _cherche = '';

  @override
  Widget build(BuildContext context) {
    final saison = widget.saison.valueOrNull;
    final AsyncValue<Object?> lecture =
        saison == null ? widget.saison : ref.watch(rosterProvider(saison));
    final tous =
        saison == null ? null : ref.watch(rosterProvider(saison)).valueOrNull;

    if (tous == null) {
      final aucune = widget.saison.hasValue && saison == null;
      return NuitPage(
        titre: 'Effectif',
        centre: true,
        enfants: [
          if (aucune)
            const NuitSeule(
              ton: NuitTon.clair,
              icone: NuitIcones.calendarMonth,
              titre: 'Aucune saison ouverte',
            )
          else if (lecture.hasError && !lecture.isLoading)
            NuitPanne(
              texte: phraseDePanne(
                lecture.error!,
                'L’effectif n’a pas pu s’ouvrir. Réessaie.',
              ),
              surReessaie: () => saison == null
                  ? ref.invalidate(openSeasonIdProvider)
                  : ref.invalidate(rosterProvider(saison)),
            )
          else
            const PfDelayedReveal(child: NuitSeule.attend()),
        ],
      );
    }

    final joueurs = _joueursDeLaSaison(tous);
    final noms = _nomsCourts(joueurs);
    final vus = [
      for (final (i, p) in joueurs.indexed)
        if (nameContains(noms[i], _cherche)) (p, noms[i]),
    ];
    return NuitPage(
      titre: 'Effectif',
      centre: joueurs.isEmpty,
      surTire: () async {
        ref.invalidate(rosterProvider(saison!));
        await ref.read(rosterProvider(saison).future);
      },
      enfants: joueurs.isEmpty
          ? const [
              NuitSeule(
                ton: NuitTon.clair,
                icone: NuitIcones.groupe,
                titre: 'Effectif vide',
                texte: 'Les joueurs apparaîtront ici dès qu’un responsable '
                    'aura validé leur compte.',
              ),
            ]
          : [
              NuitRecherche(
                exemple: 'Chercher un joueur',
                surChange: (v) => setState(() => _cherche = v),
              ),
              if (vus.isEmpty)
                const NuitAucunJoueur()
              else
                NuitBulle(
                  titre: AppFormats.counted(joueurs.length, 'joueur'),
                  child: NuitLignes([
                    for (final (p, nom) in vus)
                      NuitLigne(
                        avant: ExcludeSemantics(child: photoEffectif(p)),
                        nom: nom,
                        dit: rolesEffectif(p),
                      ),
                  ]),
                ),
            ],
    );
  }
}
