import 'dart:math' as math;

import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/word_safe_text.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem_body.dart';
import 'package:petit_filet/features/badges/presentation/badge_nuit.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/domain/wrapped_stat_selection.dart';
import 'package:petit_filet/features/season_wrapped/presentation/scene_nuit.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_ink_pitch.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_motion.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_share_sheet.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_theme.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_viz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';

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

/// L'habillage de chaque écran : des couleurs fortes qui changent d'un écran
/// à l'autre, violet pour ouvrir et fermer.
List<WrappedSkin> wrappedSlideSkins(SeasonWrapped wrapped, int statsMask) {
  final count = wrappedSlidePlan(wrapped, statsMask).length;
  return [for (var i = 0; i < count; i += 1) WrappedSkin.forSlide(i, count)];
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
  final skins = wrappedSlideSkins(wrapped, statsMask);

  Widget build(int i) {
    final skin = skins[i];
    final label = wrappedSlideTitle(plan[i], wrapped);
    return switch (plan[i]) {
      WrappedSlideKind.opening => _OpeningSlide(
          skin: skin,
          wrapped: wrapped,
          playerName: playerName,
          playerPhoto: playerPhoto,
        ),
      WrappedSlideKind.matches => _FigureSlide(
          skin: skin,
          kind: plan[i],
          label: label,
          value: wrapped.matchesPlayed,
          rank: wrapped.matchesPlayedRank,
          icon: Icons.event_available_rounded,
          caption: wrapped.matchesPlayed <= 1
              ? 'Une feuille de match à ton nom.'
              : wrapped.matchesPlayedRank == 1
                  ? 'Le plus présent du groupe. Respect.'
                  : 'Autant de feuilles de match à ton nom.',
        ),
      WrappedSlideKind.results => _FigureSlide(
          skin: skin,
          kind: plan[i],
          label: label,
          value: wrapped.wins,
          rank: null,
          icon: Icons.emoji_events_rounded,
          caption: '${wrapped.draws} nul${wrapped.draws > 1 ? 's' : ''}, '
              '${wrapped.losses} défaite${wrapped.losses > 1 ? 's' : ''}. '
              'Quand tu es là, ça se joue.',
        ),
      WrappedSlideKind.winRate => _WinRateSlide(skin: skin, wrapped: wrapped),
      WrappedSlideKind.goals => _FigureSlide(
          skin: skin,
          kind: plan[i],
          label: label,
          value: wrapped.goals,
          rank: wrapped.goalsRank,
          icon: Icons.sports_soccer_rounded,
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
          skin: skin,
          kind: plan[i],
          label: label,
          value: wrapped.assists,
          rank: wrapped.assistsRank,
          icon: Icons.alt_route_rounded,
          caption: 'Le but, c’est lui. La passe, c’est toi.',
        ),
      WrappedSlideKind.motm => _FigureSlide(
          skin: skin,
          kind: plan[i],
          label: label,
          value: wrapped.motm,
          rank: wrapped.motmRank,
          icon: Icons.star_rounded,
          caption: wrapped.motm == 0
              ? 'L’année prochaine, peut-être.'
              : wrapped.motmRank == 1
                  ? 'Le chouchou de l’équipe.'
                  : 'Ça se remarque, quand tu joues.',
        ),
      WrappedSlideKind.cleanSheets => _FigureSlide(
          skin: skin,
          kind: plan[i],
          label: label,
          value: wrapped.cleanMatches,
          rank: wrapped.cleanMatchesRank,
          icon: Icons.shield_rounded,
          caption: wrapped.cleanMatches == 0
              ? 'La cage a souffert quand tu jouais.'
              : 'La cage est restée fermée. Merci le mur.',
        ),
      WrappedSlideKind.position => _PositionSlide(skin: skin, wrapped: wrapped),
      WrappedSlideKind.responsiveness =>
        _ResponsivenessSlide(skin: skin, wrapped: wrapped),
      WrappedSlideKind.streak => _FigureSlide(
          skin: skin,
          kind: plan[i],
          label: label,
          value: wrapped.longestStreak,
          rank: wrapped.streakRank,
          icon: Icons.local_fire_department_rounded,
          caption: wrapped.presencePct == null
              ? 'Matchs d’affilée.'
              : 'Matchs d’affilée. ${wrapped.presencePct}\u00A0% de présence '
                  'sur l’année.',
        ),
      WrappedSlideKind.duo => _PersonSlide(
          skin: skin,
          label: label,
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
          skin: skin,
          kind: plan[i],
          label: label,
          value: wrapped.predGood,
          rank: null,
          icon: Icons.psychology_rounded,
          caption: 'Sur ${wrapped.predPlayed}, dont ${wrapped.predExact} '
              'score${wrapped.predExact > 1 ? 's' : ''} exact'
              '${wrapped.predExact > 1 ? 's' : ''}.'
              '${wrapped.predGood > 0 ? ' Tu lis le jeu.' : ''}',
        ),
      WrappedSlideKind.votedFor => _PersonSlide(
          skin: skin,
          label: label,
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
          skin: skin,
          label: label,
          name: wrapped.fanName ?? '',
          photo: wrapped.fanPhoto,
          caption: splitTiedNames(wrapped.fanName).length > 1
              ? 'Chacun a voté ${wrapped.fanCount ?? 0} fois pour toi'
                  '${_voteScope(wrapped.voteMatches)}. Des vrais.'
              : 'Il a voté ${wrapped.fanCount ?? 0} fois pour toi'
                  '${_voteScope(wrapped.voteMatches)}. Un vrai.',
        ),
      WrappedSlideKind.badges =>
        _BadgesSlide(skin: skin, wrapped: wrapped, preview: preview),
      WrappedSlideKind.xi =>
        _XiSlide(skin: skin, label: label, xi: wrapped.xi!),
      WrappedSlideKind.closing => _ClosingSlide(
          skin: skin,
          wrapped: wrapped,
          playerName: playerName,
          playerPhoto: playerPhoto,
          onShare: onShare,
          statsMask: statsMask,
        ),
    };
  }

  return [for (var i = 0; i < plan.length; i += 1) build(i)];
}

