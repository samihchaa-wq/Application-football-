import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/word_safe_text.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/scene_nuit.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_motion.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_theme.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';

part 'ceremony_nuit.dart';

/// Referme la cérémonie.
void _leave(BuildContext context) =>
    context.canPop() ? context.pop() : context.go('/');

const _nominated = 'Tu es nominé : tu ne peux pas voter pour toi.';
const _noCandidate = 'Aucun candidat dans cette catégorie.';
const _skipLabel = 'Passer cette catégorie';
const _noVote = 'Aucun vote dans cette catégorie.';

/// Le badge d'un trophée.
Widget _trophy(CeremonyBadge badge, int year, double size) => BadgeEmblem(
      emoji: '🏆',
      imageUrl: badge.imageUrl,
      color: badge.color,
      descriptor: BadgeDescriptor(badge.name.toUpperCase(), '$year', true),
      size: size,
    );

const Color _kGold = Color(0xFFFFD96A);
const Color _kInk = Color(0xFF050505);
const Color _kCream = Color(0xFFF6E7B4);

/// La cérémonie de fin d'année : un autre monde que le récap, noir et or.
/// Pendant le vote, chacun choisit un joueur par catégorie. À la clôture,
/// les résultats se dévoilent catégorie après catégorie, Ballon d'or en
/// dernier.
class SeasonCeremonyPage extends ConsumerStatefulWidget {
  const SeasonCeremonyPage({super.key});

  @override
  ConsumerState<SeasonCeremonyPage> createState() => _SeasonCeremonyPageState();
}

class _SeasonCeremonyPageState extends ConsumerState<SeasonCeremonyPage> {
  @override
  void initState() {
    super.initState();
    // L'état est gardé par le bouton de la barre : on le relit à l'ouverture
    // (vote terminé entre-temps, nouveaux votes).
    Future.microtask(() {
      if (mounted) ref.invalidate(ceremonyStateProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ceremonyStateProvider);
    final body = state.when(
      // Relecture de l'état (retour dans l'appli, toutes les 5 min) : on
      // garde l'écran en place au lieu de repartir du début.
      skipLoadingOnReload: true,
      skipLoadingOnRefresh: true,
      loading: () => const _Waiting(),
      error: (_, __) => const _Message('La cérémonie est indisponible.'),
      data: (ceremony) {
        if (!ceremony.enabled || ceremony.categories.isEmpty) {
          return const _Message("Pas de cérémonie pour l'instant.");
        }
        if (ceremony.isClosed) return const _ResultsFlow();
        return _VotingFlow(ceremony: ceremony);
      },
    );
    return Scaffold(
      backgroundColor: _kInk,
      // Le nouveau design compte lui-même les bords de l'écran.
      body: body,
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => const _CeremonieNuit(
        titre: 'Cérémonie',
        centre: true,
        corps: [Center(child: NuitAttend(taille: 30))],
      );
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => _CeremonieNuit(
        titre: 'Cérémonie',
        centre: true,
        corps: [_RienNuit(text.replaceAll("'", '’'))],
      );
}

class _HomeBadge extends StatelessWidget {
  const _HomeBadge();

  @override
  Widget build(BuildContext context) => const Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: EdgeInsets.only(left: 6, top: 4),
          child: PfClubHomeButton(),
        ),
      );
}

class _CloseButton extends StatelessWidget {
  const _CloseButton();

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topRight,
        child: IconButton(
          tooltip: 'Fermer',
          icon: const Icon(Icons.close_rounded, color: _kCream),
          onPressed: () => _leave(context),
        ),
      );
}

/// Cadre commun : fond noir, halo or, bouton fermer, contenu centré.
class _Stage extends StatelessWidget {
  const _Stage({required this.child, this.progress});
  final Widget child;
  final double? progress;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -.6),
            radius: 1.1,
            colors: [Color(0xFF2A2108), _kInk],
          ),
        ),
        child: Stack(
          children: [
            if (progress != null)
              Positioned(
                left: 64,
                right: 56,
                top: 22,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    color: _kGold,
                    backgroundColor: _kGold.withValues(alpha: .18),
                  ),
                ),
              ),
            const _CloseButton(),
            const _HomeBadge(),
            Positioned.fill(
              top: 52,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: child,
              ),
            ),
          ],
        ),
      );
}

class _GoldButton extends StatelessWidget {
  const _GoldButton({required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  /// Dessiné à la main : le thème de l'appli ne doit pas teinter ce bouton en
  /// rouge, le texte sombre y serait illisible.
  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return NuitBouton.rouge(_minusculesNuit(label), onTap: onPressed);
  }
}

class _Portrait extends StatelessWidget {
  const _Portrait({
    required this.candidate,
    required this.size,
    this.goalkeeper = false,
    this.ring = false,
  });
  final CeremonyCandidate candidate;
  final double size;
  final bool goalkeeper;
  final bool ring;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .04),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _kGold.withValues(alpha: .12),
          border: Border.all(
            color: ring ? _kGold : _kGold.withValues(alpha: .6),
            width: ring ? 5 : 1.5,
          ),
          boxShadow: ring
              ? [BoxShadow(color: _kGold.withValues(alpha: .7), blurRadius: 26)]
              : null,
        ),
        child: ClipOval(
          child: PlayerAvatar(
            photoUrl: candidate.photo,
            name: candidate.name,
            isGoalkeeper: goalkeeper,
            size: size * .92,
            fallbackScale: 1,
          ),
        ),
      );
}

