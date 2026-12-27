import 'package:petit_filet/core/widgets/copy_link_or_show.dart';
import 'package:petit_filet/core/utils/homonyms.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_skeleton.dart';
import 'package:petit_filet/features/players/data/member_contacts_repository.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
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
    if (NouveauDesign.actif) return _RosterNuit(saison: seasonAsync);
    return Scaffold(
      appBar: PfAppBar(title: const Text('Effectif')),
      body: seasonAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: PfSkeleton.rows(itemCount: 8),
        ),
        error: (error, _) => PfErrorRetry(
          message: humanizeError(error),
          onRetry: () => ref.invalidate(openSeasonIdProvider),
        ),
        data: (seasonId) => seasonId == null
            ? const Center(
                child: PfEmptyState(
                  icon: Icons.calendar_month_outlined,
                  title: 'Aucune saison ouverte',
                ),
              )
            : _RosterList(seasonId: seasonId),
      ),
    );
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

/// La même liste avec le nouveau design. Aucun numéro : chacun voit le sien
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

class _RosterList extends ConsumerWidget {
  const _RosterList({required this.seasonId});

  final String seasonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rosterAsync = ref.watch(rosterProvider(seasonId));
    // Sans coordonnées (erreur réseau), la liste s'affiche quand même.
    final contactsAsync = ref.watch(clubMemberContactsProvider);
    final contacts = contactsAsync.asData?.value ?? const {};
    final isAdmin = ref.watch(isAdminViewProvider);
    final contactsFailed = contactsAsync.hasError;

    return rosterAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: PfSkeleton.rows(itemCount: 8),
      ),
      error: (error, _) => PfErrorRetry(
        message: humanizeError(error),
        onRetry: () => ref.invalidate(rosterProvider(seasonId)),
      ),
      data: (all) {
        final players = _joueursDeLaSaison(all);
        if (players.isEmpty) {
          return const Center(
            child: PfEmptyState(
              icon: Icons.groups_outlined,
              title: 'Effectif vide',
            ),
          );
        }
        final names = _nomsCourts(players);
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(rosterProvider(seasonId));
            ref.invalidate(clubMemberContactsProvider);
            await ref.read(rosterProvider(seasonId).future);
          },
          child: ListView.separated(
            key: const Key('club-roster-list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            itemCount: players.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final player = players[index];
              final details = player.linkedProfileId == null
                  ? null
                  : contacts[player.linkedProfileId];
              return _PlayerTile(
                player: player,
                name: names[index],
                details: details,
                isAdmin: isAdmin,
                contactsFailed: contactsFailed,
              );
            },
          ),
        );
      },
    );
  }
}

class _PlayerTile extends StatelessWidget {
  const _PlayerTile({
    required this.player,
    required this.name,
    required this.details,
    required this.isAdmin,
    required this.contactsFailed,
  });

  final RosterPlayer player;

  /// Nom affiché, avec l'initiale du nom de famille pour deux homonymes.
  final String name;
  final PrivateDetails? details;
  final bool isAdmin;
  final bool contactsFailed;

  @override
  Widget build(BuildContext context) {
    final phone = details?.phone;
    final role = [
      if (player.isGoalkeeper) 'Gardien',
      if (player.isCoach) 'Coach',
    ].join(' · ');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: ExcludeSemantics(
        child: PlayerAvatar(
          photoUrl: player.photoUrl,
          name: player.displayName,
          lastName: player.lastName,
          isGoalkeeper: player.isGoalkeeper,
          size: 44,
        ),
      ),
      title: Text(name),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (role.isNotEmpty)
            Text(role, style: TextStyle(color: AppTheme.textFaint)),
          if (phone != null) Text(phone),
          // Un joueur ne voit pas le numéro des autres : on ne dit pas
          // « pas de coordonnées », ce serait faux.
          if (phone == null && (isAdmin || contactsFailed))
            Text(
              contactsFailed
                  ? 'Numéros indisponibles pour le moment'
                  : 'Aucun numéro renseigné',
              style: TextStyle(color: AppTheme.textFaint),
            ),
        ],
      ),
      trailing: phone == null
          ? null
          : IconButton(
              tooltip: 'Appeler $name',
              icon: const Icon(Icons.phone_outlined),
              onPressed: () => appelleMembre(context, phone, name),
            ),
    );
  }
}
