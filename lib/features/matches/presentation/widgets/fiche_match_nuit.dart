import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_selector.dart';

/// Le cadre d'une fiche de match dans le nouveau design : « Match » en haut,
/// tout défile dessous, et la réponse du joueur reste en bas.
class FicheNuit extends StatelessWidget {
  const FicheNuit({
    required this.enfants,
    this.fenetre,
    this.surTire,
    this.bas,
    super.key,
  });

  /// La fenêtre du match (quand, qui, où).
  final Widget? fenetre;
  final List<Widget> enfants;
  final RefreshCallback? surTire;

  /// Reste en bas de l'écran.
  final Widget? bas;

  @override
  Widget build(BuildContext context) => NuitPage(
        titre: 'Match',
        // Respecte « quitter sans enregistrer ? » ; sans page d'avant (lien
        // direct), le calendrier.
        surRetour: () async {
          final fait = await Navigator.of(context).maybePop();
          if (!fait && context.mounted) context.go('/matches');
        },
        surTire: surTire,
        corps: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(
                  bottom:
                      bas == null ? MediaQuery.paddingOf(context).bottom : 0,
                ),
                children: [
                  if (fenetre != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: NuitMesures.espace,
                      ),
                      child: fenetre,
                    ),
                  ...enfants,
                ],
              ),
            ),
            if (bas != null) bas!,
          ],
        ),
      );
}

/// Glisse un peu de côté quand on change d'onglet : vers la gauche si le
/// nouveau est plus loin.
class GlisseOnglet extends StatefulWidget {
  const GlisseOnglet({required this.onglet, required this.child, super.key});

  final int onglet;
  final Widget child;

  @override
  State<GlisseOnglet> createState() => _GlisseOngletState();
}

class _GlisseOngletState extends State<GlisseOnglet>
    with SingleTickerProviderStateMixin {
  late final _mouvement = AnimationController(
    vsync: this,
    duration: NuitMouvement.duree,
    value: 1,
  );
  double _sens = 1;

  @override
  void didUpdateWidget(covariant GlisseOnglet old) {
    super.didUpdateWidget(old);
    if (old.onglet == widget.onglet || NuitMouvement.calme(context)) return;
    _sens = widget.onglet > old.onglet ? 1 : -1;
    _mouvement.forward(from: 0);
  }

  @override
  void dispose() {
    _mouvement.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _mouvement,
        child: widget.child,
        builder: (context, child) {
          final v = NuitMouvement.doux.transform(_mouvement.value);
          return Opacity(
            opacity: v.clamp(0, 1),
            child: Transform.translate(
              offset: Offset(_sens * 26 * (1 - v), 0),
              child: child,
            ),
          );
        },
      );
}

/// Au bas de l'effectif, chez un joueur : la liste d'attente du club.
class VoirListeNuit extends StatelessWidget {
  const VoirListeNuit({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => NuitBulle(
        child: NuitLignes([
          NuitLigne(nom: 'Voir la liste d’attente', onTap: onTap),
        ]),
      );
}

/// Ta réponse, en bas de l'onglet Info : Présent ou Absent, ou le message qui
/// les remplace. Rien si tu n'as pas à répondre à ce match.
class MaReponseNuit extends ConsumerWidget {
  const MaReponseNuit({required this.matchId, super.key});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contenu = _contenu(ref);
    return AnimatedSize(
      duration: NuitMouvement.dureeDe(context),
      curve: NuitMouvement.doux,
      alignment: Alignment.topCenter,
      child: contenu == null
          ? const SizedBox(width: double.infinity)
          : SafeArea(
              top: false,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Ce qui défile s'efface juste avant la bulle.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: -18,
                    height: 18,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              NuitCouleurs.sol.withValues(alpha: 0),
                              NuitCouleurs.sol,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.fromLTRB(
                      NuitMesures.espace,
                      0,
                      NuitMesures.espace,
                      NuitMesures.espace,
                    ),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: NuitTeinte.vert.fond,
                      borderRadius:
                          BorderRadius.circular(NuitMesures.rayonBulle),
                    ),
                    child: contenu,
                  ),
                ],
              ),
            ),
    );
  }

  Widget? _contenu(WidgetRef ref) {
    if (!ref.watch(sportsManagementEnabledProvider)) return null;
    final info = ref.watch(matchInfoProvider(matchId)).valueOrNull;
    final kickoff = info?.kickoffAt;
    final maintenant = ServerClock.now();
    if (info == null ||
        kickoff == null ||
        info.isCancelled ||
        info.isFinished ||
        !maintenant.isBefore(kickoff)) {
      return null;
    }
    final reponse = ref.watch(myMatchAvailabilityProvider(matchId));
    final mienne = reponse.valueOrNull;
    final indisponible = mienne != null && mienne.isUnavailablePeriod;
    final ouverture = mienne?.opensAt.toUtc() ??
        info.availabilityOpensAt?.toUtc() ??
        matchFeaturesOpenAt(kickoff);
    if (maintenant.isBefore(ouverture) &&
        !indisponible &&
        !(mienne?.canRespond ?? false)) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            spacing: 9,
            children: [
              const Icon(
                NuitIcones.hourglass,
                size: 24,
                color: NuitCouleurs.encre,
              ),
              Expanded(
                child: Text(
                  'Ouverture le ${nuitJourEnMots(ouverture.toClub())} '
                  'à ${AppFormats.time(ouverture)}',
                  style: NuitTexte.texte,
                ),
              ),
            ],
          ),
        ),
      );
    }
    // La réponse se charge, a échoué (elle le dit), ou est possible.
    final repond = reponse.when(
      loading: () => true,
      error: (_, __) => true,
      data: (v) => v != null && (v.canRespond || indisponible),
    );
    return repond ? MatchAvailabilitySelector(matchId: matchId) : null;
  }
}
