# Protection du dépôt GitHub

## Branche `main`

La branche `main` doit être protégée dans les réglages GitHub avec les règles suivantes :

- exiger une pull request avant toute fusion ;
- exiger au moins une validation lorsque plusieurs mainteneurs sont disponibles ;
- annuler les validations lorsque de nouveaux commits sont ajoutés ;
- exiger la résolution de toutes les conversations ;
- interdire les mises à jour forcées et la suppression de la branche ;
- appliquer les règles également aux administrateurs ;
- exiger que la branche soit à jour avant la fusion.

## Contrôles obligatoires

Les noms exacts doivent être sélectionnés après leur première exécution :

- `Flutter CI / validate` ;
- `Supabase migration guard / validate-local-migrations` lorsqu’une migration est modifiée ;
- les éventuels tests Supabase locaux configurés dans la pull request.

Contrôles exigés par GitHub au 28/12/2026 : `validate`, `web-runtime` et `migration-history`. GitHub Pages ne sert plus l'appli, seulement un renvoi.

## Filet de sécurité supplémentaire

Le workflow Flutter vérifie qu’un commit poussé sur `main` est associé à une pull request fusionnée. Un push direct fait échouer la CI et ne peut donc pas déclencher la publication.

Cette vérification complète la protection GitHub, mais ne la remplace pas : seule une règle de branche empêche réellement l’écriture directe avant qu’elle se produise.

## Branches

Le réglage GitHub « Automatically delete head branches » est activé depuis le
6 novembre 2026 : la branche d’une pull request fusionnée est supprimée
automatiquement.

Les branches restantes (pull requests fermées sans fusion, branches poussées
sans pull request) s'effacent à la main sur la page « Branches » du dépôt.
Une session Claude n'a pas le droit de les effacer. Une branche dont la pull
request existe encore se restaure depuis la page de cette pull request.
