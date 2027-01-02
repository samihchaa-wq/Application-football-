import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/router/fiche_match_differee.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/club/match_kit_snapshot.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/widgets/match_address_sheet.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/home/presentation/home_subscription_notice.dart';
import 'package:petit_filet/features/home/presentation/pelouse/etire.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse_etat.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse_simple.dart';
import 'package:petit_filet/features/match_live/domain/match_live_event.dart';
import 'package:petit_filet/features/match_live/domain/match_live_session.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:petit_filet/features/matches/data/historical_match_detail_repository.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/widgets/club_start_guide.dart';
import 'package:petit_filet/features/matches/presentation/widgets/upcoming_match_fixture_header.dart';
import 'package:petit_filet/features/players/presentation/player_card_link.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/inline_match_prediction_card.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_board_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_sport_report_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability_board.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_selector.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/motm_vote_sheet.dart';

part 'accueil_nuit_blocs.dart';

/// L'accueil : le prochain match sur la pelouse, et le dernier dessous. Tout
/// tient sur l'écran ; la pelouse prend la place qui reste.
class AccueilNuit extends ConsumerStatefulWidget {
  const AccueilNuit({
    required this.prochain,
    required this.dernier,
    required this.dernierEstPasse,
    required this.charge,
    required this.erreur,
    required this.guide,
    required this.recharge,
    super.key,
  });

  final MatchModel? prochain;
  final MatchModel? dernier;

  /// Un match passé ajouté par le club : il a sa propre fiche, sans vote.
  final bool dernierEstPasse;
  final bool charge;
  final bool erreur;
  final ClubStartGuide? guide;

  /// Relit la liste des matchs.
  final VoidCallback recharge;

  @override
  ConsumerState<AccueilNuit> createState() => _AccueilNuitState();
}

class _AccueilNuitState extends ConsumerState<AccueilNuit> {
  /// Une bulle devient la fiche de son match quand on l'ouvre.
  final _depart = DepartNuit();

  /// La même pelouse du début à la fin, quel que soit ce qu'elle montre.
  final _terrain = GlobalKey<_TerrainState>();

  /// Ce qu'on voit. Le match qui finit y reste un peu.
  late AccueilNuit _vu = widget;

  /// Il tourne du coup de sifflet final jusqu'à ce que le match quitte la
  /// pelouse.
  Timer? _sifflet;

  /// D'où tombe le score du match qui vient de finir.
  Offset? _chute;

  @override
  void didUpdateWidget(AccueilNuit old) {
    super.didUpdateWidget(old);
    // Le score final reste d'abord quelques secondes.
    if (_sifflet == null || _sifflet!.tick > 0) _suit();
  }

  @override
  void dispose() {
    _sifflet?.cancel();
    super.dispose();
  }

  /// Le match se joue encore : la liste peut dater d'avant le coup d'envoi.
  bool _seJoue(MatchModel match) {
    final direct = matchLiveStateProvider(match.id);
    if (!ref.exists(direct)) return false;
    final session = ref.read(direct).valueOrNull?.session;
    return session != null &&
        session.isLive &&
        match.phase(direct: session.state.name) == MatchDisplayPhase.live;
  }

  /// Montre ce que dit la liste des matchs.
  void _suit() {
    final match = _vu.prochain;
    if (match != null && match.id != widget.prochain?.id) {
      if (_seJoue(match)) return;
      _chute = _sifflet != null &&
              match.id == widget.dernier?.id &&
              !NuitMouvement.calme(context)
          ? _terrain.currentState?.milieu
          : null;
      _sifflet?.cancel();
      _sifflet = null;
    }
    _vu = widget;
  }

