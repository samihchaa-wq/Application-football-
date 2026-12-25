part of 'armoire_page.dart';

String _compte(int n) => '$n badge${n > 1 ? 's' : ''}';

class _ArmoireNuit extends ConsumerWidget {
  const _ArmoireNuit({
    required this.armoire,
    required this.portes,
    required this.responsable,
    required this.surPorte,
    required this.surVu,
    required this.relit,
  });

  final AsyncValue<Armoire> armoire;
  final Set<String> portes;
  final bool responsable;
  final void Function(String code, bool porte) surPorte;
  final ValueChanged<ArmoireBadge> surVu;
  final Future<void> Function() relit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = armoire.valueOrNull;
    final vide = a != null &&
        a.validated.isEmpty &&
        a.inProgress.isEmpty &&
        a.locked.isEmpty;
    return NuitPage(
      titre: 'Armoire à badges',
      centre: a == null || vide,
      surTire: relit,
      actions: [
        if (responsable)
          NuitIcone(
            NuitIcones.bouclier,
            nom: 'Gérer les badges',
            onTap: () => context.push('/admin/badges'),
          ),
      ],
      enfants: a == null
          ? [
              armoire.hasError
                  ? NuitSeule(
                      icone: NuitIcones.alerte,
                      titre: 'Collection indisponible',
                      texte: humanizeError(armoire.error!),
                      bouton: NuitBouton.noir(
                        'Réessayer',
                        occupe: armoire.isLoading,
                        onTap: () => relit().ignore(),
                      ),
                    )
                  : const NuitSeule.attend(),
            ]
          : vide
              ? const [
                  NuitSeule(
                    icone: NuitIcones.trophy,
                    titre: 'Ta collection est vide',
                    texte: 'Joue des matchs pour en décrocher.',
                  ),
                ]
              : [
                  for (final (titre, badges) in [
                    ('Débloqués', a.unlocked),
                    ('Ballon d’or', a.ballonDor),
                  ])
                    if (badges.isNotEmpty)
                      NuitBulle(
                        titre: titre,
                        droite: _compte(badges.length),
                        child: GrilleBadgesNuit([
                          for (final b in badges) _gagne(context, b),
                        ]),
                      ),
                  if (a.inProgress.isNotEmpty)
                    NuitBulle(
                      titre: 'En progression',
                      droite: _compte(a.inProgress.length),
                      child: NuitLignes([
                        for (final b in a.inProgress) _EnProgresNuit(b),
                      ]),
                    ),
                  if (a.toDiscover.isNotEmpty)
                    NuitBulle(
                      titre: 'Badges mystères',
                      droite: _compte(a.toDiscover.length),
                      child: GrilleBadgesNuit([
                        for (final b in a.toDiscover) _mystere(context, b),
                      ]),
                    ),
                ],
    );
  }

  void _ouvre(BuildContext context, ArmoireBadge b) {
    final porte = portes.contains(b.def.code);
    if (b.isNew) surVu(b);
    showBadgeDetailSheet(
      context,
      b.def,
      value: b.displayValue,
      stars: b.stars,
      wonYear: b.wonYear,
      isFeatured: porte,
      showLadder: false,
      showHolders: true,
      onToggleFeatured: () => surPorte(b.def.code, !porte),
    );
  }

  Widget _gagne(BuildContext context, ArmoireBadge b) => TuileBadgeNuit.gagne(
        b,
        porte: portes.contains(b.def.code),
        onTap: () => _ouvre(context, b),
      );

  Widget _mystere(BuildContext context, ArmoireBadge b) {
    if (b.state != BadgeState.locked) {
      return TuileBadgeNuit(
        nom: b.def.name,
        embleme: EmblemeNuit(
          b.def,
          largeur: 84,
          valeur: b.displayValue,
          annee: b.wonYear,
          etoiles: b.stars,
        ),
        onTap: () => _ouvre(context, b),
      );
    }
    // Personne ne l'a gagné : son nom reste un mystère.
    if (!b.knownToClub) return const TuileBadgeNuit.mystere();
    return TuileBadgeNuit(
      nom: b.def.name,
      embleme: EmblemeNuit(
        b.def,
        largeur: 84,
        valeur: b.def.threshold,
        cadenas: true,
      ),
      onTap: () => showBadgeDetailSheet(
        context,
        b.def,
        owned: false,
        showLadder: false,
        showHolders: true,
      ),
    );
  }
}

/// Un badge en cours : ce qu'il faut faire, et où on en est.
class _EnProgresNuit extends StatelessWidget {
  const _EnProgresNuit(this.b);

  final ArmoireBadge b;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: () =>
                showBadgeDetailSheet(context, b.def, wonYear: b.wonYear),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 9, 12),
              child: Row(
                children: [
                  EmblemeNuit(
                    b.def,
                    largeur: 58,
                    valeur: b.displayValue,
                    annee: b.wonYear,
                    etoiles: b.stars,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.def.name, style: NuitTexte.texte.enDemi),
                        if (b.def.description.isNotEmpty)
                          Text(
                            b.def.description,
                            style: NuitTexte.petit.enGris,
                          ),
                        if (b.target != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              children: [
                                Expanded(child: _jauge(context)),
                                const SizedBox(width: 10),
                                Text(
                                  '${b.current} sur ${b.target}',
                                  style: NuitTexte.petit,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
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

  Widget _jauge(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Container(
          height: 8,
          color: NuitCouleurs.sol,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: b.progress ?? 0,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: orNuit,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      );
}