/// Ossature commune : un petit intitulé en haut, le contenu héros au centre,
/// la phrase en bas. Une grande icône en filigrane donne son identité à
/// l'écran sans ajouter de texte.
class _SlideFrame extends StatelessWidget {
  const _SlideFrame({
    required this.skin,
    required this.top,
    required this.middle,
    this.bottom,
    this.watermark,
    this.fill = false,
  });

  final WrappedSkin skin;
  final Widget top;
  final Widget middle;

  /// Vrai : le milieu occupe toute la place restante, sans défilement (il doit
  /// s'adapter à la hauteur disponible).
  final bool fill;
  final Widget? bottom;
  final IconData? watermark;

  @override
  Widget build(BuildContext context) {
    return WrappedBackdrop(
      skin: skin,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (watermark != null)
            Positioned(
              right: -60,
              bottom: 110,
              child: Transform.rotate(
                angle: -.22,
                child: Icon(
                  watermark,
                  size: 360,
                  color: skin.text.withValues(alpha: .10),
                ),
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 74, 26, 40),
              child: LayoutBuilder(
                builder: (context, box) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    top,
                    Expanded(
                      child: fill
                          ? Padding(
                              padding:
                                  const EdgeInsets.only(top: 12, bottom: 12),
                              child: middle,
                            )
                          : Center(
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [middle],
                                ),
                              ),
                            ),
                    ),
                    // La phrase du bas ne prend jamais plus de 55 % de la
                    // hauteur : sur un petit téléphone ou avec un texte très
                    // agrandi, elle se réduit au lieu de déborder.
                    if (bottom != null)
                      ConstrainedBox(
                        constraints:
                            BoxConstraints(maxHeight: box.maxHeight * .55),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.bottomLeft,
                          child: SizedBox(width: box.maxWidth, child: bottom),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// L'intitulé : quelques mots en capitales espacées, discrets. C'est le
/// chiffre qui parle.
class _SlideLabel extends StatelessWidget {
  const _SlideLabel({required this.text, required this.skin});

  final String text;
  final WrappedSkin skin;

  @override
  Widget build(BuildContext context) {
    return WrappedReveal(
      child: Text(
        text.toUpperCase(),
        maxLines: 2,
        // Le critère se lit d'un coup d'œil : grand, plein contraste, épais.
        style: WrappedType.title(skin.text, size: 28).copyWith(
          letterSpacing: 2.2,
          height: 1.1,
        ),
      ),
    );
  }
}

/// Le chiffre héros : énorme, il arrive en grossissant pendant qu'il défile.
class _GiantFigure extends StatelessWidget {
  const _GiantFigure({
    required this.value,
    required this.skin,
    this.suffix = '',
    this.size = 210,
    this.countUp = true,
  });

  /// Faux pour une année : « 1989 » en route vers 2026 se lisait comme une erreur.
  final bool countUp;
  final num value;
  final WrappedSkin skin;
  final String suffix;
  final double size;

  TextStyle _figureStyle() =>
      WrappedType.figure(skin.figure, size: size).copyWith(
        shadows: [
          Shadow(
            color: const Color(0xFF000000).withValues(alpha: .22),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final reduced = wrappedReducedMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? 1 : .6, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 900),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) => Transform.scale(
        scale: scale,
        alignment: Alignment.center,
        child: child,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.center,
        child: countUp
            ? WrappedCountUp(
                value: value,
                suffix: suffix,
                style: _figureStyle(),
              )
            : Text('$value$suffix', style: _figureStyle()),
      ),
    );
  }
}

/// La phrase du bas : courte, grande, personnelle. Le rang s'affiche à côté
/// sur une pastille.
class _Caption extends StatelessWidget {
  const _Caption({
    required this.text,
    required this.skin,
    required this.rank,
    this.outOf,
    this.subtitle,
    this.delay = const Duration(milliseconds: 1300),
  });

  final String text;
  final String? subtitle;
  final WrappedSkin skin;
  final int? rank;
  final int? outOf;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    return WrappedReveal(
      delay: delay,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rank != null) ...[
            WrappedRankBadge(rank: rank!, skin: skin, size: 22, outOf: outOf),
            const SizedBox(height: 14),
          ],
          Text(
            text,
            style: WrappedType.title(skin.text, size: 36).copyWith(
              height: 1.08,
              letterSpacing: .2,
              shadows: [
                Shadow(
                  color: const Color(0xFF000000).withValues(alpha: .28),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: WrappedType.label(
                skin.text.withValues(alpha: .9),
                size: 16,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OpeningSlide extends StatelessWidget {
  const _OpeningSlide({
    required this.skin,
    required this.wrapped,
    required this.playerName,
    required this.playerPhoto,
  });

  final WrappedSkin skin;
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
    if (NouveauDesign.actif) return _nuit();
    final name = (playerName ?? '').trim();
    return _SlideFrame(
      skin: skin,
      watermark: Icons.sports_soccer_rounded,
      top: _SlideLabel(
          text: wrappedSlideTitle(WrappedSlideKind.opening, wrapped),
          skin: skin),
      middle: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (WrappedPhoto.shows(name)) ...[
            WrappedReveal(
              delay: const Duration(milliseconds: 100),
              child: Align(
                alignment: Alignment.centerLeft,
                child: WrappedPhoto(
                  name: name,
                  photoUrl: playerPhoto,
                  skin: skin,
                  size: 96,
                  isGoalkeeper: wrapped.playsInGoal,
                ),
              ),
            ),
            const SizedBox(height: 22),
          ],
          _GiantFigure(
            value: int.tryParse(wrapped.seasonName) ?? 0,
            skin: skin,
            size: 250,
            suffix: '',
            countUp: false,
          ),
        ],
      ),
      bottom: WrappedReveal(
        delay: const Duration(milliseconds: 1000),
        child: Text(
          _phrase,
          style: WrappedType.title(skin.text, size: 36).copyWith(height: 1.08),
        ),
      ),
    );
  }
}

/// Un chiffre, une phrase : le format de presque tous les écrans.
class _FigureSlide extends StatelessWidget {
  const _FigureSlide({
    required this.skin,
    required this.kind,
    required this.label,
    required this.value,
    required this.rank,
    required this.caption,
    this.icon,
  });

  final WrappedSkin skin;
  final String label;
  final WrappedSlideKind kind;
  final num value;
  final int? rank;
  final String caption;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
    return _SlideFrame(
      skin: skin,
      watermark: icon,
      top: _SlideLabel(text: label, skin: skin),
      middle: _GiantFigure(value: value, skin: skin),
      bottom: _Caption(text: caption, skin: skin, rank: rank),
    );
  }
}

/// Le pourcentage de victoires. Il n'existe pas sans match joué : dans ce cas
/// on le dit, plutôt que d'écrire un zéro qui ferait croire à un mauvais bilan.
class _WinRateSlide extends StatelessWidget {
  const _WinRateSlide({required this.skin, required this.wrapped});

  final WrappedSkin skin;
  final SeasonWrapped wrapped;

  String get _phrase => wrapped.winPct == null
      ? 'Il faut au moins une feuille de match pour en calculer un.'
      : 'De victoires quand tu joues.';

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
    final winPct = wrapped.winPct;

    if (winPct == null) {
      return _SlideFrame(
        skin: skin,
        top: _SlideLabel(
            text: wrappedSlideTitle(WrappedSlideKind.winRate, wrapped),
            skin: skin),
        middle: WrappedReveal(
          delay: const Duration(milliseconds: 200),
          child: Text(
            _aucunMatch,
            style: WrappedType.title(skin.figure, size: 52),
          ),
        ),
        bottom: _Caption(
          text: _phrase,
          skin: skin,
          rank: null,
          delay: const Duration(milliseconds: 700),
        ),
      );
    }

    return _SlideFrame(
      skin: skin,
      watermark: Icons.trending_up_rounded,
      top: _SlideLabel(
          text: wrappedSlideTitle(WrappedSlideKind.winRate, wrapped),
          skin: skin),
      middle:
          _GiantFigure(value: winPct.round(), skin: skin, suffix: '\u00A0%'),
      bottom: _Caption(
        text: _phrase,
        skin: skin,
        rank: wrapped.winPctRank,
        outOf: wrapped.winPctPool,
      ),
    );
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
    required this.skin,
    required this.label,
    required this.name,
    required this.photo,
    required this.caption,
    this.mine,
    this.mePhoto,
    this.meInGoal = false,
  });

  final WrappedSkin skin;
  final String label;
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
    final tied = tiedNames.length > 1;
    final tiedPhotos = splitTiedPhotos(photo);
    if (NouveauDesign.actif) return _nuit(tiedNames, tiedPhotos);
    final groupSize = tiedNames.length + (WrappedPhoto.shows(mine) ? 1 : 0);
    // Tous les ex æquo tiennent sur une ligne.
    final tiedPhotoSize =
        groupSize <= 2 ? 112.0 : (groupSize == 3 ? 98.0 : 72.0);
    return _SlideFrame(
      skin: skin,
      top: _SlideLabel(text: label, skin: skin),
      middle: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tied) ...[
            WrappedReveal(
              delay: const Duration(milliseconds: 150),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  if (WrappedPhoto.shows(mine))
                    WrappedPhoto(
                      name: mine ?? '',
                      photoUrl: mePhoto,
                      isGoalkeeper: meInGoal,
                      skin: skin,
                      size: tiedPhotoSize,
                    ),
                  for (var i = 0; i < tiedNames.length; i++)
                    WrappedPhoto(
                      name: tiedNames[i],
                      photoUrl: i < tiedPhotos.length ? tiedPhotos[i] : null,
                      skin: skin,
                      size: tiedPhotoSize,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 22),
          ] else if (WrappedPhoto.shows(name) || WrappedPhoto.shows(mine)) ...[
            WrappedReveal(
              delay: const Duration(milliseconds: 150),
              child: WrappedPhoto.shows(mine) && WrappedPhoto.shows(name)
                  ? WrappedDuoPhotos(
                      skin: skin,
                      leftName: mine ?? '',
                      leftPhotoUrl: mePhoto,
                      leftIsGoalkeeper: meInGoal,
                      rightName: name,
                      rightPhotoUrl: photo,
                    )
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: WrappedPhoto(
                        name: WrappedPhoto.shows(name) ? name : mine ?? '',
                        photoUrl: WrappedPhoto.shows(name) ? photo : mePhoto,
                        isGoalkeeper: !WrappedPhoto.shows(name) && meInGoal,
                        skin: skin,
                        size: 180,
                      ),
                    ),
            ),
            const SizedBox(height: 22),
          ],
          WrappedReveal(
            delay: const Duration(milliseconds: 600),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                tied
                    ? name
                        .toUpperCase()
                        .replaceAll(', ', '\n')
                        .replaceAll(' ET ', '\nET ')
                    : name.toUpperCase(),
                style: WrappedType.figure(skin.figure, size: tied ? 84 : 120)
                    .copyWith(letterSpacing: -1, height: .95),
              ),
            ),
          ),
        ],
      ),
      bottom: _Caption(
        text: caption,
        skin: skin,
        rank: null,
        delay: const Duration(milliseconds: 1100),
      ),
    );
  }
}

