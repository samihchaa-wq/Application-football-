import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/domain/club_start_progress.dart';

/// « Bien démarrer », sous la pelouse de l'accueil : les étapes seules, sans
/// leurs précisions. Une fois le premier match ajouté, il se fait petit : il ne
/// montre plus que ce qui reste.
class GuideAccueilNuit extends StatelessWidget {
  const GuideAccueilNuit({
    required this.ou,
    required this.surCreeMatch,
    required this.surMasque,
    super.key,
  });

  final ClubStartProgress ou;
  final VoidCallback surCreeMatch;
  final VoidCallback surMasque;

  @override
  Widget build(BuildContext context) {
    final etapes = [
      (
        'identity',
        'Logo et couleurs du club',
        ou.identityDone,
        '/admin/club/maillots',
      ),
      ('season', 'Créer la saison', ou.seasonDone, '/admin/season'),
      ('match', 'Ajouter le prochain match', ou.matchDone, null),
      ('players', 'Inviter les joueurs', ou.playersDone, '/admin'),
    ];
    final ici = etapes.where((e) => !e.$3).firstOrNull?.$1;
    void ouvre(String? page) {
      if (page != null) {
        context.push(page);
      } else if (ou.seasonDone) {
        surCreeMatch();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Possible une fois la saison créée.')),
        );
      }
    }

    final court = ou.matchDone;
    final lignes = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (cle, nom, faite, page) in etapes)
          if (!court || !faite)
            _Etape(
              key: Key('club-start-step-$cle'),
              nom: nom,
              faite: faite,
              ici: cle == ici,
              surTouche: () => ouvre(page),
            ),
      ],
    );
    final masque = NuitAppui(
      key: const Key('club-start-guide-hide'),
      onTap: surMasque,
      child: Semantics(
        button: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: Text('Masquer le guide', style: NuitTexte.texte.enGris),
          ),
        ),
      ),
    );
    final titre = court
        ? NuitTexte.texte
        : NuitTexte.grand.copyWith(
            height: 27 / 24,
            fontWeight: FontWeight.w400,
          );
    return NuitBulle(
      key: const Key('club-start-guide'),
      dehors: const EdgeInsets.only(bottom: NuitMesures.espace),
      interieur: EdgeInsets.fromLTRB(
        NuitMesures.marge,
        court ? 12 : 14,
        NuitMesures.marge,
        4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text('Bien démarrer', style: titre.enDemi),
                ),
              ),
              Text('${ou.doneCount}/4', style: titre),
            ],
          ),
          if (court)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [lignes, masque],
            )
          else ...[
            Text(
              'Quatre étapes pour lancer ton club, dans cet ordre.',
              style: NuitTexte.texte.enGris,
            ),
            const SizedBox(height: 6),
            lignes,
            Align(alignment: Alignment.centerRight, child: masque),
          ],
        ],
      ),
    );
  }
}

/// Une étape : son rond se remplit et se coche quand elle est faite. Rouge :
/// c'est la prochaine.
class _Etape extends StatelessWidget {
  const _Etape({
    required this.nom,
    required this.faite,
    required this.ici,
    required this.surTouche,
    super.key,
  });

  final String nom;
  final bool faite;
  final bool ici;
  final VoidCallback surTouche;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          button: !faite,
          label: faite ? 'Fait' : null,
          child: NuitAppui(
            onTap: faite ? null : surTouche,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              color: Colors.transparent,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: faite ? NuitCouleurs.gagne : null,
                      border: faite
                          ? null
                          : Border.all(
                              color:
                                  ici ? NuitCouleurs.perdu : NuitCouleurs.bord,
                              width: ici ? 3 : 2,
                            ),
                    ),
                    child: AnimatedScale(
                      scale: faite ? 1 : 0,
                      duration: NuitMouvement.dureeDe(
                        context,
                        const Duration(milliseconds: 500),
                      ),
                      curve: NuitMouvement.ressort,
                      child: const Icon(
                        NuitIcones.check,
                        size: 18,
                        color: NuitCouleurs.sol,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Flexible(
                    child: Text(
                      nom,
                      style: faite ? NuitTexte.texte.enGris : NuitTexte.texte,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
