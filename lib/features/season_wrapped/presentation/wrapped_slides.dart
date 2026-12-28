import 'dart:math' as math;

import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/word_safe_text.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem_body.dart';
import 'package:petit_filet/features/badges/presentation/badge_nuit.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/domain/wrapped_stat_selection.dart';
import 'package:petit_filet/features/season_wrapped/presentation/scene_nuit.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_share_sheet.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_theme.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_viz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';

part 'wrapped_slides_nuit.dart';

/// Les écrans du récap, dans l'ordre de lecture.
///
/// Un chiffre héros par écran, une phrase, rien d'autre. L'ordre suit le fil
/// d'un match — la présence, le résultat, ce qu'on y a apporté, où on a joué —
/// puis les extras (série, duo, votes) quand ils existent, les badges, et la
/// clôture prête à partager.
enum WrappedSlideKind {
  opening,
  matches,
  results,
  winRate,
  goals,
  assists,
  motm,
  cleanSheets,
  position,
  responsiveness,
  streak,
  duo,
  predictions,
  votedFor,
  fan,
  badges,
  xi,
  closing,
}

const _aucunMatch = 'Aucun match joué';
const _aucuneReponse = 'Aucune réponse enregistrée';
const _jamaisAligne = 'Jamais aligné au coup d’envoi';
const _aucunBadge = 'Aucun badge cette année';

/// Première année où les passes décisives et les pronostics sont suivis
/// depuis le 1er janvier. Avant, le suivi n'a commencé qu'en septembre : les
/// chiffres de l'année seraient faux, ces écrans restent donc masqués.
const int kWrappedFullTrackingFromYear = 2027;

/// Les écrans à afficher pour ce joueur. Les extras absents (aucune passe,
/// pas assez de pronostics…) ne produisent pas d'écran vide.
List<WrappedSlideKind> wrappedSlidePlan(SeasonWrapped wrapped, int statsMask) {
  final known = wrapped.knownStats(statsMask);
  bool on(WrappedStatOption option) => option.enabledIn(known);
  final fullYear =
      (int.tryParse(wrapped.seasonName) ?? 0) >= kWrappedFullTrackingFromYear;
  return [
    WrappedSlideKind.opening,
    if (on(WrappedStatOption.matches)) WrappedSlideKind.matches,
    if (on(WrappedStatOption.results)) WrappedSlideKind.results,
    if (on(WrappedStatOption.winRate)) WrappedSlideKind.winRate,
    if (on(WrappedStatOption.goals)) WrappedSlideKind.goals,
    if (fullYear && wrapped.assists > 0 && on(WrappedStatOption.assists))
      WrappedSlideKind.assists,
    if (on(WrappedStatOption.motm)) WrappedSlideKind.motm,
    if (on(WrappedStatOption.cleanSheets)) WrappedSlideKind.cleanSheets,
    if (on(WrappedStatOption.position)) WrappedSlideKind.position,
    if (on(WrappedStatOption.responsiveness)) WrappedSlideKind.responsiveness,
    if (wrapped.longestStreak >= 3 && on(WrappedStatOption.streak))
      WrappedSlideKind.streak,
    if (wrapped.duoName != null && on(WrappedStatOption.duo))
      WrappedSlideKind.duo,
    if (fullYear &&
        wrapped.predPlayed >= 3 &&
        on(WrappedStatOption.predictions))
      WrappedSlideKind.predictions,
    if (wrapped.votedName != null && on(WrappedStatOption.votedFor))
      WrappedSlideKind.votedFor,
    if (wrapped.fanName != null && on(WrappedStatOption.fan))
      WrappedSlideKind.fan,
    if (on(WrappedStatOption.badges)) WrappedSlideKind.badges,
    if (wrapped.xi != null && on(WrappedStatOption.xi)) WrappedSlideKind.xi,
    WrappedSlideKind.closing,
  ];
}