  /// Le coup de sifflet final : le score reste quelques secondes, puis il
  /// descend dans « Dernier match ».
  void _siffle(MatchModel match) {
    if (_sifflet != null) return;
    _sifflet = Timer.periodic(const Duration(milliseconds: 6500), (_) {
      setState(_suit);
      // Toujours là : la liste n'est pas arrivée, le réseau a dû manquer.
      if (_sifflet != null) widget.recharge();
    });
    widget.recharge();
    // Le vote s'ouvre : son bouton doit être là quand le score arrive.
    if (ref.read(clubModuleEnabledProvider(ClubModule.manOfTheMatch))) {
      ref.refresh(sportMotmVoteProvider(match.id).future).ignore();
    }
  }

  @override
  Widget build(BuildContext context) {
    _depart
      ..matchId = _vu.prochain?.id
      ..dernierId = _vu.dernier?.id;
    return PorteeNuit(
      cote: _depart,
      child: NuitPage(
        titre: 'Accueil',
        retour: false,
        actions: pfHomeActions(context),
        large: true,
        corps: LayoutBuilder(builder: _corps),
      ),
    );
  }

  Widget _corps(BuildContext context, BoxConstraints c) {
    final prochain = _vu.prochain;
    return SingleChildScrollView(
      child: Etire(
        hauteurMin: c.maxHeight,
        etire: 1,
        children: [
          const MorceauNuit(PieceNuit.avis, child: HomeSubscriptionNotice()),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              NuitMesures.espace,
              0,
              NuitMesures.espace,
              NuitMesures.espace,
            ),
            child: prochain != null
                ? _Prochain(
                    match: prochain,
                    dernier: _vu.dernier,
                    hauteur: c.maxHeight,
                    terrain: _terrain,
                    surSifflet: () => _siffle(prochain),
                  )
                : _SansMatch(
                    hauteur: c.maxHeight,
                    terrain: _terrain,
                    charge: _vu.charge,
                    erreur: _vu.erreur,
                    guide: _vu.guide,
                    dejaJoue: _vu.dernier != null,
                    surReessaie: _vu.recharge,
                  ),
          ),
          if (_vu.guide != null)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NuitMesures.espace,
              ),
              child: MorceauNuit(PieceNuit.avis, child: _vu.guide!),
            ),
          if (_vu.dernier != null)
            _Dernier(
              match: _vu.dernier!,
              passe: _vu.dernierEstPasse,
              chute: _chute,
            ),
        ],
      ),
    );
  }
}

const _joursEnMots = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];

String _heure(DateTime d) {
  final l = d.toClub();
  return '${'${l.hour}'.padLeft(2, '0')}h${'${l.minute}'.padLeft(2, '0')}';
}

/// « Aujourd’hui », « Demain » ou « Dimanche ».
String _jour(DateTime d) {
  final l = d.toClub();
  final a = ClubTime.now();
  // Jours comptés en UTC : pas de journée de 23 h au changement d'heure.
  return switch (DateTime.utc(l.year, l.month, l.day)
      .difference(DateTime.utc(a.year, a.month, a.day))
      .inDays) {
    0 => 'Aujourd’hui',
    1 => 'Demain',
    _ => _joursEnMots[l.weekday - 1],
  };
}

class _Prochain extends ConsumerWidget {
  const _Prochain({
    required this.match,
    required this.hauteur,
    required this.terrain,
    required this.surSifflet,
    this.dernier,
  });

  final MatchModel match;

  /// Le match joué avant celui-ci : le cercle repart de sa fin.
  final MatchModel? dernier;
  final double hauteur;
  final GlobalKey<_TerrainState> terrain;

  /// Le direct se termine pendant qu'on le regarde.
  final VoidCallback surSifflet;

