import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/auth/presentation/auth_nuit.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Déclaration d'âge et acceptation des CGU, obligatoires pour s'inscrire.
class ConsentFields extends StatelessWidget {
  const ConsentFields({
    super.key,
    required this.ageConfirmation,
    required this.acceptedTerms,
    required this.enabled,
    required this.onAgeChanged,
    required this.onTermsChanged,
    this.showClubContract = false,
    this.acceptedClubContract = false,
    this.onClubContractChanged,
    this.manqueAge,
    this.manqueAccord,
    this.manqueContrat,
  });

  /// Sous chaque choix, ce qui manque (nouveau design).
  final String? manqueAge;
  final String? manqueAccord;
  final String? manqueContrat;

  final AgeConfirmation? ageConfirmation;
  final bool acceptedTerms;
  final bool enabled;
  final ValueChanged<AgeConfirmation?> onAgeChanged;
  final ValueChanged<bool> onTermsChanged;

  /// Création d'un club : la personne engage le club (contrat d'abonnement
  /// et accord sur le traitement des données des membres).
  final bool showClubContract;
  final bool acceptedClubContract;
  final ValueChanged<bool>? onClubContractChanged;

  @override
  Widget build(BuildContext context) {
    return _nuit(context);
  }

  /// Une bulle par sujet : l'âge, l'accord, et le club si on le crée.
  Widget _nuit(BuildContext context) {
    AuthLien lire(String texte, String ou) =>
        AuthLien(texte, onTap: () => context.push('/legal/$ou'));
    Widget age(Key key, String texte, AgeConfirmation valeur) => NuitCoche(
          key: key,
          texte: texte,
          ronde: true,
          valeur: ageConfirmation == valeur,
          onChange: enabled ? (_) => onAgeChanged(valeur) : null,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NuitBulle(
          titre: 'Ton âge',
          interieur: NuitBulle.dans,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              age(
                const Key('register-age-15-or-more'),
                'J’ai 15 ans ou plus',
                AgeConfirmation.fifteenOrMore,
              ),
              age(
                const Key('register-age-parental-consent'),
                'J’ai 13 ou 14 ans. J’atteste que mon parent (ou tuteur '
                'légal) m’autorise à utiliser l’appli et a lu les conditions',
                AgeConfirmation.parentalConsent,
              ),
              if (manqueAge != null) AuthFaute(manqueAge!),
              Text(
                'L’appli est interdite aux moins de 13 ans.',
                style: NuitTexte.texte.enGris,
              ),
            ],
          ),
        ),
        NuitBulle(
          titre: 'Les conditions',
          interieur: NuitBulle.dans,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NuitCoche(
                key: const Key('register-accept-terms'),
                texte: 'J’accepte les conditions d’utilisation et la politique '
                    'de confidentialité',
                valeur: acceptedTerms,
                onChange: enabled ? onTermsChanged : null,
              ),
              if (manqueAccord != null) AuthFaute(manqueAccord!),
              const SizedBox(height: 2),
              lire('Lire les conditions', 'cgu'),
              lire('Lire la politique de confidentialité', 'confidentialite'),
            ],
          ),
        ),
        if (showClubContract)
          NuitBulle(
            titre: 'Au nom du club',
            interieur: NuitBulle.dans,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NuitCoche(
                  key: const Key('register-accept-club-contract'),
                  texte: 'J’agis au nom du club, j’ai le pouvoir de '
                      'l’engager, et j’accepte pour lui les conditions '
                      'd’abonnement et l’accord sur les données des membres',
                  valeur: acceptedClubContract,
                  onChange: enabled ? onClubContractChanged : null,
                ),
                if (manqueContrat != null) AuthFaute(manqueContrat!),
                const SizedBox(height: 2),
                lire('Lire les conditions d’abonnement', 'cgv'),
                lire('Lire l’accord sur les données', 'donnees-club'),
              ],
            ),
          ),
      ],
    );
  }
}