/// La clôture : l'essentiel en trois chiffres, et le partage.
class _ClosingSlide extends StatelessWidget {
  const _ClosingSlide({
    required this.skin,
    required this.wrapped,
    required this.playerName,
    required this.playerPhoto,
    required this.onShare,
    required this.statsMask,
  });

  final WrappedSkin skin;
  final SeasonWrapped wrapped;
  final int statsMask;
  final String? playerName;
  final String? playerPhoto;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
    // Le texte du bouton suit la luminosité de son fond : blanc sur un fond
    // sombre ou vif, encre foncée sur un fond clair.
    final shareInk = skin.badge.computeLuminance() > .5
        ? const Color(0xFF14101F)
        : Colors.white;

    return _SlideFrame(
      skin: skin,
      watermark: Icons.emoji_events_rounded,
      top: _SlideLabel(
          text: wrappedSlideTitle(WrappedSlideKind.closing, wrapped),
          skin: skin),
      // La fiche récapitulative : c'est exactement l'image qui se partage.
      middle: WrappedReveal(
        delay: const Duration(milliseconds: 200),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                // La fiche garde sa proportion : elle se lit en grand et le
                // reste de l'écran défile, le bouton de partage restant en bas.
                child: FittedBox(
                  fit: BoxFit.fitWidth,
                  child: SeasonWrappedFullShareSheet(
                    wrapped: wrapped,
                    playerName: playerName,
                    statsMask: statsMask,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      bottom: WrappedReveal(
        delay: const Duration(milliseconds: 900),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              onPressed: onShare,
              style: FilledButton.styleFrom(
                backgroundColor: skin.badge,
                foregroundColor: shareInk,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
                textStyle: WrappedType.title(shareInk, size: 24)
                    .copyWith(letterSpacing: 1.6),
              ),
              icon: const Icon(Icons.ios_share_rounded, size: 26),
              label: const Text('PARTAGER MON ANNÉE'),
            ),
          ],
        ),
      ),
    );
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
  const _ResponsivenessSlide({required this.skin, required this.wrapped});