  /// La part déjà écoulée de l'attente entre la fin du dernier match et
  /// l'ouverture des réponses du suivant. Un match ajouté entre les deux fait
  /// recalculer le cercle, sans le remettre à 0. Sans dernier match : la
  /// semaine qui précède l'ouverture.
  double _trace(DateTime maintenant, DateTime ouverture) {
    // La vraie fin si le Live l'a notée, sinon la durée prévue.
    final depuis = dernier?.liveFinishedAt ??
        dernier?.kickoffAt.add(
          Duration(minutes: dernier!.plannedDurationMinutes),
        ) ??
        ouverture.subtract(const Duration(days: 7));
    final total = ouverture.difference(depuis).inSeconds;
    if (total <= 0) return 1;
    return (maintenant.difference(depuis).inSeconds / total)
        // Jamais 0 tout rond : la pelouse web le prendrait pour « pas de tracé ».
        .clamp(.001, 1);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final maintenant = ServerClock.now();
    final effectifActif = ref.watch(sportsManagementEnabledProvider);
    final reponse = ref.watch(myMatchAvailabilityProvider(match.id));
    final maReponse = reponse.valueOrNull;
    // C'est l'accueil qui décide quand un match commencé quitte la pelouse.
    final enCours = !maintenant.isBefore(matchLiveOpensAt(match.kickoffAt));
    // Un match entre nous, ou un club sans mode live, garde le cercle.
    final direct = enCours && !match.isInternal && ClubRules.liveEnabled;
    if (direct) {
      ref.listen(matchLiveStateProvider(match.id), (avant, apres) {
        if ((avant?.valueOrNull?.session.isLive ?? false) &&
            apres.valueOrNull?.session.state == MatchLiveState.finished) {
          surSifflet();
        }
      });
    }
    final ouverture =
        maReponse?.opensAt.toUtc() ?? matchFeaturesOpenAt(match.kickoffAt);
    final ouvert = enCours ||
        !maintenant.isBefore(ouverture) ||
        (maReponse?.canRespond ?? false);
    final tableau = direct || !ouvert || !effectifActif
        ? null
        : ref.watch(matchAvailabilityBoardProvider(match.id)).valueOrNull;
    final moi = maReponse?.status == MatchAvailabilityStatus.available
        ? maReponse?.participantId
        : null;
    final publie = tableau?.convocationState == 'published';
    final enAttente = publie &&
        moi != null &&
        tableau!.players.any((p) => p.participantId == moi && p.isWaitlisted);

    // Prono : comme ailleurs, il ferme quand le Live ouvre.
    final ferme = match.predictionsClosedAt;
    final pronoOuvert = !match.isInternal &&
        ref.watch(clubModuleEnabledProvider(ClubModule.predictions)) &&
        !isMatchPredictionClosed(match.kickoffAt, now: maintenant) &&
        (ferme == null || ferme.isAfter(maintenant)) &&
        !maintenant.isBefore(
          matchEffectiveFeaturesOpenAt(
            match.kickoffAt,
            availabilityOpensAt: maReponse?.opensAt,
          ),
        );
    final pronoFait = pronoOuvert &&
        ref
                .watch(inlineMatchPredictionProvider(match.id))
                .valueOrNull
                ?.isFilled ==
            true;

    // La fiche se prépare pendant qu'on regarde l'accueil : au toucher, la
    // bulle peut devenir sa fenêtre tout de suite.
    FicheMatchDifferee.prepare();
    ref
      ..listen(upcomingMatchFixtureProvider(match.id), (_, __) {})
      ..listen(matchDetailedInfoProvider(match.id), (_, __) {});
    void ouvre(String section) {
      final prete = FicheMatchDifferee.prete &&
          ref.read(upcomingMatchFixtureProvider(match.id)).hasValue &&
          ref.read(matchDetailedInfoProvider(match.id)).hasValue;
      context.push(
        '/matches/${match.id}/lineup?section=$section',
        extra: prete && !NuitMouvement.calme(context)
            ? DepartNuit.de(context)
            : null,
      );
    }

    final info = _Bouton(
      NuitIcones.info,
      'Info',
      () => ouvre(ouvert ? 'info' : 'info&infoOnly=true'),
    );
    final effectif = _Bouton(
      NuitIcones.effectif,
      'Effectif',
      () => ouvre('effectif'),
    );
    final compo = _Bouton(NuitIcones.compo, 'Compo', () {
      ouvre('composition');
    });
    final live = _Bouton(
      NuitIcones.live,
      'Live',
      () => ouvre('live'),
      rouge: true,
      // Il bat pendant le match : ni avant le coup d'envoi, ni après la fin.
      bat: direct &&
          (ref
                  .watch(matchLiveStateProvider(match.id))
                  .valueOrNull
                  ?.session
                  .isLive ??
              false),
    );
    final prono = _Bouton(
      NuitIcones.prono,
      'Prono',
      () => context.push('/matches/${match.id}/prediction'),
      rouge: !pronoFait,
    );

    final etat = direct
        ? _etatDirect(ref)
        : _etatAvant(
            ref,
            tableau,
            // La liste peut arriver avant ta réponse : ton joueur est déjà toi.
            maReponse?.participantId,
            ouvert,
            ouverture,
            maintenant,
          );

    final indisponible = maReponse != null &&
        maReponse.isUnavailablePeriod &&
        maintenant.isBefore(maReponse.kickoffAt);
    final repond = !enCours &&
        effectifActif &&
        ouvert &&
        reponse.when(
          loading: () => true,
          error: (_, __) => true,
          data: (v) => v != null && (v.canRespond || indisponible),
        );
    final adresse = match.address?.trim() ?? '';
    final quand = direct
        ? 'Aujourd’hui · ${_heure(match.kickoffAt)}'
        : _jour(match.kickoffAt) == 'Aujourd’hui' && !match.isInternal
            ? 'Rendez-vous à ${_heure(match.effectiveMeetingAt)}'
            : null;

    return _Terrain(
      key: terrain,
      hauteur: hauteur,
      etat: etat,
      dit: _dit(etat, tableau),
      titre: enCours ? 'En direct' : 'Prochain match',
      // « Match entre nous » est déjà écrit à la place des équipes.
      droite: match.isInternal ? '' : match.calendarTypeLabel,
      direct: enCours,
      surTouche: enCours && !direct
          ? compo.surTouche
          : direct
              ? live.surTouche
              : info.surTouche,
      surJoueur: (participation) {
        // Un invité n'a pas de fiche : son prénom reste affiché.
        final fiche = tableau?.players
            .where((p) => p.participantId == participation && !p.isGuest)
            .firstOrNull
            ?.seasonPlayerId;
        if (fiche == null) return;
        final joueur =
            etat.joueurs.where((j) => j.id == participation).firstOrNull;
        ouvreFicheJoueur(context, ref, fiche, avatar: joueur?.avatar).ignore();
      },
      equipes: match.isInternal
          ? Text(
              'Match entre nous',
              textAlign: TextAlign.center,
              style: NuitTexte.grand.copyWith(color: Colors.white),
            )
          : _Equipes(
              aGauche: match.isHome
                  ? ClubIdentity.name
                  : match.opponentName ?? 'Adversaire',
              aDroite: match.isHome
                  ? match.opponentName ?? 'Adversaire'
                  : ClubIdentity.name,
              grand: true,
              ecussonAGauche: match.isHome,
              milieu: const Text(
                '–',
                style: TextStyle(fontWeight: FontWeight.w400),
              ),
              largeurMilieu: _largeur(context, '–', NuitTexte.grand),
            ),
      boutons: !ouvert
          ? [info]
          : [
              info,
              if (effectifActif) ...[effectif, compo],
              if (direct) live else if (pronoOuvert) prono,
            ],
      adresse: adresse,
      quand: quand,
      bas: [
        if (enAttente)
          const _Creux(
            icone: NuitIcones.hourglass,
            texte: 'Liste d’attente : tu n’es pas encore convoqué. '
                'Tu seras prévenu si une place se libère.',
            petit: true,
            key: Key('home-waitlist-notice'),
          ),
        if (!ouvert && effectifActif)
          _Creux(
            icone: NuitIcones.hourglass,
            texte: nuitOuverture(
              ouverture.toClub(),
              _heure(ouverture),
              pronos: !match.isInternal &&
                  ref.watch(clubModuleEnabledProvider(ClubModule.predictions)),
            ),
            reponse: true,
          ),
        if (repond)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: MatchAvailabilitySelector(
              matchId: match.id,
              embeddedOnDark: true,
            ),
          ),
      ],
    );
  }

  ClubKit? _maillot(WidgetRef ref) =>
      ref.watch(matchKitSnapshotProvider(match.id)).valueOrNull?.kit ??
      (JerseyOption.fromId(match.jerseyNote) ?? JerseyOption.france).kit;

  PelouseEtat _etatAvant(
    WidgetRef ref,
    MatchAvailabilityBoard? tableau,
    String? moi,
    bool ouvert,
    DateTime ouverture,
    DateTime maintenant,
  ) {
    final avatars = tableau == null
        ? const <String, AvatarDuMatch>{}
        : ref.watch(avatarsDuMatchProvider(match.id)).valueOrNull ?? const {};
    PelouseJoueur joueur(MatchAvailabilityBoardPlayer p,
        {bool attend = false}) {
      final a = avatars[p.participantId];
      return PelouseJoueur(
        id: p.participantId,
        nom: p.firstNameOnly,
        avatar: a?.avatar ?? Avatar.base,
        niveau: a?.niveau ?? 0,
        gardien: p.isGoalkeeper,
        attend: attend,
        moi: p.participantId == moi,
      );
    }

    final joueurs = <PelouseJoueur>[];
    MatchAvailabilityBoardPlayer? coach;
    if (tableau != null) {
      final places = tableau.squadSizeLimit;
      final convoques = [
        for (final p in tableau.convoked)
          if (!p.isCoach) p,
      ];
      final attente = tableau.waitlisted;
      if (tableau.convocationState == 'published') {
        joueurs
          ..addAll(convoques.map(joueur))
          ..addAll(attente.map((p) => joueur(p, attend: true)));
      } else {
        // Convocations pas encore parties : tous les présents, dans la limite
        // des places.
        final presents = [...convoques, ...attente];
        for (final (i, p) in presents.indexed) {
          joueurs.add(joueur(p, attend: i >= places));
        }
      }
      coach = tableau.players
          .where(
            (p) =>
                p.isCoach && p.status == MatchAvailabilityBoardStatus.present,
          )
          .firstOrNull;
    }
    return PelouseEtat(
      scene: ouvert ? PelouseScene.cercle : PelouseScene.vide,
      match: match.id,
      haut: '${_jour(match.kickoffAt)}\n'
          '${nuitJourDeMatch(match.kickoffAt.toClub())}',
      texte: _heure(match.kickoffAt),
      trace: ouvert ? null : _trace(maintenant, ouverture),
      places: tableau?.squadSizeLimit ?? 16,
      joueurs: joueurs,
      coach: coach?.firstNameOnly,
      maillot: _maillot(ref),
    );
  }

  PelouseEtat _etatDirect(WidgetRef ref) {
    final MatchLiveStateBundle? direct =
        ref.watch(matchLiveStateProvider(match.id)).valueOrNull;
    final s = direct?.session;
    if (s == null || !s.sessionExists || s.state == MatchLiveState.notStarted) {
      return PelouseEtat(
        scene: PelouseScene.horloge,
        match: match.id,
        haut: 'Pas commencé',
        texte: _heure(match.kickoffAt),
        arrose: true,
        maillot: _maillot(ref),
      );
    }
    final secondes = s.elapsedAt(ServerClock.now()).inSeconds;
    final mi = s.half == 2 ? '2ᵉ mi-temps' : '1ʳᵉ mi-temps';
    final but = direct!.events
        .where((e) => e.type != MatchLiveEventType.substitution)
        .lastOrNull;
    return PelouseEtat(
      scene: PelouseScene.horloge,
      match: match.id,
      haut: switch (s.state) {
        MatchLiveState.halftime => 'Mi-temps',
        MatchLiveState.finished => 'Terminé',
        _ => mi,
      },
      texte: match.isHome
          ? '${s.scoreOwn} – ${s.scoreAdverse}'
          : '${s.scoreAdverse} – ${s.scoreOwn}',
      bas: s.state == MatchLiveState.paused ? 'En pause' : '',
      score: (s.scoreOwn, s.scoreAdverse),
      chrono: secondes,
      marche: s.state == MatchLiveState.running,
      duree: s.planPlannedDurationMinutes,
      arrose: s.state == MatchLiveState.halftime,
      but: but == null
          ? null
          : [
              if (but.type == MatchLiveEventType.goalUs &&
                  but.scorerName != null)
                but.scorerName!,
              but.minute == 1 ? '1ʳᵉ minute' : '${but.minute}ᵉ minute',
            ].join(', '),
      maillot: _maillot(ref),
    );
  }

  /// Ce que dit un lecteur d'écran à la place du dessin.
  static String _dit(PelouseEtat e, MatchAvailabilityBoard? t) {
    final n = e.joueurs.length;
    return [
      e.haut.replaceAll('\n', ' '),
      e.score == null ? e.texte : 'Score : ${e.texte}',
      if (e.bas.isNotEmpty) e.bas,
      if (t != null)
        '$n ${n > 1 ? 'joueurs' : 'joueur'} ${n > e.places ? 'pour' : 'sur'} '
            '${e.places} places${e.coach == null ? '' : ', et le coach'}',
    ].join('. ');
  }
}