/// Le titre d'un écran.
String wrappedSlideTitle(WrappedSlideKind kind, SeasonWrapped wrapped) {
  bool several(String? names) => splitTiedNames(names).length > 1;
  return switch (kind) {
    WrappedSlideKind.opening => 'Ton année',
    WrappedSlideKind.matches => 'Matchs joués',
    WrappedSlideKind.results => 'Victoires avec toi',
    WrappedSlideKind.winRate => 'Pourcentage de victoires',
    WrappedSlideKind.goals => 'Buts',
    WrappedSlideKind.assists => 'Passes décisives',
    WrappedSlideKind.motm => 'Homme du match',
    WrappedSlideKind.cleanSheets => 'Matchs sans encaisser',
    WrappedSlideKind.position => 'Ton poste',
    WrappedSlideKind.responsiveness => wrapped.avgResponseHours == null
        ? 'Réactivité'
        : 'Délai moyen de réponse',
    WrappedSlideKind.streak => 'Ta plus longue série',
    WrappedSlideKind.duo =>
      several(wrapped.duoName) ? 'Tes duos gagnants' : 'Ton duo gagnant',
    WrappedSlideKind.predictions => 'Bons pronostics',
    WrappedSlideKind.votedFor =>
      several(wrapped.votedName) ? 'Tes Hommes du match' : 'Ton Homme du match',
    WrappedSlideKind.fan => several(wrapped.fanName)
        ? 'Tes premiers supporters'
        : 'Ton premier supporter',
    WrappedSlideKind.badges => 'Tes badges',
    WrappedSlideKind.xi => (wrapped.xi?.formation ?? '').isEmpty
        ? 'Onze type de l’année'
        : 'Onze type · ${wrapped.xi!.formation}',
    WrappedSlideKind.closing => 'Ta fiche de l’année',
  };
}

