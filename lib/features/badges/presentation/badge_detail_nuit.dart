part of 'badge_detail_sheet.dart';

/// La feuille d'un badge : lui, ce qu'il demande et qui l'a ; ou tous les
/// paliers de sa famille.
class _FeuilleBadgeNuit extends StatelessWidget {
  const _FeuilleBadgeNuit({
    required this.feuille,
    required this.badge,
    required this.paliers,
  });

  final BadgeDetailSheet feuille;
  final BadgeDef badge;

  /// Vide : le badge seul.
  final List<BadgeDef> paliers;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (paliers.isEmpty)
            _tete()
          else ...[
            Semantics(
              header: true,
              namesRoute: true,
              child: Text(badgeCompteNuit(badge), style: NuitTexte.grand),
            ),
            const SizedBox(height: 12),
            NuitLignesFeuille([for (final p in paliers) _palier(p)]),
          ],
          if (feuille.showHolders) ...[
            const SizedBox(height: 16),
            _ObtenuParNuit(badge.code),
          ],
          const SizedBox(height: 20),
          _bas(context),
        ],
      );

  Widget _tete() => Row(
        children: [
          EmblemeNuit(
            badge,
            largeur: 112,
            valeur: feuille.value ?? badge.threshold,
            annee: feuille.wonYear,
            etoiles: feuille.stars,
            cadenas: !feuille.owned,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  namesRoute: true,
                  child: WordSafeText(badge.name, style: NuitTexte.grand),
                ),
                if (badge.description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(badge.description, style: NuitTexte.texte.enGris),
                ],
              ],
            ),
          ),
        ],
      );

  Widget _palier(BadgeDef p) => MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              EmblemeNuit(p, largeur: 58, valeur: p.threshold),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: NuitTexte.texte.enDemi.copyWith(
                        color: p.code == badge.code ? orNuit : null,
                      ),
                    ),
                    if (p.description.isNotEmpty)
                      Text(p.description, style: NuitTexte.petit.enGris),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _bas(BuildContext context) {
    final ferme = NuitBouton.noir(
      'Fermer',
      onTap: () => Navigator.of(context).pop(),
    );
    final porte = feuille.onToggleFeatured;
    if (porte == null) return ferme;
    void choisit() {
      Navigator.of(context).pop();
      porte();
    }

    return NuitDuo(
      ferme,
      feuille.isFeatured
          ? NuitBouton.noir('Ne plus arborer', onTap: choisit)
          : NuitBouton.rouge('Arborer ce badge', onTap: choisit),
    );
  }
}

class _ObtenuParNuit extends ConsumerWidget {
  const _ObtenuParNuit(this.code);

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lecture = ref.watch(badgeHoldersProvider);
    if (lecture.hasError && !lecture.hasValue) {
      return Text(
        'Impossible de charger les joueurs qui l’ont obtenu.',
        style: NuitTexte.texte.enGris,
      );
    }
    if (!lecture.hasValue) return const Center(child: NuitAttend());
    final l = lecture.requireValue[code] ?? const <BadgeHolder>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.isEmpty
              ? 'Personne ne l’a encore obtenu'
              : 'Obtenu par ${l.length} joueur${l.length > 1 ? 's' : ''}',
          style: NuitTexte.texte.enGris,
        ),
        if (l.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              for (final h in l)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PhotoMembre(profil: h.profileId, nom: h.name, taille: 32),
                    const SizedBox(width: 8),
                    Flexible(child: Text(h.name, style: NuitTexte.texte)),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }
}
