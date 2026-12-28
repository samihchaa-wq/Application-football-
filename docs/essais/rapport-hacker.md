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

## Pas essayé ici (nécessite autre chose qu'une copie locale)

- Vraies notifications (push, e-mail) : la copie locale n'a ni serveur de
  mail ni clé de notification configurée.
- Paiement par carte (Stripe) : aucune clé de test disponible ici.
- Réglages en ligne de Supabase, Cloudflare (CSP, en-têtes).
- Les Edge Functions `manage-user`, `account-email`, `calendar-feed`,
  `sync-as-grinta`, `stripe-*` : relues en détail (pas de faille visible,
  contrôles en place), mais pas toutes relancées en vrai ici — Docker n'a pas
  pu télécharger l'image des fonctions (réseau limité) ; `register-account`,
  elle, a été relancée directement avec Deno et vraiment testée.
