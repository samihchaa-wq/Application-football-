import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/features/legal/data/offer_terms_provider.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/security/password_policy.dart';

/// Même offre que celle des conditions d’abonnement.
class AuthOffreClub extends ConsumerWidget {
  const AuthOffreClub({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offre = ref.watch(offerTermsProvider).valueOrNull;
    if (offre == null) return const SizedBox.shrink();
    final prix = offre.apply('{prix} par an pour tout le club.');
    final jours = offre.trialDays;
    final essai = jours == 1 ? '1 jour gratuit' : '$jours jours gratuits';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        jours > 0 ? '$essai, puis $prix' : prix,
        style: NuitTexte.texte,
      ),
    );
  }
}

/// Le logo, seul. Sans [hauteur], il prend la place libre.
class AuthLogo extends StatelessWidget {
  const AuthLogo({this.hauteur, super.key});

  final double? hauteur;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        label: ClubIdentity.appName,
        child: Image.asset(
          'assets/images/petit_filet_logo.webp',
          height: hauteur,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
        ),
      );
}

/// Une page sans titre : le logo prend la place libre, les bulles sont sous le
/// pouce.
class AuthAccueil extends StatelessWidget {
  const AuthAccueil({required this.enfants, this.phrase, super.key});

  final String? phrase;
  final List<Widget> enfants;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: NuitCouleurs.sol,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: c.maxHeight,
                    maxWidth: 560,
                  ),
                  child: AutofillGroup(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Le logo se place au milieu de ce qui reste.
                        const SizedBox.shrink(),
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: c.maxHeight < 640 ? 6 : 22,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AuthLogo(
                                hauteur: c.maxHeight < 640
                                    ? (c.maxHeight * .12).clamp(36.0, 76.0)
                                    : (c.maxHeight * .28).clamp(110.0, 230.0),
                              ),
                              if (phrase != null) ...[
                                const SizedBox(height: 14),
                                Text(
                                  phrase!,
                                  textAlign: TextAlign.center,
                                  style: NuitTexte.texte.enGris,
                                ),
                              ],
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: enfants,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// « Étape 2 sur 4 » et ses traits, au-dessus de la page.
class AuthEtapes extends StatelessWidget {
  const AuthEtapes(this.etape, this.total, {super.key});

  final int etape;
  final int total;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
          NuitMesures.espace + NuitMesures.marge,
          2,
          NuitMesures.espace + NuitMesures.marge,
          16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                'Étape $etape sur $total',
                style: NuitTexte.petit.enGris,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 1; i <= total; i++) ...[
                  if (i > 1) const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      height: 4,
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: NuitTeinte.ardoise.bandeau,
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: AnimatedFractionallySizedBox(
                        widthFactor: i <= etape ? 1 : 0,
                        heightFactor: 1,
                        duration: NuitMouvement.dureeDe(context),
                        curve: NuitMouvement.doux,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
}

/// L'étape suivante arrive de la droite, la précédente de la gauche.
class AuthGlisse extends StatelessWidget {
  const AuthGlisse({
    required this.etape,
    required this.avance,
    required this.enfants,
    super.key,
  });

  final int etape;
  final bool avance;
  final List<Widget> enfants;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(etape),
        tween: Tween(begin: etape == 1 && avance ? 0 : 1, end: 0),
        duration: NuitMouvement.dureeDe(context),
        curve: NuitMouvement.doux,
        builder: (_, v, enfant) => Opacity(
          opacity: (1 - v).clamp(0, 1),
          child: Transform.translate(
            offset: Offset((avance ? 40 : -40) * v, 0),
            child: enfant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: enfants,
        ),
      );
}

/// Un lien souligné, dans une page.
class AuthLien extends StatelessWidget {
  const AuthLien(this.texte, {required this.onTap, super.key});

  final String texte;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        link: true,
        enabled: onTap != null,
        child: NuitAppui(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    texte,
                    style: NuitTexte.texte.copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: NuitCouleurs.encre,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Sous un choix, ce qui manque.
class AuthFaute extends StatelessWidget {
  const AuthFaute(this.texte, {super.key});

  final String texte;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 6),
        child: Semantics(
          liveRegion: true,
          child: Text(
            texte,
            style: NuitTexte.petit.copyWith(color: NuitCouleurs.non),
          ),
        ),
      );
}

/// Un nouveau mot de passe : ses règles se cochent pendant qu'on écrit.
class AuthSecret extends StatelessWidget {
  const AuthSecret({
    required this.nom,
    required this.nomEncore,
    required this.secret,
    required this.encore,
    required this.surEnvoi,
    this.erreur,
    this.erreurEncore,
    this.surChange,
    super.key,
  });

  final String nom;
  final String nomEncore;
  final TextEditingController secret;
  final TextEditingController encore;
  final String? erreur;
  final String? erreurEncore;
  final VoidCallback? surChange;
  final VoidCallback surEnvoi;

  static final _regles = <(String, bool Function(String))>[
    (
      '${PasswordPolicy.minLength} caractères minimum',
      (v) => v.length >= PasswordPolicy.minLength,
    ),
    ('Une majuscule (A à Z)', (v) => v.contains(RegExp('[A-Z]'))),
    ('Un chiffre', (v) => v.contains(RegExp('[0-9]'))),
    ('Une minuscule (a à z)', (v) => v.contains(RegExp('[a-z]'))),
  ];

  @override
  Widget build(BuildContext context) => AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NuitMotDePasse(
              nom: nom,
              controleur: secret,
              neuf: true,
              erreur: erreur,
              surChange: (_) => surChange?.call(),
            ),
            const SizedBox(height: 11),
            ValueListenableBuilder(
              valueListenable: secret,
              builder: (context, v, _) => LayoutBuilder(
                builder: (context, c) {
                  final deux =
                      c.maxWidth / MediaQuery.textScalerOf(context).scale(1) >=
                          300;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      for (final (texte, ok) in _regles)
                        SizedBox(
                          width: deux ? (c.maxWidth - 10) / 2 : c.maxWidth,
                          child: _Regle(texte, ok(v.text)),
                        ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
            // Pas « newPassword » : Safari confondrait les deux champs.
            NuitMotDePasse(
              nom: nomEncore,
              controleur: encore,
              neuf: true,
              sansRemplissage: true,
              erreur: erreurEncore,
              action: TextInputAction.done,
              surChange: (_) => surChange?.call(),
              surEnvoi: (_) => surEnvoi(),
            ),
          ],
        ),
      );
}

class _Regle extends StatelessWidget {
  const _Regle(this.texte, this.ok);

  final String texte;
  final bool ok;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: ok ? '$texte, c’est bon' : '$texte, à faire',
        excludeSemantics: true,
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: ok ? NuitCouleurs.oui : null,
                shape: BoxShape.circle,
                border: Border.all(
                  color: ok ? NuitCouleurs.oui : NuitCouleurs.bord,
                  width: 2,
                ),
              ),
              child: AnimatedScale(
                scale: ok ? 1 : 0,
                duration: NuitMouvement.dureeDe(context),
                curve: NuitMouvement.ressort,
                child: const Icon(
                  NuitIcones.check,
                  size: 14,
                  color: NuitCouleurs.sol,
                ),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                texte,
                style: ok ? NuitTexte.petit : NuitTexte.petit.enGris,
              ),
            ),
          ],
        ),
      );
}