/// Pas de prochain match à montrer : il charge, il n'y en a pas, le club est
/// tout neuf, ou le réseau a lâché.
class _SansMatch extends ConsumerWidget {
  const _SansMatch({
    required this.hauteur,
    required this.terrain,
    required this.charge,
    required this.erreur,
    required this.guide,
    required this.dejaJoue,
    required this.surReessaie,
  });

  final double hauteur;
  final GlobalKey<_TerrainState> terrain;
  final bool charge;
  final bool erreur;
  final ClubStartGuide? guide;
  final bool dejaJoue;
  final VoidCallback surReessaie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (charge) {
      return _Terrain(
        key: terrain,
        hauteur: hauteur,
        dit: 'Les matchs arrivent',
        etat: const PelouseEtat(scene: PelouseScene.vide, charge: true),
      );
    }
    if (erreur) {
      return _Terrain(
        key: terrain,
        hauteur: hauteur,
        dit: 'Impossible de charger les matchs.',
        etat: const PelouseEtat(
          scene: PelouseScene.vide,
          haut: 'Impossible de\ncharger les matchs.',
        ),
        bas: [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: NuitBouton.rouge('Réessayer', onTap: surReessaie),
          ),
        ],
      );
    }
    final g = guide;
    if (g != null) {
      final faites = ref
              .watch(clubStartProgressProvider(g.hasMatches))
              .valueOrNull
              ?.doneCount ??
          0;
      return _Terrain(
        key: terrain,
        hauteur: hauteur,
        titre: 'Aucun match pour le moment.',
        etat: PelouseEtat(
          scene: PelouseScene.vide,
          large: true,
          trait: const [0.0, .25, 1.0][faites.clamp(0, 2)],
        ),
      );
    }
    return _Terrain(
      key: terrain,
      hauteur: hauteur,
      titre: 'Prochain match',
      equipes: Text(
        dejaJoue ? 'Pas de match programmé' : 'Aucun match pour le moment.',
        textAlign: TextAlign.center,
        style: NuitTexte.grand.copyWith(color: Colors.white),
      ),
      etat: const PelouseEtat(scene: PelouseScene.vide, tond: true),
    );
  }
}