  final WrappedSkin skin;
  final SeasonWrapped wrapped;

  String get _phrase => wrapped.avgResponseHours == null
      ? 'Les disponibilités ouvrent '
          '${wrappedOpenDelayLabel(ClubRules.featuresOpenDays)} '
          'avant chaque match. Réponds vite pour figurer ici.'
      : 'En moyenne, entre l’ouverture des disponibilités et ta réponse.';

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
    final hours = wrapped.avgResponseHours;

    if (hours == null) {
      return _SlideFrame(
        skin: skin,
        top: _SlideLabel(
            text: wrappedSlideTitle(WrappedSlideKind.responsiveness, wrapped),
            skin: skin),
        middle: WrappedReveal(
          delay: const Duration(milliseconds: 200),
          child: Text(
            _aucuneReponse,
            style: WrappedType.title(skin.figure, size: 52),
          ),
        ),
        bottom: _Caption(
          text: _phrase,
          skin: skin,
          rank: null,
          delay: const Duration(milliseconds: 700),
        ),
      );
    }

    final delay = WrappedDelay.fromHours(hours);
    final minutes = delay.minutes;

    return _SlideFrame(
      skin: skin,
      top: _SlideLabel(
          text: wrappedSlideTitle(WrappedSlideKind.responsiveness, wrapped),
          skin: skin),
      middle: minutes == null
          ? _GiantFigure(
              value: delay.figure,
              skin: skin,
              suffix: delay.suffix,
            )
          // Un délai en deux nombres se lit en deux temps.
          : FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: WrappedDelayCountUp(
                hours: delay.figure,
                minutes: minutes,
                style: WrappedType.figure(skin.figure),
              ),
            ),
      bottom: _Caption(
        text: _phrase,
        skin: skin,
        rank: wrapped.avgResponseRank,
        outOf: wrapped.avgResponsePool,
      ),
    );
  }
}

