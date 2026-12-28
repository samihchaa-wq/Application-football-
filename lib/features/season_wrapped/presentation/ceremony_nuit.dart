part of 'ceremony_page.dart';

/// La cérémonie, nouveau design : le noir et l'or restent, le bouton principal
/// est rouge comme partout.

final _nomOrNuit = NuitTexte.texte.enDemi.copyWith(
  color: orCeremonie,
  fontSize: 44,
  height: 48 / 44,
);

/// « LA CÉRÉMONIE 2027 » s'écrit sans capitales.
String _minusculesNuit(String s) =>
    s.isEmpty ? s : s[0] + s.substring(1).toLowerCase();

String _votesNuit(int n) => '$n vote${n > 1 ? 's' : ''}';

class _CeremonieNuit extends StatelessWidget {
  const _CeremonieNuit({
    required this.corps,
    this.titre = '',
    this.faits = 0,
    this.total = 0,
    this.centre = false,
    this.bas = const [],
  });

  final String titre;
  final List<Widget> corps;
  final int faits;
  final int total;
  final bool centre;
  final List<Widget> bas;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              _leave(context),
        },
        child: Focus(
          autofocus: true,
          child: SceneNuit(
            titre: titre,
            encre: orCeremonie,
            faits: faits,
            total: total,
            surFerme: () => _leave(context),
            bas: bas,
            corps: CorpsNuit(
              marge: const EdgeInsets.only(bottom: 8),
              pose: centre ? MainAxisAlignment.center : MainAxisAlignment.start,
              enfants: corps,
            ),
          ),
        ),
      );
}

/// L'étape suivante remplace la précédente en fondu.
class _EtapeNuit extends StatelessWidget {
  const _EtapeNuit(this.etape, this.child);

  final int etape;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: NuitMouvement.dureeDe(
          context,
          const Duration(milliseconds: 260),
        ),
        child: KeyedSubtree(key: ValueKey(etape), child: child),
      );
}

/// Le bouton noir d'ici est ardoise : sur ce fond, il ne se verrait pas.
class _BoutonArdoiseNuit extends StatelessWidget {
  const _BoutonArdoiseNuit(this.texte, {required this.onTap});

  final String texte;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onTap != null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: NuitTeinte.ardoise.fond,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
          ),
          child: NuitAppui(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              alignment: Alignment.center,
              child: Text(
                texte,
                textAlign: TextAlign.center,
                style: NuitTexte.texte,
              ),
            ),
          ),
        ),
      );
}

class _RienNuit extends StatelessWidget {
  const _RienNuit(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 60),
        child: TexteEquilibreNuit(
          texte,
          align: TextAlign.center,
          style: NuitTexte.texte.copyWith(fontSize: 24, height: 30 / 24),
        ),
      );
}

class _PhotoNuit extends StatelessWidget {
  const _PhotoNuit(this.qui, {required this.taille, this.gardien = false});

  final CeremonyCandidate qui;
  final double taille;
  final bool gardien;

  @override
  Widget build(BuildContext context) => PlayerAvatar(
        photoUrl: qui.photo,
        name: qui.name,
        isGoalkeeper: gardien,
        size: taille,
      );
}

/// Le badge d'un trophée, tel quel, cerné d'un trait fin sur le noir.
class _TropheeNuit extends StatelessWidget {
  const _TropheeNuit(this.badge, {required this.annee, required this.largeur});

  final CeremonyBadge badge;
  final int annee;
  final double largeur;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Badge ${badge.name} $annee',
        excludeSemantics: true,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(largeur * .153),
            border: Border.all(
              color: Colors.white.withValues(alpha: .25),
              strokeAlign: BorderSide.strokeAlignOutside,
            ),
          ),
          child: _trophy(badge, annee, largeur),
        ),
      );
}

extension _EntreeNuit on _Intro {
  Widget _nuit() => _CeremonieNuit(
        centre: true,
        corps: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Column(
              children: [
                const Icon(NuitIcones.rcCoupe, size: 120, color: orCeremonie),
                const SizedBox(height: 16),
                TexteEquilibreNuit(
                  _minusculesNuit(title),
                  align: TextAlign.center,
                  style: _nomOrNuit,
                ),
                const SizedBox(height: 10),
                TexteEquilibreNuit(
                  subtitle.replaceAll("'", '’'),
                  align: TextAlign.center,
                  style: NuitTexte.texte.copyWith(height: 24 / 18),
                ),
                if (closes case final d?) ...[
                  const SizedBox(height: 10),
                  TexteEquilibreNuit(
                    'Vote ouvert jusqu’au ${_date(d)}',
                    align: TextAlign.center,
                    style: NuitTexte.texte.enGris.copyWith(height: 24 / 18),
                  ),
                ],
              ],
            ),
          ),
        ],
        bas: [if (button != null) button!],
      );
}

