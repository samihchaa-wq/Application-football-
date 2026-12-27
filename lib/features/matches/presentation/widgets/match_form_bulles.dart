import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/matches/domain/championship_round.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/jersey_option_tile.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';

/// Les bulles communes à « Nouvel événement » et à « Modifier », dans le
/// nouveau design : les deux écrans ne peuvent pas diverger.

/// « Quitter sans enregistrer ? »
Future<bool> nuitQuitte(BuildContext context) => nuitQuestion(
      context,
      titre: 'Quitter sans enregistrer\u00A0?',
      texte: 'Ce que tu as rempli sera perdu.',
      non: 'Rester',
      oui: 'Quitter',
    );

/// Deux boutons noirs, dont un choisi en rouge.
class NuitTuiles<T> extends StatelessWidget {
  const NuitTuiles({
    required this.choix,
    required this.valeur,
    required this.onChange,
    this.colonnes = 2,
    this.haut = 0,
    super.key,
  });

  final List<(T, String)> choix;
  final T? valeur;
  final ValueChanged<T>? onChange;
  final int colonnes;
  final double haut;

  @override
  Widget build(BuildContext context) => NuitGrille(
        colonnes: colonnes,
        dehors: EdgeInsets.fromLTRB(10, haut, 10, 10),
        [
          for (final (v, texte) in choix)
            NuitTuile(
              texte: texte,
              choisi: v == valeur,
              onTap: onChange == null ? null : () => onChange!(v),
            ),
        ],
      );
}

class NuitBulleType<T> extends StatelessWidget {
  const NuitBulleType({
    required this.choix,
    required this.valeur,
    required this.onChange,
    super.key,
  });

  final List<(T, String)> choix;
  final T valeur;
  final ValueChanged<T>? onChange;

  @override
  Widget build(BuildContext context) => NuitBulle(
        titre: 'Type',
        child: NuitTuiles<T>(
          haut: 10,
          choix: choix,
          valeur: valeur,
          onChange: onChange,
        ),
      );
}

/// L'adversaire, le lieu, le maillot.
class NuitBulleMatch extends StatelessWidget {
  const NuitBulleMatch({
    required this.adversaire,
    required this.aAdversaire,
    required this.onAdversaire,
    required this.domicile,
    required this.onDomicile,
    required this.maillot,
    required this.onMaillot,
    super.key,
  });

  final String adversaire;
  final bool Function() aAdversaire;
  final VoidCallback? onAdversaire;
  final bool domicile;
  final ValueChanged<bool>? onDomicile;
  final JerseyOption? maillot;
  final ValueChanged<JerseyOption?>? onMaillot;

  @override
  Widget build(BuildContext context) => NuitBulle(
        titre: 'Match',
        teinte: NuitTeinte.marine,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: FormField<String>(
                validator: (_) =>
                    aAdversaire() ? null : 'Choisis l’adversaire.',
                builder: (champ) => NuitChoix(
                  nom: 'Adversaire',
                  valeur: adversaire,
                  erreur: champ.errorText,
                  onTap: onAdversaire,
                ),
              ),
            ),
            NuitTuiles<bool>(
              choix: const [(true, 'Domicile'), (false, 'Extérieur')],
              valeur: domicile,
              onChange: onDomicile,
            ),
            const NuitSousTitre('Maillot'),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child:
                  JerseyOptionPicker(selected: maillot, onChanged: onMaillot),
            ),
          ],
        ),
      );
}

/// La date et l'heure, puis ce qui s'y ajoute.
class NuitBulleQuand extends StatelessWidget {
  const NuitBulleQuand({
    required this.debut,
    required this.onDate,
    required this.onHeure,
    this.teinte = NuitTeinte.marine,
    this.suite = const [],
    super.key,
  });

  final DateTime debut;
  final VoidCallback? onDate;
  final VoidCallback? onHeure;
  final NuitTeinte teinte;
  final List<Widget> suite;

  @override
  Widget build(BuildContext context) => NuitBulle(
        titre: 'Quand',
        teinte: teinte,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NuitGrille(
              larges: true,
              dehors: const EdgeInsets.all(10),
              [
                NuitChoix(
                  nom: 'Date',
                  valeur: nuitMajuscule(nuitJourSemaine(debut)),
                  icone: NuitIcones.calendarMonth,
                  onTap: onDate,
                ),
                NuitChoix(
                  nom: 'Heure${ClubTime.suffix}',
                  valeur: nuitHeure(debut),
                  icone: NuitIcones.horaire,
                  onTap: onHeure,
                ),
              ],
            ),
            ...suite,
          ],
        ),
      );
}

/// La journée de championnat, avec moins et plus.
class NuitJournee extends StatelessWidget {
  const NuitJournee({
    required this.journee,
    required this.prises,
    required this.onChange,
    super.key,
  });

  final int? journee;
  final List<int?> prises;
  final ValueChanged<int>? onChange;

  @override
  Widget build(BuildContext context) => NuitLigneCompteur(
        nom: 'Journée de championnat',
        dit: journee != null &&
                championshipRoundIsAlreadyUsed(
                  round: journee!,
                  roundsOfSeason: prises,
                )
            ? 'Déjà utilisée cette saison'
            : null,
        compteur: NuitCompteur(
          nom: 'Journée de championnat',
          valeur: journee,
          vide: suggestedChampionshipRound(prises),
          min: 1,
          max: maxChampionshipRound,
          onChange: onChange,
        ),
      );
}

/// Choisir l'adversaire dans la liste, ou l'ajouter. Rend son identifiant.
Future<String?> nuitAdversaire(
  BuildContext context,
  WidgetRef ref,
  List<Map<String, dynamic>> equipes,
) async {
  String? ajoute;
  final id = await nuitListe<String>(
    context,
    titre: 'Contre qui\u00A0?',
    vide: 'Aucune équipe trouvée.',
    choix: [
      for (final e in equipes) NuitChoixListe('${e['id']}', '${e['name']}'),
    ],
    ajoute: (context, saisi) async {
      final r = await ref
          .read(matchesControllerProvider.notifier)
          .createOpponent(saisi);
      if (r.id != null) {
        ajoute = saisi;
      } else if (context.mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => NuitBoite(
            titre: 'Équipe non ajoutée',
            texte: r.error,
            bas: NuitBouton.noir(
              'Fermer',
              onTap: () => Navigator.pop(context),
            ),
          ),
        );
      }
      return r.id;
    },
  );
  if (id != null && ajoute != null && context.mounted) {
    nuitMot(context, '$ajoute ajouté.');
  }
  return id;
}
