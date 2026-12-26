part of 'season_wrapped_page.dart';

/// Rien à montrer pour l'instant : on attend, pas encore de bilan, une panne.
class _SeulNuit extends StatelessWidget {
  const _SeulNuit({required this.titre, this.icone, this.texte});

  final String titre;
  final IconData? icone;
  final String? texte;

  @override
  Widget build(BuildContext context) => NuitPage(
        titre: 'Mon année',
        retour: false,
        centre: true,
        actions: [
          NuitIcone(
            NuitIcones.rcFermer,
            nom: 'Fermer',
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ],
        enfants: [
          Semantics(
            liveRegion: true,
            child: NuitBulle(
              interieur:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
              child: Column(
                children: [
                  if (icone == null)
                    const NuitAttend(taille: 27)
                  else
                    Icon(icone, size: 30),
                  const SizedBox(height: 10),
                  Text(
                    titre,
                    textAlign: TextAlign.center,
                    style: NuitTexte.texte,
                  ),
                  if (texte != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      texte!,
                      textAlign: TextAlign.center,
                      style: NuitTexte.texte.enGris,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
}

extension _RecapNuit on _WrappedStoryState {
  Widget _nuit(
      BuildContext context, List<Widget> ecrans, VoidCallback partage) {
    final plan = wrappedSlidePlan(widget.wrapped, ClubRules.wrappedStatsMask);
    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedContainer(
            duration: NuitMouvement.dureeDe(
              context,
              const Duration(milliseconds: 320),
            ),
            color: couleurRecapNuit(_index, plan.length),
            child: _PhoneFrame(
              fond: Colors.transparent,
              child: SceneNuit(
                titre: wrappedSlideTitle(plan[_index], widget.wrapped)
                    .replaceAll(' · ', ', '),
                faits: _index + 1,
                total: plan.length,
                actions: [
                  if (ClubRules.wrappedMusicEnabled)
                    NuitIcone(
                      key: const ValueKey('wrapped-mute-button'),
                      _muted ? NuitIcones.rcMuet : NuitIcones.rcSon,
                      nom: _muted ? 'Remettre la musique' : 'Couper la musique',
                      onTap: _toggleMute,
                    ),
                ],
                surFerme: () => Navigator.of(context).maybePop(),
                sous: widget.preview ? const _ApercuNuit() : null,
                corps: Stack(
                  children: [
                    Positioned.fill(
                      child: _withGestures(_passage(context, ecrans)),
                    ),
                    Positioned.fill(child: _buildSemanticsLayer()),
                  ],
                ),
                bas: [
                  if (_isLastSlide)
                    NuitBouton.rouge(
                      'Partager mon année',
                      icone: NuitIcones.rcPartage,
                      occupe: _isSharing,
                      onTap: partage,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (_sheetBeingCaptured != null) _horsEcran(),
      ],
    );
  }
}

/// Des chiffres d'exemple ne doivent jamais passer pour un vrai bilan.
class _ApercuNuit extends StatelessWidget {
  const _ApercuNuit();

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          key: const ValueKey('wrapped-preview-badge'),
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: NuitCouleurs.sol,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            'Aperçu, chiffres d’exemple',
            style: NuitTexte.petit.copyWith(color: Colors.white),
          ),
        ),
      );
}
