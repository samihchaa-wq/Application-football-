---
name: petit-filet-pr-gate
description: >-
  Use before opening, reviewing, updating, or merging a pull request in Petit Filet,
  and before reporting that a code change is ready. Applies the project's specific
  safety boundaries, Flutter/Supabase verification, migration-history rules, and
  evidence-based status reporting.
---

# Petit Filet — contrôle avant fusion

Cette compétence complète `CLAUDE.md` et `AGENTS.md`. Elle ne les remplace jamais.

## 1. Lire les règles du dépôt

Avant toute analyse :
- lire `CLAUDE.md` et `AGENTS.md` ;
- lire `docs/INDEX.md`, puis uniquement les notes utiles au changement ;
- lire `docs/HANDOFF.md` et vérifier les PR ou décisions encore en attente ;
- appliquer les compétences spécialisées pertinentes (Flutter, Riverpod, Supabase, sécurité, tests, UI).

Ne jamais supposer que le résumé d'une ancienne session décrit encore l'état de GitHub ou de la production.

## 2. Définir précisément le périmètre

- Identifier la branche de base, la branche de travail et les fichiers réellement modifiés.
- Vérifier le chemin d'exécution concerné ; la présence d'un fichier ou d'une fonction ne prouve pas qu'une fonctionnalité est active.
- Garder le lot petit et cohérent.
- Ne pas modifier le dépôt AS Grinta original ni Carte soirée.
- Ne jamais écrire dans Supabase commercial, créer/modifier des comptes, toucher aux secrets, déclencher un déploiement ou créer des coûts sans accord explicite.
- Si une tâche nécessite une opération interdite ou une donnée manquante, s'arrêter et demander l'autorisation ou l'information nécessaire.

## 3. Contrôles Flutter

Pour tout lot Flutter :
1. formater les fichiers Dart modifiés ;
2. lancer l'analyse statique adaptée ;
3. exécuter les tests ciblés, puis les tests plus larges pertinents ;
4. construire le Web si le changement peut affecter l'application Web ;
5. mettre à jour Graphify après modification du code, selon les règles de `CLAUDE.md`.

Ne pas lancer une suite coûteuse ou très longue sans vérifier qu'elle est pertinente. Ne pas remplacer un test réel par une simple lecture du code.

## 4. Contrôles Supabase

Pour tout changement SQL, RPC, RLS, Edge Function ou stockage :
- charger les compétences Supabase et sécurité pertinentes ;
- créer une nouvelle migration additive/corrective avec un identifiant unique ;
- ne jamais modifier, renommer ou supprimer une migration existante ;
- vérifier les permissions, l'isolation entre clubs et les tests pgTAP/RLS concernés ;
- respecter `docs/database-release-process.md` ;
- ne pas déployer et ne pas écrire sur la base distante sans autorisation explicite.

Le registre Supabase distant est la source de vérité de production. L'historique Git et le registre de migrations ne sont pas nécessairement identiques : ne jamais tenter de les réaligner dans un lot ordinaire.

## 5. Vérifier avant d'ouvrir la PR

- Examiner le diff complet et rechercher les changements hors périmètre, secrets, données de test ou fichiers générés inattendus.
- Vérifier que les tests couvrent le comportement modifié et les régressions plausibles.
- Vérifier les contrôles CI requis sur la branche candidate ; ne jamais présenter un workflow vert comme une preuve de test réel s'il ne l'est pas.
- Ne jamais fusionner si un contrôle requis est rouge ou en attente.
- Ne pas modifier `supabase/production_migrations.lock` pour faire disparaître une dérive.
- Ne pas déployer depuis une branche de travail : la livraison part d'un commit identifié et fusionné dans `main`.

## 6. Rapporter l'état sans exagérer

Distinguer explicitement :
- **implémenté** : le code est présent ;
- **testé localement** : les commandes ont réellement été exécutées et leur résultat lu ;
- **testé en CI** : les contrôles correspondants sont terminés et verts ;
- **testé en conditions réelles** : le parcours a été essayé dans l'environnement réel autorisé ;
- **déployé** : le déploiement a été observé et vérifié.

Ne jamais déduire un état d'un autre. Si une vérification n'a pas été exécutée, le dire clairement.

## 7. Clôture

Après un changement important :
- résumer les décisions, résultats vérifiés et tâches restantes dans `docs/HANDOFF.md` si cela aide la prochaine session ;
- mettre à jour `docs/INDEX.md` uniquement si une note documentaire a été ajoutée ou renommée, avec `python3 tool/docs_index.py` ;
- laisser la PR ouverte pour validation humaine ; ne jamais fusionner sans demande explicite du propriétaire.
