import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';

/// Les morceaux du nouveau design propres à l'effectif : chercher un joueur,
/// n'en choisir qu'un, et une erreur de lecture.

/// Chercher dans une liste : la liste se réduit pendant qu'on écrit.
class NuitRecherche extends StatelessWidget {
  const NuitRecherche({
    required this.exemple,
    required this.surChange,
    super.key,
  });

  final String exemple;
  final ValueChanged<String> surChange;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder tour([BorderSide trait = BorderSide.none]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(25),
          borderSide: trait,
          // Rien de plus à côté du texte.
          gapPadding: 0,
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NuitMesures.espace,
        0,
        NuitMesures.espace,
        NuitMesures.espace,
      ),
      child: Semantics(
        label: exemple,
        child: TextField(
          onChanged: surChange,
          style: NuitTexte.texte,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            hintText: exemple,
            fillColor: NuitTeinte.ardoise.fond,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: NuitMesures.marge,
              vertical: 14.5,
            ),
            prefixIcon: const Padding(
              // Flutter laisse encore 4 points avant le texte.
              padding: EdgeInsets.only(left: 13, right: 5),
              child: Icon(NuitIcones.chercher, size: 24),
            ),
            prefixIconConstraints: const BoxConstraints(minHeight: 50),
            border: tour(),
            enabledBorder: tour(),
            focusedBorder:
                tour(const BorderSide(color: Colors.white, width: 3)),
          ),
        ),
      ),
    );
  }
}

/// Un seul choix : le rond à gauche, le nom, une précision dessous.
class NuitRond extends StatelessWidget {
  const NuitRond({
    required this.nom,
    required this.choisi,
    required this.onTap,
    this.dit,
    super.key,
  });

  final String nom;
  final String? dit;
  final bool choisi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          checked: choisi,
          inMutuallyExclusiveGroup: true,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: choisi ? NuitCouleurs.rouge : null,
                      border: choisi
                          ? null
                          : Border.all(color: NuitCouleurs.bord, width: 2),
                    ),
                    child: AnimatedScale(
                      scale: choisi ? 1 : 0,
                      duration: NuitMouvement.dureeDe(context),
                      curve: NuitMouvement.ressort,
                      child: const Icon(
                        NuitIcones.check,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(nom, style: NuitTexte.texte),
                        if (dit != null)
                          Text(dit!, style: NuitTexte.petit.enGris),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Une feuille où toucher un choix l'enregistre. Rend le choix touché, ou rien
/// si la feuille est refermée.
Future<({T valeur})?> nuitChoisis<T>(
  BuildContext context, {
  required String titre,
  required List<({T valeur, String nom, String? dit})> choix,
  required T? valeur,
  String? texte,
}) {
  var pris = valeur;
  var fait = false;
  return nuitFeuille<({T valeur})>(
    context,
    titre: titre,
    texte: texte,
    contenu: (context) => StatefulBuilder(
      builder: (context, redessine) => NuitLignes([
        for (final c in choix)
          NuitRond(
            nom: c.nom,
            dit: c.dit,
            choisi: c.valeur == pris,
            onTap: () async {
              if (fait) return;
              fait = true;
              redessine(() => pris = c.valeur);
              // Le temps de voir le choix se cocher.
              await Future<void>.delayed(
                NuitMouvement.dureeDe(
                  context,
                  const Duration(milliseconds: 220),
                ),
              );
              if (context.mounted) Navigator.pop(context, (valeur: c.valeur));
            },
          ),
      ]),
    ),
    bas: (context) =>
        NuitBouton.noir('Fermer', onTap: () => Navigator.pop(context)),
  );
}

/// Un bouton posé sur le fond de la page, pas dans une bulle.
class NuitBoutonArdoise extends StatelessWidget {
  const NuitBoutonArdoise(this.texte, {required this.onTap, super.key});

  final String texte;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        enabled: onTap != null,
        label: texte,
        child: Opacity(
          opacity: onTap == null ? .42 : 1,
          child: NuitAppui(
            onTap: onTap,
            child: ExcludeSemantics(
              child: Container(
                constraints: const BoxConstraints(minHeight: 50),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 5,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: NuitTeinte.ardoise.fond,
                  borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
                ),
                child: Text(
                  texte,
                  textAlign: TextAlign.center,
                  style: NuitTexte.texte,
                ),
              ),
            ),
          ),
        ),
      );
}

