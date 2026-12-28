# Rapport du hacker — 28 décembre 2026

Essai mené sur une copie locale (Docker + base Supabase locale, deux faux
clubs : « FC Démo » avec le nouveau design, « FC Attaque » avec l'ancien).
Jamais touché à l'appli en ligne, à AS Grinta ni à Carte soirée.

## Ce qui a été essayé

Toujours en parlant directement au serveur (requêtes HTTP/SQL brutes, sans
passer par les boutons de l'appli), avec un visiteur sans compte, un compte en
attente, un joueur et un admin de chaque club, et un ancien membre retiré :

- **Entre clubs** : lecture et écriture de matchs, profils, paiements, photos,
  réglages, code d'invitation d'un club depuis l'autre. Tentative de forcer le
  club visé via l'en-tête `x-club-id` en se faisant passer pour un service
  interne. Lecture de fichiers (photos de profil) d'un autre compte ou d'un
  autre club. **Tout refusé.**
- **Écriture directe dans les tables**, en contournant les fonctions prévues
  (pronostic, vote Homme du match, rôle admin mis à soi-même par une requête
  « PATCH » directe). **Tout refusé** : aucune table sensible n'accorde
  d'écriture directe, seules les fonctions contrôlées le peuvent.
- **Prendre du pouvoir** : devenir admin, voter pour soi-même au HDM, agir
  avec un compte en attente ou un compte retiré. **Tout refusé.**
- **Fonctions réservées au staff** (créer un adversaire, voir la liste des
  comptes, exporter les données du club) appelées par un simple joueur.
  **Tout refusé.**
- **Codes d'invitation** : deviner, appeler la fonction de recherche sans être
  connecté. **Refusé** (la fonction n'est exécutable qu'en coulisses, jamais
  directement par un visiteur ou un joueur).
- **Fichiers** : déposer une photo dans le dossier d'un autre compte,
  traversée de chemin (`../..`). **Tout refusé.**
- **Inscription publique** (`register-account`, vraiment lancée en local,
  pas seulement lue) : nom de club avec du code caché (`<script>`) — refusé
  par la base elle-même, pas seulement par l'appli ; mot de passe trop
  court — refusé ; même e-mail utilisé deux fois avant confirmation —
  autorisé par choix (le conflit se règle à la confirmation, sans jamais dire
  à qui appartient déjà l'adresse) ; **limite de tentatives testée pour de
  vrai avec 35 essais rapides : elle se déclenche bien** et bloque la suite.

## Résultat

**Aucune faille trouvée.** Les accès sont vérifiés côté serveur (base de
données et fonctions), jamais seulement par l'appli, comme l'exige le
projet. Un point a d'abord semblé anormal (un compte créé dans le mauvais
club) : c'était un effet du réglage de confort de ma copie locale, pas un
problème du vrai code — corrigé en vidant ce réglage avant de continuer.

## Deuxième round — attaque poussée plus loin

Après le premier essai, j'ai creusé des zones pas encore testées pour de vrai
(pas seulement lues) : les notifications temps réel, deux autres fonctions du
serveur relancées en vrai, et le dépôt de fichiers.

- **Notifications en direct (« Realtime »)** : un joueur du club B peut-il
  recevoir les mises à jour en direct (match en cours, réglages) du club A en
  s'abonnant directement au flux, sans passer par l'appli ? **Testé pour de
  vrai avec une vraie connexion** : le club A déclenche un changement, le
  joueur du club B n'en reçoit rien ; le même changement, vu par un joueur du
  club A, arrive bien. **Cloisonnement confirmé, pas seulement en théorie.**
- **Gestion des comptes** (`manage-user`, relancée en vrai avec Deno, pas
  seulement lue) : un joueur a essayé de réinitialiser le mot de passe d'un
  admin, un admin du club B a essayé d'agir sur un compte du club A (mot de
  passe, suppression). **Tout refusé.** Petit détail sans conséquence : la
  fonction reconnaît un compte de démonstration protégé avant de vérifier le
  club, donc elle révèle qu'un identifiant appartient à un compte démo même
  venant d'un autre club — mais ces identifiants sont déjà écrits en clair
  dans le code public, donc ça ne donne rien de nouveau à un attaquant.
- **Paiement (webhook Stripe)**, relancée en vrai avec Deno : message sans
  signature **refusé**, signature fabriquée **refusée**, signature valable
  mais trop vieille (plus de 5 minutes, protection contre le rejeu)
  **refusée**, signature valable et fraîche **acceptée puis vérifiée par la
  suite du code**. Comme attendu : sans la clé secrète du vrai Stripe
  (jamais accessible depuis l'extérieur), impossible de fabriquer un faux
  paiement.
- **Dépôt d'image de badge** : un admin du club B a réussi à déposer un
  fichier dans le dossier du club A (chemin pas réservé au logo du club —
  voulu : les images de badge « perso » sont une réserve commune à tous les
  clubs, pas un dossier privé). Fichier annoncé comme image mais contenant
  en fait du texte/code caché : accepté, mais toujours **servi comme une
  image** (jamais comme du code qui s'exécute) — donc pas une faille
  utilisable. Et surtout : **remplacer un fichier déjà posé par un autre
  club est, lui, bien refusé** (testé pour de vrai) — on ne peut créer un
  nouveau fichier dans cette réserve commune, pas écraser celui de
  quelqu'un d'autre. Conclusion : pas une faille, c'est le fonctionnement
  voulu, mais vérifié au lieu d'être supposé.
- Petite recommandation sans urgence, pas liée au code de l'appli : les
  fichiers publics (badges, logos) sont servis sans l'en-tête
  `X-Content-Type-Options: nosniff`. Avec les navigateurs actuels ça ne
  permet rien de concret ici, mais c'est une protection standard à ajouter
  un jour côté réglages Cloudflare/Supabase.

## Pas essayé ici (nécessite autre chose qu'une copie locale)

- Vraies notifications par e-mail ou push (contenu de l'e-mail, clé de
  notification) : la copie locale n'a ni serveur de mail configuré avec un
  vrai domaine, ni clé de notification. Le mécanisme *Realtime* (voir
  ci-dessus), lui, a bien été testé en vrai.
- Paiement par carte (Stripe) : la vérification de signature a été testée en
  vrai (voir ci-dessus), mais sans clé de test du vrai Stripe, impossible de
  simuler un paiement réel de bout en bout.
- Réglages en ligne de Supabase, Cloudflare (CSP, en-têtes).
- Les Edge Functions `account-email`, `calendar-feed`, `sync-as-grinta` :
  relues en détail (pas de faille visible, contrôles en place), mais pas
  relancées en vrai ici, faute de temps. `register-account`, `manage-user`
  et `stripe-webhook` ont, elles, été relancées directement avec Deno et
  vraiment testées.