List<Widget> buildWrappedSlides({
  required SeasonWrapped wrapped,
  required String? playerName,
  String? playerPhoto,
  required VoidCallback onShare,
  bool preview = false,
  int statsMask = WrappedStatOption.allMask,
}) {
  final plan = wrappedSlidePlan(wrapped, statsMask);

  Widget build(int i) {
    return switch (plan[i]) {
      WrappedSlideKind.opening => _OpeningSlide(
          wrapped: wrapped,
          playerName: playerName,
          playerPhoto: playerPhoto,
        ),
      WrappedSlideKind.matches => _FigureSlide(
          kind: plan[i],
          value: wrapped.matchesPlayed,
          rank: wrapped.matchesPlayedRank,
          caption: wrapped.matchesPlayed <= 1
              ? 'Une feuille de match à ton nom.'
              : wrapped.matchesPlayedRank == 1
                  ? 'Le plus présent du groupe. Respect.'
                  : 'Autant de feuilles de match à ton nom.',
        ),
      WrappedSlideKind.results => _FigureSlide(
          kind: plan[i],
          value: wrapped.wins,
          rank: null,
          caption: '${wrapped.draws} nul${wrapped.draws > 1 ? 's' : ''}, '
              '${wrapped.losses} défaite${wrapped.losses > 1 ? 's' : ''}. '
              'Quand tu es là, ça se joue.',
        ),
      WrappedSlideKind.winRate => _WinRateSlide(wrapped: wrapped),
      WrappedSlideKind.goals => _FigureSlide(
          kind: plan[i],
          value: wrapped.goals,
          rank: wrapped.goalsRank,
          caption: switch (wrapped.goals) {
            0 => wrapped.goalsBefore > 0
                ? 'Aucun cette année, mais ${wrapped.goalsBefore} '
                    'au compteur avant.'
                : 'Toujours à la recherche du premier.',
            1 => 'Un seul. Mais il comptait.',
            _ => wrapped.goalsRank == 1
                ? 'Meilleur buteur de l’équipe.'
                : 'Autant de fois où tu as fait lever le banc.',
          },
        ),
      WrappedSlideKind.assists => _FigureSlide(
          kind: plan[i],
          value: wrapped.assists,
          rank: wrapped.assistsRank,
          caption: 'Le but, c’est lui. La passe, c’est toi.',
        ),
      WrappedSlideKind.motm => _FigureSlide(
          kind: plan[i],
          value: wrapped.motm,
          rank: wrapped.motmRank,
          caption: wrapped.motm == 0
              ? 'L’année prochaine, peut-être.'
              : wrapped.motmRank == 1
                  ? 'Le chouchou de l’équipe.'
                  : 'Ça se remarque, quand tu joues.',
        ),
      WrappedSlideKind.cleanSheets => _FigureSlide(
          kind: plan[i],
          value: wrapped.cleanMatches,
          rank: wrapped.cleanMatchesRank,
          caption: wrapped.cleanMatches == 0
              ? 'La cage a souffert quand tu jouais.'
              : 'La cage est restée fermée. Merci le mur.',
        ),
      WrappedSlideKind.position => _PositionSlide(wrapped: wrapped),
      WrappedSlideKind.responsiveness => _ResponsivenessSlide(wrapped: wrapped),
      WrappedSlideKind.streak => _FigureSlide(
          kind: plan[i],
          value: wrapped.longestStreak,
          rank: wrapped.streakRank,
          caption: wrapped.presencePct == null
              ? 'Matchs d’affilée.'
              : 'Matchs d’affilée. ${wrapped.presencePct}\u00A0% de présence '
                  'sur l’année.',
        ),
      WrappedSlideKind.duo => _PersonSlide(
          name: wrapped.duoName ?? '',
          photo: wrapped.duoPhoto,
          mePhoto: playerPhoto,
          meInGoal: wrapped.playsInGoal,
          mine: playerName,
          caption: splitTiedNames(wrapped.duoName).length > 1
              ? 'Chacun : ${wrapped.duoWins ?? 0} '
                  'victoire${(wrapped.duoWins ?? 0) > 1 ? 's' : ''} en '
                  '${wrapped.duoMatches ?? 0} '
                  'match${(wrapped.duoMatches ?? 0) > 1 ? 's' : ''} '
                  'ensemble. Les tandems '
                  'qui font gagner.'
              : '${wrapped.duoWins ?? 0} '
                  'victoire${(wrapped.duoWins ?? 0) > 1 ? 's' : ''} en '
                  '${wrapped.duoMatches ?? 0} '
                  'match${(wrapped.duoMatches ?? 0) > 1 ? 's' : ''} '
                  'ensemble. Le tandem qui '
                  'fait gagner.',
        ),
      WrappedSlideKind.predictions => _FigureSlide(
          kind: plan[i],
          value: wrapped.predGood,
          rank: null,
          caption: 'Sur ${wrapped.predPlayed}, dont ${wrapped.predExact} '
              'score${wrapped.predExact > 1 ? 's' : ''} exact'
              '${wrapped.predExact > 1 ? 's' : ''}.'
              '${wrapped.predGood > 0 ? ' Tu lis le jeu.' : ''}',
        ),
      WrappedSlideKind.votedFor => _PersonSlide(
          name: wrapped.votedName ?? '',
          photo: wrapped.votedPhoto,
          caption: splitTiedNames(wrapped.votedName).length > 1
              ? 'Ceux pour qui tu as le plus voté : '
                  '${wrapped.votedCount ?? 0} fois chacun'
                  '${_voteScope(wrapped.voteMatches)}.'
              : 'Celui pour qui tu as le plus voté : '
                  '${wrapped.votedCount ?? 0} fois'
                  '${_voteScope(wrapped.voteMatches)}.',
        ),
      WrappedSlideKind.fan => _PersonSlide(
          name: wrapped.fanName ?? '',
          photo: wrapped.fanPhoto,
          caption: splitTiedNames(wrapped.fanName).length > 1
              ? 'Chacun a voté ${wrapped.fanCount ?? 0} fois pour toi'
                  '${_voteScope(wrapped.voteMatches)}. Des vrais.'
              : 'Il a voté ${wrapped.fanCount ?? 0} fois pour toi'
                  '${_voteScope(wrapped.voteMatches)}. Un vrai.',
        ),
      WrappedSlideKind.badges =>
        _BadgesSlide(wrapped: wrapped, preview: preview),
      WrappedSlideKind.xi => _XiSlide(xi: wrapped.xi!),
      WrappedSlideKind.closing => _ClosingSlide(
          wrapped: wrapped,
          playerName: playerName,
          playerPhoto: playerPhoto,
          statsMask: statsMask,
        ),
    };
  }

  return [for (var i = 0; i < plan.length; i += 1) build(i)];
}

