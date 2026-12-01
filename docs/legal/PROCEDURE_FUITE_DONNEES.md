# Procédure en cas de fuite de données

Projet rédigé le 01/12/2026 pour l'audit L04. **À relire par l'éditeur.** Objectif : savoir quoi faire dans les premières heures. Une « fuite » = des données personnelles perdues, détruites, modifiées ou vues par quelqu'un qui n'aurait pas dû (même par erreur).

## 1. Délais à retenir

- **Prévenir les clubs concernés « sans retard injustifié »** (l'éditeur est leur sous-traitant, art. 33.2 et accord sur les données).
- **Prévenir la CNIL dans les 72 heures** après avoir constaté la fuite, si elle risque d'entraîner un risque pour les personnes (art. 33). Téléservice : https://notifications.cnil.fr. Le club responsable de traitement notifie, l'éditeur l'y aide ; en cas de doute, l'éditeur notifie pour son propre compte (comptes, facturation).
- **Prévenir les personnes** si le risque est élevé (art. 34) : mot de passe, coordonnées, données de mineurs exposées.

## 2. Les 6 étapes

1. **Constater et noter** : heure, comment on l'a su, capture d'écran. Ne rien effacer (les journaux servent de preuve).
2. **Contenir** : couper la cause. Selon le cas : changer les mots de passe et clés concernés (Supabase, Stripe, Brevo, GitHub), désactiver une fonction ou un compte, remettre un fichier public en privé, suspendre un club depuis la console éditeur.
3. **Évaluer** : quelles données (téléphones, e-mails, noms de mineurs, factures), combien de personnes, quels clubs, exposées à qui, pendant combien de temps. Le journal de la console éditeur et les journaux Supabase (Logs > API / Postgres) aident.
4. **Décider** : y a-t-il un risque pour les personnes ? Si oui : CNIL sous 72 h ; si élevé : informer les personnes. Si non : documenter quand même.
5. **Informer** : modèle ci-dessous, par e-mail, aux administrateurs des clubs touchés (adresse du club), puis aux personnes si nécessaire.
6. **Corriger et apprendre** : réparer la cause, ajouter un test, mettre à jour ce document et le registre.

## 3. Registre des incidents

Même sans notification, noter chaque incident : date, description, données, personnes, conséquences, mesures. Un incident par ligne dans `docs/legal/INCIDENTS.md` (à créer au premier incident ; aucun connu à ce jour).

## 4. Modèle de message au club

> Objet : Incident de sécurité sur Petit Filet
> Le [date], nous avons constaté [description simple]. Les données concernées sont [liste]. Elles ont pu être vues par [qui] pendant [durée]. Nous avons [mesures prises]. Vous devez [action : prévenir les personnes, notifier la CNIL si vous le jugez nécessaire]. Nous restons joignables à samihchaa@hotmail.com.

## 5. Contacts

- CNIL : https://notifications.cnil.fr (téléservice de notification)
- Éditeur : samihchaa@hotmail.com et samihch31300@gmail.com (alertes automatiques)
- Fournisseurs : Supabase, Cloudflare, GitHub, Brevo, Stripe (pages d'état et support dans le guide d'exploitation `docs/GUIDE_EXPLOITATION.md`)

## 6. À faire par l'éditeur

- Garder dans un coffre de mots de passe : accès Supabase, Cloudflare, GitHub, Brevo, Stripe (voir audit X06).
- Tester la procédure une fois par an (simulation de 30 minutes).
