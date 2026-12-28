import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/support_contact.dart';
import 'package:petit_filet/features/admin/presentation/card_payment_button.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/sign_out_confirmation.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Affiché à la place de l'appli quand l'éditeur a suspendu le club (par
/// exemple abonnement non réglé). Les données du club ne sont pas effacées.
class ClubSuspendedPage extends ConsumerWidget {
  const ClubSuspendedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isAdmin = ref.watch(isRealAdminProvider);
    // Accès fermé par l'éditeur pour une autre raison : ne pas proposer de
    // payer, cela ne rouvrirait pas le club.
    final unpaid = ref.watch(myClubAccessProvider).valueOrNull?.unpaid ?? true;
    final paie = isAdmin && unpaid;
    return NuitPage(
      titre: 'Accès suspendu',
      retour: false,
      centre: true,
      enfants: [
        NuitSeule(
          key: const Key('club-suspended-title'),
          icone: NuitIcones.cadenas,
          titre: 'L’accès de ton club est suspendu',
          texte: unpaid
              ? 'Les données du club sont conservées. L’accès revient dès '
                  'que l’abonnement est réglé.'
              : 'L’équipe Petit Filet a fermé l’accès. Les données du club '
                  'sont conservées.',
          bouton: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (paie) ...[
                const CardPaymentButton(),
                const SizedBox(height: 10),
              ],
              NuitBouton.noir(
                paie ? 'J’ai payé : actualiser' : 'Actualiser',
                key: const Key('club-suspended-refresh'),
                onTap: () => ref.invalidate(myClubAccessProvider),
              ),
            ],
          ),
        ),
        NuitBulle(
          interieur: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Column(
            children: [
              NuitEquilibre(
                child: Text(
                  sansCoupe(!unpaid
                      ? 'Écris-nous pour en savoir plus.'
                      : isAdmin
                          ? 'Tu préfères un virement ou un chèque ? '
                              'Écris-nous : l’accès revient dès le paiement '
                              'noté.'
                          : 'Administrateur du club : écris-nous pour régler '
                              'l’abonnement, l’accès revient dès le paiement '
                              'noté.'),
                  textAlign: TextAlign.center,
                  style: NuitTexte.texte.enGris,
                ),
              ),
              const SizedBox(height: 6),
              SupportContact(
                subject: unpaid
                    ? 'Club suspendu : régler l’abonnement'
                    : 'Club suspendu',
                center: true,
              ),
            ],
          ),
        ),
        NuitBulle(
          interieur: const EdgeInsets.all(10),
          child: NuitBouton.noir(
            'Se déconnecter',
            key: const Key('club-suspended-sign-out'),
            icone: NuitIcones.sortie,
            onTap: () => confirmAndSignOut(context, ref),
          ),
        ),
      ],
    );
  }
}