class _OpeningSlide extends StatelessWidget {
  const _OpeningSlide({
    required this.wrapped,
    required this.playerName,
    required this.playerPhoto,
  });

  final SeasonWrapped wrapped;
  final String? playerName;
  final String? playerPhoto;

  String get _phrase {
    final name = (playerName ?? '').trim();
    return name.isEmpty
        ? 'C’est l’heure du bilan.'
        : '$name, c’est l’heure du bilan.';
  }

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

/// Un chiffre, une phrase : le format de presque tous les écrans.
class _FigureSlide extends StatelessWidget {
  const _FigureSlide({
    required this.kind,
    required this.value,
    required this.rank,
    required this.caption,
  });

  final WrappedSlideKind kind;
  final num value;
  final int? rank;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

/// Le pourcentage de victoires. Il n'existe pas sans match joué : dans ce cas
/// on le dit, plutôt que d'écrire un zéro qui ferait croire à un mauvais bilan.
class _WinRateSlide extends StatelessWidget {
  const _WinRateSlide({required this.wrapped});

  final SeasonWrapped wrapped;

  String get _phrase => wrapped.winPct == null
      ? 'Il faut au moins une feuille de match pour en calculer un.'
      : 'De victoires quand tu joues.';

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

/// Un coéquipier mis en vedette : sa photo (la tienne à côté pour le duo),
/// son nom en grand.
/// Les bulletins n'existent que pour les matchs joués dans l'application :
/// la phrase dit sur combien de matchs porte le chiffre.
String _voteScope(int? matches) {
  if (matches == null || matches <= 0) return '';
  return matches == 1
      ? ', sur le seul match avec vote'
      : ', sur les $matches matchs avec vote';
}

class _PersonSlide extends StatelessWidget {
  const _PersonSlide({
    required this.name,
    required this.photo,
    required this.caption,
    this.mine,
    this.mePhoto,
    this.meInGoal = false,
  });

  final String name;
  final String? photo;
  final String caption;

  /// Le joueur lui-même, pour le duo seulement.
  final String? mine;
  final String? mePhoto;

  /// Vrai quand tu joues le plus souvent au but : ta photo porte le maillot gardien.
  final bool meInGoal;

  @override
  Widget build(BuildContext context) {
    final tiedNames = splitTiedNames(name);
    final tiedPhotos = splitTiedPhotos(photo);
    return _nuit(tiedNames, tiedPhotos);
  }
}

/// La clôture : l'essentiel en trois chiffres, et le partage.
class _ClosingSlide extends StatelessWidget {
  const _ClosingSlide({
    required this.wrapped,
    required this.playerName,
    required this.playerPhoto,
    required this.statsMask,
  });

  final SeasonWrapped wrapped;
  final int statsMask;
  final String? playerName;
  final String? playerPhoto;

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

/// « un jour », « six jours »… selon le réglage du club.
String wrappedOpenDelayLabel(int days) {
  const words = {
    1: 'un jour',
    2: 'deux jours',
    3: 'trois jours',
    4: 'quatre jours',
    5: 'cinq jours',
    6: 'six jours',
    7: 'sept jours',
  };
  return words[days] ?? '$days jours';
}

class _ResponsivenessSlide extends StatelessWidget {
  const _ResponsivenessSlide({required this.wrapped});

  final SeasonWrapped wrapped;

  String get _phrase => wrapped.avgResponseHours == null
      ? 'Les disponibilités ouvrent '
          '${wrappedOpenDelayLabel(ClubRules.featuresOpenDays)} '
          'avant chaque match. Réponds vite pour figurer ici.'
      : 'En moyenne, entre l’ouverture des disponibilités et ta réponse.';

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

class _PositionSlide extends StatelessWidget {
  const _PositionSlide({required this.wrapped});