// ───────────────────────── Vote ─────────────────────────

class _VotingFlow extends ConsumerStatefulWidget {
  const _VotingFlow({required this.ceremony});
  final CeremonyState ceremony;

  @override
  ConsumerState<_VotingFlow> createState() => _VotingFlowState();
}

class _VotingFlowState extends ConsumerState<_VotingFlow> {
  /// 0 = accueil, 1..n = catégories, n+1 = récapitulatif.
  int _step = 0;
  late final Map<String, String?> _choices = {
    for (final c in widget.ceremony.categories) c.key: c.myVote,
  };
  String? _picked;
  bool _saving = false;
  String? _error;

  /// On change un vote depuis la liste, puis on y revient.
  bool _editing = false;

  List<CeremonyCategory> get _cats => widget.ceremony.categories;

  void _next() => _go(_editing ? _cats.length + 1 : _step + 1);

  void _edit(int step) {
    _go(step);
    _editing = true;
  }

  void _go(int step) => setState(() {
        _editing = false;
        _step = step;
        _error = null;
        _picked = step >= 1 && step <= _cats.length
            ? _choices[_cats[step - 1].key]
            : null;
      });

  Future<void> _validate() async {
    final category = _cats[_step - 1];
    final picked = _picked;
    if (picked == null) return;
    if (picked == _choices[category.key]) {
      _next();
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(ceremonyRepositoryProvider).vote(category.key, picked);
      _choices[category.key] = picked;
      if (mounted) {
        setState(() => _saving = false);
        _next();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = "Le vote n'a pas pu être enregistré. Réessaie.";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ceremony = widget.ceremony;
    if (!ceremony.canVote && _step == 0) {
      final closed = _Intro(
        title: 'LA CÉRÉMONIE ${ceremony.year}',
        subtitle:
            "Le vote est réservé aux joueurs qui ont pris part à l'année. "
            'Reviens aux résultats !',
        closes: ceremony.closesAt,
        button: null,
      );
      return closed;
    }
    final last = _cats.length + 1;
    // Une catégorie supprimée par l'admin pendant le vote (l'état est relu
    // toutes les 5 minutes) ne doit pas laisser une étape qui n'existe plus.
    if (_step > last) _step = last;
    final Widget body;
    if (_step == 0) {
      body = _Intro(
        title: 'LA CÉRÉMONIE ${ceremony.year}',
        subtitle: '${AppFormats.counted(_cats.length, 'trophée')}. '
            'Un joueur par catégorie. '
            'Ton vote reste secret.',
        closes: ceremony.closesAt,
        button: _GoldButton(label: 'VOTER', onPressed: () => _go(1)),
      );
    } else if (_step == last) {
      body = _Summary(
        categories: _cats,
        choices: _choices,
        ceremony: ceremony,
        onEdit: _edit,
      );
    } else {
      final category = _cats[_step - 1];
      body = _VoteStep(
        key: ValueKey(category.key),
        category: category,
        picked: _picked,
        saving: _saving,
        error: _error,
        onPick: (id) => setState(() => _picked = id),
        onValidate: _validate,
        onSkip: _next,
        step: _step,
        total: _cats.length,
      );
    }
    return _EtapeNuit(_step, body);
  }
}

class _Intro extends StatelessWidget {
  const _Intro({
    required this.title,
    required this.subtitle,
    required this.closes,
    required this.button,
  });
  final String title;
  final String subtitle;
  final DateTime? closes;
  final Widget? button;

  @override
  Widget build(BuildContext context) {
    final closing = closes;
    return _nuit();
  }
}

String _date(DateTime d) {
  const months = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];
  return '${AppFormats.dayOfMonth(d.day)} ${months[d.month - 1]}';
}

class _VoteStep extends StatelessWidget {
  const _VoteStep({
    super.key,
    required this.category,
    required this.picked,
    required this.saving,
    required this.error,
    required this.onPick,
    required this.onValidate,
    required this.onSkip,
    required this.step,
    required this.total,
  });
  final CeremonyCategory category;
  final String? picked;
  final bool saving;
  final String? error;
  final ValueChanged<String> onPick;
  final VoidCallback onValidate;
  final VoidCallback onSkip;

  /// La catégorie en cours, sur combien.
  final int step;
  final int total;

