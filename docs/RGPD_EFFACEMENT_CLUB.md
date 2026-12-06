# RGPD : effacer un club

## Trois cas

1. **Impayé depuis 3 ans** : automatique (`private.purge_expired_clubs`), avertissement 30 jours avant.
2. **Dernier membre qui supprime son compte** : l'appli efface aussi le club (action `delete-self`). Refusé tant qu'un abonnement payé est en cours : le membre doit contacter l'éditeur.
3. **Le club le demande** (accord : « supprimer, sauvegardes comprises ») : procédure ci-dessous, à la main par l'éditeur.

## Procédure à la demande

1. Vérifier que la demande vient d'un administrateur du club. Proposer l'export du club d'abord (« Exporter les données du club »), car l'effacement est définitif.
2. S'il reste un abonnement payé : décider du remboursement (voir la console éditeur) avant.
3. Dans la console SQL de Supabase : `select private.erase_club_on_request('<id du club>');` (renvoie `true`). Efface le club, ses données, ses fichiers de membres et ses comptes (sauf l'éditeur). Les factures et avoirs restent 10 ans, sans lien vers le club.
4. Stripe : l'appli ne crée ni client ni abonnement récurrent, donc rien à résilier. Si une alerte « supprimer dans Stripe » apparaît dans la console éditeur, supprimer ce client à la main dans Stripe (les paiements restent chez Stripe, durée légale).
5. Sauvegardes : elles gardent le club jusqu'à leur expiration (4 mois au plus). Noter la date de la demande ; si une restauration a lieu avant, ré-effacer le club (`docs/RGPD_RESTAURATION_REEFFACEMENT.md`).
6. Répondre au club par écrit : date d'effacement et durée de vie résiduelle dans les sauvegardes.