  final SeasonWrapped wrapped;

  String get _phrase => switch (wrapped.versatility) {
        _ when wrapped.positionShares.isEmpty =>
          'Tu n’apparais dans aucune composition de départ.',
        0 || 1 => 'Un seul poste. Le coach sait où te trouver.',
        2 => 'Deux postes différents cette année.',
        _ => '${wrapped.versatility} postes différents. Couteau suisse.',
      };

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

class _BadgesSlide extends ConsumerWidget {
  const _BadgesSlide({
    required this.wrapped,
    required this.preview,
  });

  final SeasonWrapped wrapped;
  final bool preview;

  String _phrase(int total) => switch (total) {
        0 => 'Ils se décrochent en jouant, en marquant, en gardant ta cage '
            'inviolée.',
        1 => 'Décroché cette année.',
        _ => 'Décrochés cette année, du premier au dernier.',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etatArmoire = ref.watch(myArmoireProvider);
    final armoire = etatArmoire.valueOrNull;
    final validees = armoire?.validated ?? const <ArmoireBadge>[];
    final parCode = {for (final badge in validees) badge.def.code: badge};

    // En aperçu, les chiffres sont fictifs : on montre les vraies vignettes de
    // la personne qui regarde, faute de quoi l'écran ne montrerait rien.
    final vignettes = preview
        ? (armoire?.recent ?? const <ArmoireBadge>[])
        : [
            for (final badge in wrapped.badges)
              if (parCode[badge.code] != null) parCode[badge.code]!,
          ];

    // Un badge que l'armoire ne connaît pas garde son nom seul. Tant que
    // l'armoire charge, on n'affiche rien plutôt qu'une liste de noms qui
    // serait remplacée par les vignettes une seconde plus tard.
    final sansVignette = preview || etatArmoire.isLoading
        ? const <SeasonWrappedBadge>[]
        : [
            for (final badge in wrapped.badges)
              if (parCode[badge.code] == null) badge,
          ];

    final total = preview ? vignettes.length : wrapped.badges.length;

    return _nuit(total, vignettes, sansVignette);
  }
}

/// La vignette exacte de l'armoire à badges : illustration, valeur atteinte et
/// critère. Redessiner un badge ici, c'est prendre le risque qu'il diverge.
/// La hauteur d'un emblème rapportée à sa largeur, telle que l'armoire la
/// calcule.
double _hauteurEmbleme(ArmoireBadge badge) {
  return badgeEmblemHeightRatio(hasStar: badge.def.hasStar);
}

/// Le onze type de l'année : un terrain, onze joueurs, et pour chacun son taux
/// de victoire au poste.
class _XiSlide extends StatelessWidget {
  const _XiSlide({
    required this.xi,
  });

  final WrappedXi xi;

  static const _edgeFamilies = {'Arrière latéral', 'Ailier'};

  /// Les joueurs d'une ligne, latéraux et ailiers aux deux bouts.
  List<WrappedXiPlayer> _line(Iterable<String> families) {
    final players = [
      for (final family in families)
        ...xi.players.where((p) => p.family == family),
    ];
    final edges = [
      for (final p in players)
        if (_edgeFamilies.contains(p.family)) p
    ];
    final centres = [
      for (final p in players)
        if (!_edgeFamilies.contains(p.family)) p
    ];
    if (edges.length >= 2) {
      return [edges.first, ...centres, ...edges.skip(1)];
    }
    return [...centres, ...edges];
  }

  @override
  Widget build(BuildContext context) {
    final lines = <List<WrappedXiPlayer>>[
      _line(const ['Ailier', 'Attaquant']),
      _line(const ['Milieu offensif']),
      _line(const ['Milieu']),
      _line(const ['Milieu défensif']),
      _line(const ['Arrière latéral', 'Défenseur central']),
      _line(const ['Gardien']),
    ].where((line) => line.isNotEmpty).toList();
    return _nuit(context, lines);
  }
}
