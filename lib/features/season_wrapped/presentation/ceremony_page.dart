import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_motion.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_theme.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';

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
    return Scaffold(
      backgroundColor: _kInk,
      body: SafeArea(
        child: state.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: _kGold),
          ),
          error: (_, __) => const _Message('La cérémonie est indisponible.'),
          data: (ceremony) {
            if (!ceremony.enabled || ceremony.categories.isEmpty) {
              return const _Message("Pas de cérémonie pour l'instant.");
            }
            if (ceremony.isClosed) return const _ResultsFlow();
            return _VotingFlow(ceremony: ceremony);
          },
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          const _CloseButton(),
          const _HomeBadge(),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: WrappedType.title(_kCream, size: 26),
              ),
            ),
          ),
        ],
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
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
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

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 52,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: _kGold,
            foregroundColor: _kInk,
            disabledBackgroundColor: _kGold.withValues(alpha: .25),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(label, style: WrappedType.label(_kInk, size: 16)),
        ),
      );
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
          border: Border.all(color: _kGold, width: ring ? 3 : 1.5),
          boxShadow: ring
              ? [
                  BoxShadow(
                      color: _kGold.withValues(alpha: .45), blurRadius: 24)
                ]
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

  List<CeremonyCategory> get _cats => widget.ceremony.categories;

  void _go(int step) => setState(() {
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
      _go(_step + 1);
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
        _go(_step + 1);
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
      return _Stage(
        child: _Intro(
          title: 'LA CÉRÉMONIE ${ceremony.year}',
          subtitle:
              "Le vote est réservé aux joueurs qui ont pris part à l'année. "
              'Reviens aux résultats !',
          closes: ceremony.closesAt,
          button: null,
        ),
      );
    }
    final last = _cats.length + 1;
    final Widget body;
    if (_step == 0) {
      body = _Intro(
        title: 'LA CÉRÉMONIE ${ceremony.year}',
        subtitle:
            '${_cats.length} trophées, des nominés choisis sur leurs stats. '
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
        onEdit: _go,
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
        onSkip: () => _go(_step + 1),
      );
    }
    return _Stage(progress: _step / last, child: body);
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
    return Column(
      children: [
        const Spacer(),
        const Text('🏆', style: TextStyle(fontSize: 72)),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: WrappedType.title(_kGold, size: 38),
        ),
        const SizedBox(height: 12),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: WrappedType.label(_kCream, size: 17),
        ),
        if (closing != null) ...[
          const SizedBox(height: 10),
          Text(
            'Vote ouvert jusqu’au ${_date(closing)}',
            textAlign: TextAlign.center,
            style: WrappedType.label(_kCream.withValues(alpha: .7), size: 14),
          ),
        ],
        const Spacer(),
        if (button != null) button!,
      ],
    );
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
  return '${d.day} ${months[d.month - 1]}';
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
  });
  final CeremonyCategory category;
  final String? picked;
  final bool saving;
  final String? error;
  final ValueChanged<String> onPick;
  final VoidCallback onValidate;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          category.label.toUpperCase(),
          textAlign: TextAlign.center,
          style: WrappedType.title(_kGold, size: 30),
        ),
        if (category.hint.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            category.hint,
            textAlign: TextAlign.center,
            style: WrappedType.label(_kCream.withValues(alpha: .75), size: 14),
          ),
        ],
        const SizedBox(height: 12),
        Expanded(
          child: category.candidates.isEmpty
              ? Center(
                  child: Text(
                    'Aucun candidat dans cette catégorie.',
                    style: WrappedType.label(_kCream, size: 15),
                  ),
                )
              : ListView.separated(
                  itemCount: category.candidates.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final c = category.candidates[i];
                    final selected = c.id == picked;
                    return Semantics(
                      button: true,
                      selected: selected,
                      label: c.name,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => onPick(c.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: selected
                                ? _kGold.withValues(alpha: .16)
                                : _kGold.withValues(alpha: .05),
                            border: Border.all(
                              color: selected
                                  ? _kGold
                                  : _kGold.withValues(alpha: .2),
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              _Portrait(
                                candidate: c,
                                size: 58,
                                goalkeeper: category.isGoalkeeperAward,
                                ring: selected,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: WrappedType.title(
                                        selected ? _kGold : _kCream,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        for (final stat in c.stats)
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  stat.value,
                                                  style: WrappedType.title(
                                                    _kGold,
                                                    size: 18,
                                                  ),
                                                ),
                                                Text(
                                                  stat.label,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: WrappedType.label(
                                                    _kCream.withValues(
                                                      alpha: .7,
                                                    ),
                                                    size: 10,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              error!,
              textAlign: TextAlign.center,
              style: WrappedType.label(const Color(0xFFFF8A80), size: 14),
            ),
          ),
        _GoldButton(
          label: saving ? 'ENREGISTREMENT…' : 'VALIDER',
          onPressed: picked == null || saving ? null : onValidate,
        ),
        TextButton(
          onPressed: saving ? null : onSkip,
          child: Text(
            'Passer cette catégorie',
            style: WrappedType.label(_kCream.withValues(alpha: .7), size: 14),
          ),
        ),
      ],
    );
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

  @override
  Widget build(BuildContext context) {
    final closes = ceremony.closesAt;
    return Column(
      children: [
        Text(
          'TU AS VOTÉ !',
          style: WrappedType.title(_kGold, size: 38),
        ),
        const SizedBox(height: 6),
        Text(
          closes == null
              ? 'Résultats à la clôture du vote.'
              : 'Résultats le ${_date(closes)}.',
          style: WrappedType.label(_kCream, size: 15),
        ),
        const SizedBox(height: 4),
        Text(
          '${ceremony.voters} votant${ceremony.voters > 1 ? 's' : ''} '
          'sur ${ceremony.electorate}',
          style: WrappedType.label(_kCream.withValues(alpha: .7), size: 13),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: ListView.separated(
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final category = categories[i];
              final candidate = category.candidate(choices[category.key]);
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onEdit(i + 1),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: i.isEven
                        ? _kGold.withValues(alpha: .07)
                        : Colors.transparent,
                    border: Border.all(color: _kGold.withValues(alpha: .25)),
                  ),
                  child: Row(
                    children: [
                      if (candidate != null)
                        _Portrait(
                          candidate: candidate,
                          size: 40,
                          goalkeeper: category.isGoalkeeperAward,
                        )
                      else
                        const SizedBox(width: 40, height: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              category.label,
                              style: WrappedType.label(
                                _kCream.withValues(alpha: .7),
                                size: 12,
                              ),
                            ),
                            Text(
                              candidate?.name ?? 'Pas de vote',
                              style: WrappedType.title(
                                candidate == null
                                    ? _kCream.withValues(alpha: .5)
                                    : _kGold,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.edit_outlined,
                        color: _kCream,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        _GoldButton(
          label: 'TERMINER',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
      ],
    );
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
      loading: () =>
          const Center(child: CircularProgressIndicator(color: _kGold)),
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
            revealed: _revealed,
            onReveal: () => setState(() => _revealed = true),
            buttonLabel: isLast ? 'TERMINER' : 'CATÉGORIE SUIVANTE',
            onNext: () {
              if (isLast) {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/');
                }
              } else {
                setState(() {
                  _step++;
                  _revealed = false;
                });
              }
            },
          );
        }
        return _Stage(progress: _step / total, child: body);
      },
    );
  }
}

class _Reveal extends StatelessWidget {
  const _Reveal({
    super.key,
    required this.result,
    required this.revealed,
    required this.onReveal,
    required this.buttonLabel,
    required this.onNext,
  });
  final CeremonyResult result;
  final bool revealed;
  final VoidCallback onReveal;
  final String buttonLabel;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final goalkeeper = result.kind == 'gardien';
    final winners = result.winners;
    final reduced = wrappedReducedMotion(context);
    return Column(
      children: [
        Text(
          result.label.toUpperCase(),
          textAlign: TextAlign.center,
          style: WrappedType.title(_kGold, size: 30),
        ),
        const Spacer(),
        if (!revealed)
          GestureDetector(
            onTap: onReveal,
            child: Column(
              children: [
                const Text('🥁', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 12),
                Text(
                  'Le vainqueur est…',
                  style: WrappedType.title(_kCream, size: 26),
                ),
              ],
            ),
          )
        else if (winners.isEmpty)
          Text(
            'Aucun vote dans cette catégorie.',
            textAlign: TextAlign.center,
            style: WrappedType.label(_kCream, size: 16),
          )
        else
          TweenAnimationBuilder<double>(
            tween: Tween(begin: reduced ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutBack,
            builder: (context, t, child) => Opacity(
              opacity: t.clamp(0, 1),
              child: Transform.scale(scale: .7 + .3 * t, child: child),
            ),
            child: Column(
              children: [
                for (final w in winners) ...[
                  _Portrait(
                    candidate: w.candidate,
                    size: 130,
                    goalkeeper: goalkeeper,
                    ring: true,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    w.candidate.name.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: WrappedType.title(_kGold, size: 34),
                  ),
                  Text(
                    '${w.votes} vote${w.votes > 1 ? 's' : ''}',
                    style: WrappedType.label(_kCream, size: 15),
                  ),
                  const SizedBox(height: 10),
                ],
                for (final p in result.podium.where((e) => e.rank > 1))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${p.rank}. ${p.candidate.name} · ${p.votes}',
                      style: WrappedType.label(
                        _kCream.withValues(alpha: .8),
                        size: 15,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        const Spacer(),
        _GoldButton(
          label: revealed ? buttonLabel : 'DÉVOILER',
          onPressed: revealed ? onNext : onReveal,
        ),
      ],
    );
  }
}