extension _VoteNuit on _VoteStep {
  Widget _nuit() {
    final gris = NuitTexte.texte.enGris.copyWith(height: 23 / 18);
    return _CeremonieNuit(
      titre: category.label,
      faits: step,
      total: total,
      corps: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (category.hint.isNotEmpty)
                Text(
                  category.hint,
                  style: gris.copyWith(color: NuitCouleurs.encre),
                ),
              if (category.candidates.any((c) => c.isMe)) ...[
                const SizedBox(height: 4),
                Text(_nominated, style: gris),
              ],
            ],
          ),
        ),
        if (category.candidates.isEmpty)
          const _RienNuit(_noCandidate)
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 16, 10, 16),
            child: LayoutBuilder(
              builder: (context, c) {
                final l = ((c.maxWidth - 20) / 3).floorToDouble();
                final n = category.candidates;
                // Trois par ligne, les derniers au milieu.
                return Column(
                  children: [
                    for (var i = 0; i < n.length; i += 3) ...[
                      if (i > 0) const SizedBox(height: 10),
                      IntrinsicHeight(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var j = i; j < i + 3 && j < n.length; j++) ...[
                              if (j > i) const SizedBox(width: 10),
                              SizedBox(width: l, child: _nomme(context, n[j])),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error!.replaceAll("'", '’'),
                textAlign: TextAlign.center,
                style: NuitTexte.texte.copyWith(color: NuitCouleurs.non),
              ),
            ),
          ),
      ],
      bas: [
        NuitBouton.rouge(
          'Valider',
          occupe: saving,
          onTap: picked == null ? null : onValidate,
        ),
        _BoutonArdoiseNuit(_skipLabel, onTap: saving ? null : onSkip),
      ],
    );
  }

  Widget _nomme(BuildContext context, CeremonyCandidate c) {
    final choisi = c.id == picked && !c.isMe;
    final nom = c.isMe ? '${c.name} (toi)' : c.name;
    final style = (choisi ? NuitTexte.texte.enDemi : NuitTexte.texte)
        .copyWith(color: c.isMe ? NuitCouleurs.gris : NuitCouleurs.encre);
    return Semantics(
      button: true,
      selected: choisi,
      enabled: !c.isMe,
      child: NuitAppui(
        rayon: NuitMesures.rayonBulle,
        onTap: c.isMe || saving ? null : () => onPick(c.id),
        child: AnimatedContainer(
          duration: NuitMouvement.dureeDe(
            context,
            const Duration(milliseconds: 200),
          ),
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
          decoration: BoxDecoration(
            color: c.isMe
                ? Colors.transparent
                : choisi
                    ? NuitCouleurs.rouge
                    : NuitTeinte.ardoise.fond,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
          ),
          child: Column(
            children: [
              SizedBox(
                width: 86,
                height: 86,
                child: Opacity(
                  opacity: c.isMe ? .45 : 1,
                  child: _PhotoNuit(
                    c,
                    taille: 86,
                    gardien: category.isGoalkeeperAward,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // Un mot trop large rétrécit, il n'est jamais coupé en deux.
              for (final mot in _lignesNuit(context, nom, style))
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(mot, maxLines: 1, style: style),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le nom d'un nominé, coupé entre les mots quand il ne tient pas.
List<String> _lignesNuit(BuildContext context, String nom, TextStyle style) {
  // Une case : le tiers de la page, moins les marges.
  final page =
      math.min(MediaQuery.sizeOf(context).width, NuitMesures.largeurMax);
  final place = (page - 40) / 3 - 8;
  final p = TextPainter(
    text: TextSpan(text: nom, style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final tient = p.width <= place;
  p.dispose();
  return tient ? [nom] : nom.split(RegExp(r'\s+|(?<=-)'));
}

extension _VotesNuit on _Summary {
  Widget _nuit(BuildContext context, {required bool vote, required int n}) =>
      _CeremonieNuit(
        titre: vote ? 'Tu as voté !' : 'Aucun vote',
        faits: categories.length,
        total: categories.length,
        corps: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _when,
                  style: NuitTexte.texte.copyWith(
                    fontSize: 24,
                    height: 30 / 24,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _turnout(n),
                  style: NuitTexte.texte.enGris.copyWith(height: 23 / 18),
                ),
              ],
            ),
          ),
          NuitBulle(
            titre: 'Tes votes',
            interieur: EdgeInsets.zero,
            child: NuitLignes([
              for (final (i, c) in categories.indexed)
                _ligne(c, c.candidate(choices[c.key]), () => onEdit(i + 1)),
            ]),
          ),
        ],
        bas: [
          NuitBouton.rouge('Terminer', onTap: () => _leave(context)),
        ],
      );

  Widget _ligne(
    CeremonyCategory c,
    CeremonyCandidate? qui,
    VoidCallback change,
  ) =>
      MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: change,
            child: Container(
              constraints: const BoxConstraints(minHeight: 54),
              padding: const EdgeInsets.fromLTRB(14, 8, 9, 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: qui == null
                        ? null
                        : _PhotoNuit(
                            qui,
                            taille: 44,
                            gardien: c.isGoalkeeperAward,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.label, style: NuitTexte.petit.enGris),
                        Text(
                          qui?.name ?? 'Pas de vote',
                          style: NuitTexte.texte,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(
                    NuitIcones.suiv,
                    size: 22,
                    color: NuitCouleurs.gris,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

extension _DevoileNuit on _Reveal {
  Widget _nuit(BuildContext context) {
    final gagnants = result.winners;
    final suite = result.podium.where((e) => e.rank > 1).toList();
    return _CeremonieNuit(
      titre: result.label,
      faits: step,
      total: total,
      centre: true,
      corps: [
        if (!revealed)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onReveal,
            child: Column(
              children: [
                if (result.badge case final b?) ...[
                  _TropheeNuit(b, annee: year, largeur: 170),
                  const SizedBox(height: 18),
                ],
                Text(
                  'Le vainqueur est…',
                  textAlign: TextAlign.center,
                  style:
                      NuitTexte.texte.copyWith(fontSize: 24, height: 30 / 24),
                ),
              ],
            ),
          )
        else if (gagnants.isEmpty)
          const _RienNuit(_noVote)
        else ...[
          _vainqueurs(context, gagnants),
          if (result.iWon && result.badge != null)
            _BadgeWon(category: result.key, badge: result.badge!, year: year),
          if (suite.isNotEmpty)
            NuitBulle(
              interieur: EdgeInsets.zero,
              child: NuitLignes([for (final p in suite) _suivant(context, p)]),
            ),
        ],
      ],
      bas: [
        NuitBouton.rouge(
          revealed ? _minusculesNuit(buttonLabel) : 'Dévoiler',
          onTap: revealed ? onNext : onReveal,
        ),
      ],
    );
  }

  Widget _vainqueurs(BuildContext context, List<CeremonyPodiumEntry> g) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 18),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: NuitMouvement.calme(context) ? 1 : 0, end: 1),
          duration: NuitMouvement.dureeDe(
            context,
            const Duration(milliseconds: 480),
          ),
          curve: NuitMouvement.ressort,
          builder: (context, t, child) => Opacity(
            opacity: t.clamp(0, 1),
            child: Transform.scale(scale: .7 + .3 * t, child: child),
          ),
          child: LayoutBuilder(
            builder: (context, c) {
              // Plus de trois ex æquo : on passe à la ligne.
              final parLigne = math.min(g.length, 3);
              final l = ((c.maxWidth - 4 * (parLigne - 1)) / parLigne)
                  .floorToDouble();
              final photo = math.min(l, g.length == 1 ? 220.0 : 170.0);
              return Wrap(
                spacing: 4,
                runSpacing: 14,
                alignment: WrapAlignment.center,
                children: [
                  for (final w in g)
                    SizedBox(
                      width: l,
                      child: MergeSemantics(
                        child: Column(
                          children: [
                            _PhotoNuit(
                              w.candidate,
                              taille: photo,
                              gardien: _goalkeeper,
                            ),
                            const SizedBox(height: 6),
                            WordSafeText(
                              w.candidate.name,
                              textAlign: TextAlign.center,
                              minScale: .3,
                              style: _nomOrNuit,
                            ),
                            Text(
                              _votesNuit(w.votes),
                              style: NuitTexte.texte.copyWith(height: 24 / 18),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );

  Widget _suivant(BuildContext context, CeremonyPodiumEntry p) =>
      MergeSemantics(
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 14),
                child: Text('${p.rank}', style: NuitTexte.texte.enGris),
              ),
              const SizedBox(width: 12),
              _PhotoNuit(p.candidate, taille: 44, gardien: _goalkeeper),
              const SizedBox(width: 12),
              Expanded(
                child: WordSafeText(
                  p.candidate.name,
                  minScale: .5,
                  style: NuitTexte.texte,
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .3,
                ),
                child: Text(
                  _votesNuit(p.votes),
                  textAlign: TextAlign.right,
                  style: NuitTexte.texte.enGris,
                ),
              ),
            ],
          ),
        ),
      );
}

/// Le badge gagné, juste sous le nom.
class _GagneNuit extends StatelessWidget {
  const _GagneNuit(this.badge, this.annee);

  final CeremonyBadge badge;
  final int annee;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _TropheeNuit(badge, annee: annee, largeur: 88),
            const SizedBox(width: 16),
            Flexible(
              child: Text(
                'Badge obtenu !',
                style: NuitTexte.grand
                    .copyWith(color: orCeremonie, height: 30 / 24),
              ),
            ),
          ],
        ),
      );
}