class _PositionSlide extends StatelessWidget {
  const _PositionSlide({required this.skin, required this.wrapped});

  final WrappedSkin skin;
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
    if (NouveauDesign.actif) return _nuit();
    final positions = wrapped.positionShares;
    final reduced = wrappedReducedMotion(context);

    if (positions.isEmpty) {
      return _SlideFrame(
        skin: skin,
        top: _SlideLabel(
            text: wrappedSlideTitle(WrappedSlideKind.position, wrapped),
            skin: skin),
        middle: WrappedReveal(
          delay: const Duration(milliseconds: 160),
          child: Text(
            _jamaisAligne,
            style: WrappedType.title(skin.figure, size: 40),
          ),
        ),
        bottom: _Caption(
          text: _phrase,
          skin: skin,
          rank: null,
          delay: const Duration(milliseconds: 700),
        ),
      );
    }

    return _SlideFrame(
      skin: skin,
      top: _SlideLabel(
          text: wrappedSlideTitle(WrappedSlideKind.position, wrapped),
          skin: skin),
      middle: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: SizedBox(
              width: 268,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: reduced ? 1 : 0, end: 1),
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 1600),
                curve: Curves.easeOutCubic,
                builder: (context, progress, _) => WrappedInkPitch(
                  skin: skin,
                  positions: positions,
                  progress: progress,
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          WrappedReveal(
            delay: const Duration(milliseconds: 1400),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LE PLUS SOUVENT',
                  style: WrappedType.label(skin.muted, size: 18),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    (wrapped.topPosition ?? '').toUpperCase(),
                    style: WrappedType.title(skin.figure, size: 42),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottom: _Caption(
        text: _phrase,
        skin: skin,
        rank: wrapped.versatilityRank,
        delay: const Duration(milliseconds: 1700),
      ),
    );
  }
}

