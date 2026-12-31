# Le personnage des avatars : ses sources

Tout ce que l'appli télécharge pour dessiner un avatar est fabriqué ici. On ne retouche jamais `web/avatars` ni `web/pelouse/trois.js` à la main : un essai (`test/web/avatars_test.dart`) le refuse.

| Fichier | Rôle |
|---|---|
| `moteur/` | le personnage, ses gestes, le ballon. `pont.js` est ce que « Mon avatar » appelle (`PFAvatar`), `equipe.js` ce que l'accueil appelle (`PFEquipe`) |
| `construire.mjs` | en fait `web/pelouse/trois.js` et les scripts de `web/avatars` |
| `ranger.mjs` | range les volumes, les cheveux et les gestes dans `web/avatars/*.bin` ; leur liste est `manifeste.json` |
| `legers.mjs`, `cuisson/` | en tirent les joueurs vus en petit : vingt fois plus légers, le visage peint à plat. Pièces `web/avatars/equipe*.bin`, liste `equipe.json` |
| `images.cjs` | photographie chaque choix pour l'écran « Mon avatar » (`assets/images/avatar`) |
| `empreinte.txt` | ce que `construire.mjs` a lu et écrit la dernière fois |

## Refaire

Une fois, dans un dossier hors du dépôt :

```
npm i three@0.187.0 esbuild@0.25 fflate@0.8 meshoptimizer@1.3
```

Puis, depuis la racine du dépôt :

```
node docs/refonte/sources/avatars/construire.mjs <dossier des outils>
node docs/refonte/sources/avatars/images.cjs          # seulement si un choix a changé d'aspect
flutter test test/web/avatars_test.dart
```

`legers.mjs <dossier des outils> <dossier des photos>` ne sert que si un visage, une coupe ou le corps change (un quart d'heure ; les photos gardées ne sont pas refaites). `ranger.mjs` ne sert que si un volume ou un geste change. Ses matières premières, trop lourdes pour le dépôt, sont dans la [page d'essai](https://claude.ai/artifact/FuhYvVDhnE5bCFkBEWKeb6), fichiers `matieres.json` et `matieres2.json`, avec l'atelier qui les a faites (`sources.json`).

## Ajouter un choix

1. La valeur, à la **fin** de sa liste, dans `lib/features/avatar/domain/avatar.dart` : son rang est enregistré, on ne déplace et on ne retire jamais rien.
2. Son dessin dans `moteur/`.
3. `construire.mjs`, puis `images.cjs` et `legers.mjs`, puis encore `construire.mjs`.

Un trait entier se met au bout de `TraitAvatar`. La base accepte jusqu'à 64 traits de 64 valeurs.

## Droits

- `three`, `fflate`, `meshoptimizer` : licence MIT.
- Volumes : partis de TripoSG (MIT), de FLUX.2 klein 4B (Apache 2.0) et des corps libres de Blender (CC0), puis refaits ici.
- Gestes : calculés ici.
