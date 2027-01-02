# Paiement par carte (Stripe)

## Fonctionnement

1. L'admin du club appuie sur « Payer par carte » (écran Abonnement, ou écran
   « club suspendu »).
2. La fonction `stripe-checkout` appelle `admin_prepare_card_payment()` avec le
   jeton de l'admin : la base calcule et fige le montant (le tarif du club).
3. Stripe Checkout encaisse ce montant exact. La base fixe la durée à
   32 minutes après la préparation et réutilise la même référence pendant
   ce délai. Un changement de tarif attend la fin de la page en cours.
   Un club déjà réglé pour plus de 30 jours ne peut pas payer une deuxième
   fois (écran resté ouvert chez un autre administrateur) : le serveur refuse.
4. Stripe appelle `stripe-webhook` (signature vérifiée), qui appelle
   `stripe_record_card_payment()` : même effet qu'un paiement noté à la main
   (année ouverte, club rouvert, facture). Idempotent.
5. Le retour transporte la référence interne de la demande. L’application
   confirme la réception quand la dernière opération enregistrée pour ce
   club correspond. Elle permet d’actualiser pendant l’attente.

Il n'y a plus de parrainage ni d'année offerte (retiré le 13/12/2026) : un seul
prix, celui du club (79 € par an par défaut).

Depuis la fiche du club, « Rembourser » appelle `stripe-refund`. Le serveur
et le gestionnaire attendent un statut Stripe `succeeded`. Un remboursement
en attente ou nécessitant une action ne crée aucun avoir et ne doit pas être
relancé. Vérifier son état dans Stripe. Les événements `refund.created` et
`refund.updated` prennent le relais en cas de confirmation différée ou de
remboursement depuis le tableau de bord Stripe. La base déduplique par
identifiant de remboursement. Un remboursement confirmé émet l’avoir dès
que la facture existe. Le remboursement intégral d’un paiement retire
l’année correspondante, même si un autre paiement ou une période offerte la
suit ; une année déjà finie ne change plus l’échéance en cours.

Activer aussi `refund.failed` pour voir les échecs tardifs dans le journal.
Rapprocher tout échec avec la fiche Stripe, l’avoir et l’échéance du club.
Un échec reçu après un succès déjà comptabilisé exige une vérification
humaine. Aucun avoir historique n’est annulé automatiquement.

Contestations : l'événement `charge.dispute.*` crée une alerte dans
« À faire ». La réponse se fait dans le tableau de bord Stripe ; l'éditeur
marque ensuite l'alerte comme traitée. Une contestation qui évolue redevient
à traiter.

Frais et reçu : après chaque paiement, le webhook lit les frais Stripe et le
lien du reçu (visibles dans la Caisse et la fiche club).

## Mise en service (une fois)

1. Migration `20261130000000_paiement_carte_stripe.sql` : appliquée par la
   publication automatique.
2. Déployer les fonctions `stripe-checkout`, `stripe-webhook` et
   `stripe-refund`.
3. Secrets des fonctions Supabase :
   - `STRIPE_SECRET_KEY` : clé secrète Stripe (`sk_live_…` en production, `sk_test_…` uniquement sur la pile locale) ;
   - `STRIPE_WEBHOOK_SECRET` : secret du point de terminaison (`whsec_…`).
   `PUBLIC_APP_URL` existe déjà.
4. Stripe › Développeurs › Webhooks › Ajouter un point de terminaison :
   - URL : `https://jvxkhgdopslctpcjrhzw.supabase.co/functions/v1/stripe-webhook`
   - événements : `checkout.session.completed`,
     `checkout.session.async_payment_succeeded`,
     `checkout.session.async_payment_failed`, `refund.created`,
     `refund.updated`, `refund.failed`, `charge.dispute.created`, `charge.dispute.updated`,
     `charge.dispute.closed`.
5. Comparer les neuf événements ci-dessus à la liste réellement activée sur
   la destination commerciale, notamment `refund.failed` et
   `checkout.session.async_payment_failed`. Tester séparément en local
   avec la clé et le secret de signature de test. Vérifier deux administrateurs
   simultanés, un seul paiement confirmé, une année, une facture, les frais
   puis un remboursement partiel et le solde avec leurs avoirs.

Le mode réel est réservé à l’adresse Supabase commerciale ci-dessus.
Les clés de test sont réservées à la pile locale. Une configuration inconnue
ou incompatible rend la fonction indisponible (503). Après contrôle de la
signature, un événement géré dont le mode manque ou diffère est refusé (400)
avant tout appel à la base. Vérifier l’état des livraisons côté Stripe.

Sans `STRIPE_SECRET_KEY`, le bouton affiche « Le paiement par carte n'est pas
encore disponible » : rien n'est cassé.

Tester de bout en bout (mode test, pile locale) : `docs/STRIPE_TEST_BOUT_EN_BOUT.md`.