class _BadgesSlide extends ConsumerWidget {
  const _BadgesSlide({
    required this.skin,
    required this.wrapped,
    required this.preview,
  });

  final WrappedSkin skin;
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

    if (NouveauDesign.actif) return _nuit(total, vignettes, sansVignette);

    if (total == 0) {
      return _SlideFrame(
        skin: skin,
        top: _SlideLabel(
            text: wrappedSlideTitle(WrappedSlideKind.badges, wrapped),
            skin: skin),
        middle: WrappedReveal(
          delay: const Duration(milliseconds: 200),
          child: Text(
            _aucunBadge,
            style: WrappedType.title(skin.figure, size: 46),
          ),
        ),
        bottom: _Caption(
          text: _phrase(total),
          skin: skin,
          rank: null,
          delay: const Duration(milliseconds: 700),
        ),
      );
    }

    // Tous les badges sont montrés. Plus il y en a, plus la grille a de
    // colonnes ; si cela ne suffit pas, le tout est réduit pour tenir.
    final colonnes = total <= 12 ? 4 : (total <= 20 ? 5 : 6);

    return _SlideFrame(
      skin: skin,
      fill: true,
      top: _SlideLabel(
          text: wrappedSlideTitle(WrappedSlideKind.badges, wrapped),
          skin: skin),
      middle: LayoutBuilder(
        builder: (context, boite) => FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: boite.maxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // La grille occupe déjà la moitié de l'écran : le compte se
                // lit plus petit que sur les écrans qui ne portent qu'un
                // chiffre.
                _GiantFigure(value: total, skin: skin, size: 84),
                const SizedBox(height: 16),
                WrappedReveal(
                  delay: const Duration(milliseconds: 900),
                  child: _grille(
                      vignettes, sansVignette, colonnes, boite.maxWidth),
                ),
                // La légende du bas ne doit pas coller à la dernière rangée.
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
      bottom: _Caption(
        text: _phrase(total),
        skin: skin,
        rank: null,
        delay: const Duration(milliseconds: 1500),
      ),
    );
  }

  Widget _grille(
    List<ArmoireBadge> montrees,
    List<SeasonWrappedBadge> sansVignette,
    int colonnes,
    double largeurTotale,
  ) {
    const ecart = 12.0;
    final largeur = (largeurTotale - (colonnes - 1) * ecart) / colonnes;
    final embleme = largeur < 70 ? largeur : 70.0;
    // Tous les emblèmes n'ont pas la même hauteur : un badge de palmarès
    // porte des étoiles au-dessus du rectangle. On réserve la plus grande
    // hauteur pour tout le monde, sinon les rangées se décalent.
    var hauteur = 0.0;
    for (final badge in montrees) {
      final h = _hauteurEmbleme(badge) * embleme;
      if (h > hauteur) hauteur = h;
    }
    return Wrap(
      spacing: ecart,
      runSpacing: 8,
      children: [
        for (final badge in montrees)
          _BadgeTile(
            badge: badge,
            skin: skin,
            largeur: largeur,
            embleme: embleme,
            hauteurEmbleme: hauteur,
          ),
        for (final badge in sansVignette) _BadgeChip(badge: badge, skin: skin),
      ],
    );
  }
}