  Widget _tile(CeremonyCandidate c, double width) {
    final selected = c.id == picked && !c.isMe;
    final tile = Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: c.isMe ? null : () => onPick(c.id),
        // Pas de cadre : la sélection se lit sur l'anneau doré de la photo.
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            _Portrait(
              candidate: c,
              size: width * .9,
              goalkeeper: category.isGoalkeeperAward,
              ring: selected,
            ),
            const SizedBox(height: 8),
            WordSafeText(
              c.isMe ? '${c.name} (toi)' : c.name,
              maxLines: 2,
              minScale: .5,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: WrappedType.label(
                selected ? _kGold : Colors.white,
                size: 17,
              ).copyWith(
                shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
              ),
            ),
          ],
        ),
      ),
    );
    // Les autres nominés s'atténuent une fois un choix fait.
    if (c.isMe) return Opacity(opacity: .45, child: tile);
    if (picked != null && !selected) return Opacity(opacity: .6, child: tile);
    return tile;
  }

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.categories,
    required this.choices,
    required this.ceremony,
    required this.onEdit,
  });
  final List<CeremonyCategory> categories;
  final Map<String, String?> choices;
  final CeremonyState ceremony;
  final ValueChanged<int> onEdit;

  String get _when => switch (ceremony.closesAt) {
        null => 'Résultats à la clôture du vote.',
        final d => 'Résultats le ${_date(d)}.',
      };

  String _turnout(int voters) => '$voters votant${voters > 1 ? 's' : ''} '
      'sur ${ceremony.electorate}';

  @override
  Widget build(BuildContext context) {
    // Le compteur du serveur date de l'ouverture de l'écran : si cette
    // personne vient de voter pour la première fois, elle en fait partie.
    final alreadyVoted = [
      for (final c in categories) c.myVote,
    ].any((v) => v != null);
    final votedNow = choices.values.any((v) => v != null);
    final voters = ceremony.voters + (!alreadyVoted && votedNow ? 1 : 0);
    return _nuit(context, vote: alreadyVoted || votedNow, n: voters);
  }
}

// ───────────────────────── Résultats ─────────────────────────

class _ResultsFlow extends ConsumerStatefulWidget {
  const _ResultsFlow();

  @override
  ConsumerState<_ResultsFlow> createState() => _ResultsFlowState();
}

class _ResultsFlowState extends ConsumerState<_ResultsFlow> {
  int _step = 0;
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(ceremonyResultsProvider);
    return results.when(
      skipLoadingOnReload: true,
      loading: () => const _Waiting(),
      error: (_, __) => const _Message('Résultats indisponibles.'),
      data: (data) {
        if (!data.available || data.results.isEmpty) {
          return const _Message('Résultats indisponibles.');
        }
        final list = data.results;
        final total = list.length + 1;
        final Widget body;
        if (_step == 0) {
          body = _Intro(
            title: 'LES RÉSULTATS',
            subtitle:
                '${data.voters} joueur${data.voters > 1 ? 's ont' : ' a'} '
                'voté. Place au dévoilement.',
            closes: null,
            button: _GoldButton(
              label: 'COMMENCER',
              onPressed: () => setState(() {
                _step = 1;
                _revealed = false;
              }),
            ),
          );
        } else {
          final result = list[_step - 1];
          final isLast = _step == list.length;
          body = _Reveal(
            key: ValueKey(result.key),
            result: result,
            year: data.year,
            revealed: _revealed,
            onReveal: () => setState(() => _revealed = true),
            step: _step,
            total: list.length,
            buttonLabel: isLast ? 'TERMINER' : 'CATÉGORIE SUIVANTE',
            onNext: () {
              if (isLast) {
                _leave(context);
              } else {
                setState(() {
                  _step++;
                  _revealed = false;
                });
              }
            },
          );
        }
        return _EtapeNuit(_step, body);
      },
    );
  }
}

/// Le gagnant voit sa récompense : le badge lui est remis à cet instant.
class _BadgeWon extends ConsumerStatefulWidget {
  const _BadgeWon({
    required this.category,
    required this.badge,
    required this.year,
  });
  final String category;
  final int year;
  final CeremonyBadge badge;

  @override
  ConsumerState<_BadgeWon> createState() => _BadgeWonState();
}

class _BadgeWonState extends ConsumerState<_BadgeWon> {
  @override
  void initState() {
    super.initState();
    ref
        .read(ceremonyRepositoryProvider)
        .claimBadge(widget.category)
        .then((won) {
      if (won && mounted) ref.invalidate(myArmoireProvider);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final badge = widget.badge;
    return _GagneNuit(badge, widget.year);
  }
}

class _Reveal extends StatelessWidget {
  const _Reveal({
    super.key,
    required this.result,
    required this.year,
    required this.revealed,
    required this.onReveal,
    required this.buttonLabel,
    required this.step,
    required this.total,
    required this.onNext,
  });
  final CeremonyResult result;
  final int year;
  final bool revealed;
  final VoidCallback onReveal;
  final String buttonLabel;

  /// Le trophée en cours, sur combien.
  final int step;
  final int total;
  final VoidCallback onNext;

  bool get _goalkeeper => result.kind == 'gardien';

  @override
  Widget build(BuildContext context) {
    return _nuit(context);
  }
}