/// Le texte est très agrandi sur un petit écran : les boutons d'une ligne
/// passent dessous, pour qu'aucun nom ne soit coupé en deux.
bool boutonsDessous(BuildContext context) {
  final media = MediaQuery.of(context);
  return media.textScaler.scale(1) > 1.35 && media.size.width < 500;
}

/// Une personne et ses boutons.
class NuitLigneBoutons extends StatelessWidget {
  const NuitLigneBoutons({
    required this.avant,
    required this.nom,
    required this.boutons,
    this.dit,
    super.key,
  });

  final Widget avant;
  final String nom;
  final String? dit;
  final List<Widget> boutons;

  @override
  Widget build(BuildContext context) {
    if (!boutonsDessous(context)) {
      return NuitLigne(
        avant: avant,
        nom: nom,
        dit: dit,
        apres: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: boutons,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NuitLigne(avant: avant, nom: nom, dit: dit),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 12,
            runSpacing: 8,
            children: boutons,
          ),
        ),
      ],
    );
  }
}

/// Un petit bouton noir au bout d'une ligne : un mot, ou une icône.
class NuitBoutonLigne extends StatelessWidget {
  const NuitBoutonLigne(
    this.nom, {
    required this.onTap,
    this.icone,
    this.lecture,
    super.key,
  });

  final String nom;
  final IconData? icone;

  /// Ce que dit le lecteur d'écran : « Retirer Léo », pas seulement
  /// « Retirer ».
  final String? lecture;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        enabled: onTap != null,
        label: lecture ?? nom,
        child: Opacity(
          opacity: onTap == null ? .42 : 1,
          child: NuitAppui(
            onTap: onTap,
            child: ExcludeSemantics(
              child: Container(
                constraints: const BoxConstraints(minHeight: 46, minWidth: 46),
                padding: EdgeInsets.symmetric(
                  horizontal: icone == null ? 15 : 0,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: NuitCouleurs.sol,
                  borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: icone == null
                      ? Text(nom, style: NuitTexte.texte)
                      : Icon(icone, size: 23),
                ),
              ),
            ),
          ),
        ),
      );
}

/// La lecture a échoué : une phrase et un bouton.
class NuitPanne extends StatelessWidget {
  const NuitPanne({required this.texte, required this.surReessaie, super.key});

  final String texte;
  final VoidCallback surReessaie;

  @override
  Widget build(BuildContext context) => NuitSeule(
        ton: NuitTon.clair,
        icone: NuitIcones.sansReseau,
        titre: 'Chargement impossible',
        texte: texte,
        bouton: NuitBouton.noir('Réessayer', onTap: surReessaie),
      );
}

/// La recherche ne trouve personne.
class NuitAucunJoueur extends StatelessWidget {
  const NuitAucunJoueur({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: NuitBulle(
          interieur: const EdgeInsets.all(NuitMesures.marge),
          child: Text('Aucun joueur à ce nom.', style: NuitTexte.texte),
        ),
      );
}

Widget photoEffectif(RosterPlayer p, {double taille = 46}) => PlayerAvatar(
      photoUrl: p.photoUrl,
      name: p.displayName,
      lastName: p.lastName,
      isGoalkeeper: p.isGoalkeeper,
      size: taille,
      fallbackScale: 1,
    );

/// « Gardien · Coach », ou rien.
String? rolesEffectif(RosterPlayer p) {
  final r = [if (p.isGoalkeeper) 'Gardien', if (p.isCoach) 'Coach'];
  return r.isEmpty ? null : r.join(' · ');
}