/// La vignette exacte de l'armoire à badges : illustration, valeur atteinte et
/// critère. Redessiner un badge ici, c'est prendre le risque qu'il diverge.
/// La hauteur d'un emblème rapportée à sa largeur, telle que l'armoire la
/// calcule.
double _hauteurEmbleme(ArmoireBadge badge) {
  return badgeEmblemHeightRatio(hasStar: badge.def.hasStar);
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({
    required this.badge,
    required this.skin,
    required this.largeur,
    required this.embleme,
    required this.hauteurEmbleme,
  });

  final ArmoireBadge badge;
  final WrappedSkin skin;
  final double largeur;
  final double embleme;
  final double hauteurEmbleme;

  /// Deux lignes de nom, réservées même quand une seule est écrite : sans
  /// cela, les vignettes n'ont pas la même hauteur et les lignes se décalent.
  static const double _hauteurNom = 38;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: largeur,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: hauteurEmbleme,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ExcludeSemantics(
                child: BadgeEmblem(
                  emoji: badge.def.emoji,
                  imageUrl: badge.def.imageUrl,
                  color: badge.def.color,
                  // Le palier qu'il a fallu atteindre, pas le total du jour :
                  // un « Vétéran » se lit à 100 matchs, même si le compteur
                  // affiche 132 depuis.
                  baremeLabel: baremeLabelFor(
                    badge.def.metric,
                    badge.def.threshold,
                  ),
                  descriptor: badgeDescriptorFor(
                    code: badge.def.code,
                    metric: badge.def.metric,
                    category: badge.def.category,
                    name: badge.def.name,
                    year: badge.wonYear,
                  ),
                  showStar: badge.def.hasStar,
                  starCount: badge.stars,
                  size: embleme,
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          SizedBox(
            height: _hauteurNom,
            child: Text(
              badge.def.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  WrappedType.body(skin.text, size: 15).copyWith(height: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({required this.badge, required this.skin});

  final SeasonWrappedBadge badge;
  final WrappedSkin skin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: skin.figure.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge.emoji.isNotEmpty) ...[
            Text(
              displayBadgeEmoji(badge.emoji),
              style: const TextStyle(fontSize: 15),
            ),
            const SizedBox(width: 7),
          ],
          Text(badge.name, style: WrappedType.body(skin.text, size: 18)),
        ],
      ),
    );
  }
}

/// Une ligne du récapitulatif : intitulé à gauche, valeur à droite, rang au
/// bout. Les colonnes restent fixes ; des bandes alternées rattachent
/// visuellement chaque intitulé à sa valeur sans alourdir le fond du bilan.
class WrappedRecapLine extends StatelessWidget {
  const WrappedRecapLine({
    super.key,
    required this.stat,
    required this.skin,
    this.dense = false,
    this.highlighted = false,
    this.size,
  });

  final SeasonWrappedStat stat;
  final double? size;
  final WrappedSkin skin;
  final bool dense;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final size = this.size ?? (dense ? 12.0 : 17.0);

    return Container(
      margin: EdgeInsets.symmetric(vertical: dense ? 1 : 3),
      padding: EdgeInsets.symmetric(
        horizontal: 8,
        vertical: dense ? 3 : 4,
      ),
      // Fond alterné et fine ligne : l'œil suit la ligne du libellé à sa valeur.
      decoration: BoxDecoration(
        color: highlighted ? skin.text.withValues(alpha: .055) : null,
        borderRadius: BorderRadius.circular(6),
        border: dense
            ? Border(
                bottom: BorderSide(color: skin.text.withValues(alpha: .14)),
              )
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            flex: 7,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                stat.shortLabel.toUpperCase(),
                maxLines: 1,
                style: WrappedType.label(
                  // La graisse fine perd en presence : on la rattrape par
                  // le contraste plutot qu'en reepaississant.
                  skin.muted.withValues(alpha: .92),
                  size: size - 2,
                ).copyWith(letterSpacing: 1.4),
              ),
            ),
          ),
          Expanded(
            flex: 10,
            child: Text(
              stat.value,
              maxLines: 1,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: WrappedType.title(skin.figure, size: size + 5)
                  .copyWith(fontWeight: FontWeight.w400),
            ),
          ),
          SizedBox(
            width: dense ? 30 : 46,
            child: Text(
              stat.isRanked ? wrappedOrdinal(stat.rank!) : '',
              textAlign: TextAlign.right,
              style: WrappedType.label(skin.badge, size: size - 3)
                  .copyWith(letterSpacing: dense ? null : 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

/// Le onze type de l'année : un terrain, onze joueurs, et pour chacun son taux
/// de victoire au poste.
class _XiSlide extends StatelessWidget {
  const _XiSlide({
    required this.skin,
    required this.label,
    required this.xi,
  });

  final WrappedSkin skin;
  final String label;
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
    if (NouveauDesign.actif) return _nuit(context, lines);

    return _SlideFrame(
      skin: skin,
      fill: true,
      watermark: Icons.groups_rounded,
      top: _SlideLabel(
        text: label,
        skin: skin,
      ),
      middle: WrappedReveal(
        delay: const Duration(milliseconds: 150),
        child: LayoutBuilder(
          builder: (context, box) {
            // Tout tient sur un écran : la taille des photos suit la hauteur
            // disponible et le nombre de lignes du dispositif.
            final photo = ((box.maxHeight - 28) / lines.length - 28)
                .clamp(34.0, 60.0)
                .toDouble();
            return Container(
              height: box.maxHeight,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF000000).withValues(alpha: .26),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: skin.text.withValues(alpha: .35),
                  width: 2,
                ),
              ),
              child: CustomPaint(
                painter: _PitchLinesPainter(
                  color: skin.text.withValues(alpha: .16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final line in lines)
                      Row(
                        children: [
                          for (final player in line)
                            Expanded(
                              child: _XiPlayerCell(
                                player: player,
                                skin: skin,
                                photoSize: photo,
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      bottom: _Caption(
        text: 'L’équipe de l’année',
        subtitle: 'Basée sur les taux de victoire',
        skin: skin,
        rank: null,
        delay: const Duration(milliseconds: 900),
      ),
    );
  }
}

class _XiPlayerCell extends StatelessWidget {
  const _XiPlayerCell({
    required this.player,
    required this.skin,
    this.photoSize = 60,
  });

  final WrappedXiPlayer player;
  final WrappedSkin skin;
  final double photoSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: photoSize + 4,
          height: photoSize + 4,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (WrappedPhoto.shows(player.name)) ...[
                WrappedPhoto(
                  name: player.name,
                  photoUrl: player.photo,
                  isGoalkeeper: player.family == 'Gardien',
                  skin: skin,
                  size: photoSize,
                ),
                Positioned(
                  bottom: -4,
                  right: -6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: skin.badge,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: player.isMe
                            ? const Color(0xFFFFD54A)
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Text(
                      '${player.winPct.round()}\u00A0%',
                      style: WrappedType.title(skin.badgeText, size: 15),
                    ),
                  ),
                ),
              ] else
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: skin.badge,
                    border: Border.all(
                      color: player.isMe
                          ? const Color(0xFFFFD54A)
                          : Colors.transparent,
                      width: 4,
                    ),
                  ),
                  child: FittedBox(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        '${player.winPct.round()}\u00A0%',
                        style: WrappedType.title(skin.badgeText, size: 22),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            player.name,
            maxLines: 1,
            style: WrappedType.title(skin.text, size: 17)
                .copyWith(letterSpacing: .2),
          ),
        ),
      ],
    );
  }
}

/// Les traits d'un terrain, très discrets, derrière le onze type : ligne
/// médiane, rond central et surfaces.
class _PitchLinesPainter extends CustomPainter {
  const _PitchLinesPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final field = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    canvas.drawRRect(
      RRect.fromRectAndRadius(field, const Radius.circular(12)),
      paint,
    );
    final midY = field.center.dy;
    canvas.drawLine(Offset(field.left, midY), Offset(field.right, midY), paint);
    canvas.drawCircle(field.center, field.width * .17, paint);
    final boxWidth = field.width * .5;
    final boxHeight = field.height * .13;
    canvas.drawRect(
      Rect.fromLTWH(
          field.center.dx - boxWidth / 2, field.top, boxWidth, boxHeight),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(field.center.dx - boxWidth / 2, field.bottom - boxHeight,
          boxWidth, boxHeight),
      paint,
    );
  }

  @override
  bool shouldRepaint(_PitchLinesPainter oldDelegate) =>
      oldDelegate.color != color;
}
