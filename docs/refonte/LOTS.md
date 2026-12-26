# Refonte : passer les écrans dans l'appli, à plusieurs

Le socle est écrit. Il reste à convertir les écrans, un par un. Plusieurs sessions peuvent travailler en même temps, chacune sur son lot.

Lire dans l'ordre : `AGENTS.md`, `docs/refonte/PLAN.md`, puis cette note en entier.

## Les règles

1. **Partir de la branche `claude/adoring-noether-snpkhc`**, qui porte le socle (`git fetch origin claude/adoring-noether-snpkhc`, puis fusionner dans ta branche). Travailler et pousser sur ta propre branche seulement.
2. **Ne jamais fusionner dans `main`** : chaque fusion part en ligne toute seule. Aucune demande de fusion sans demande de Samih.
3. **Ne rien écrire dans la base de production.** Pas de nouvelle migration : si l'écran en a besoin, l'écrire dans « Ce qui bloque », en bas de ta réponse.
4. **Ne toucher qu'aux fichiers de ton lot.** Le socle (`lib/core/nuit/`, `lib/core/theme/`, `lib/core/widgets/`) appartient au lot A : s'il manque un morceau, le mettre dans un fichier à toi et le signaler.
5. **L'ancienne appli ne change pas.** Quand l'interrupteur est éteint, tout reste comme avant : aucun texte, aucune règle, aucune couleur.
6. Dépôt public : aucun vrai nom de joueur ou de club, aucune adresse, aucune clé, aucun lien d'artefact.
7. Ne pas refaire un badge ni une image. Ne rien ajouter, ne rien retirer au-delà de la maquette.

## La méthode, pour un écran

1. Ouvrir la maquette : `docs/refonte/ecrans/<nom>/ecran.js` et `ecran.css` (validées), et `docs/refonte/valides/` pour l'accueil, la fiche match, le Live, le compte rendu et la composition. Les mots, l'ordre et les couleurs viennent de là.
2. Dans le code de l'écran, garder les mêmes états, fournisseurs et fonctions. Seulement ajouter, au début de `build` :

   ```dart
   if (NouveauDesign.actif) return _nuit(...);
   ```

   Les données et les règles restent partagées : **jamais de logique recopiée**. Une condition qui sert aux deux dessins se calcule avant la branche.
3. Construire avec le socle, un seul import : `package:petit_filet/core/nuit/nuit.dart`.
4. Photographier, comparer à la maquette, corriger.

Exemples complets : `unavailability_page.dart` et `unavailability_form_sheet.dart` (page, bulles, feuille, dates), `notification_history_view.dart` (liste, vide, panne, ménage), `more_page.dart` (lignes).

### Le socle

| Besoin | Morceau |
|---|---|
| Une page, son titre, son bouton du bas | `NuitPage(titre, enfants ou corps, actions, bas, centre, surTire)` |
| Une bulle par sujet | `NuitBulle(titre, droite, teinte, interieur, child)`, `NuitBullePliable` |
| Des lignes | `NuitLignes([...])`, `NuitLigne(nom, icone ou avant, dit, etat, apres, onTap)` |
| Un message, rien à montrer, une attente | `NuitAvis`, `NuitSeule`, `NuitSeule.attend()` |
| Des boutons | `NuitBouton.rouge` (l'action, une seule à la fois), `NuitBouton.noir`, `NuitDuo`, `NuitIcone`, `NuitReponse` (Présent, Absent) |
| Des choix | `NuitOnglets`, `NuitTuile`, `NuitCoche`, `NuitInterrupteur` |
| Des champs | `NuitChamp`, `NuitValeur` (ouvre un choix), `nuitJour`, `NuitMois` |
| Un nombre, moins et plus | `NuitPas` (enregistre une fois la personne arrêtée) |
| Une photo | `PlayerAvatar` ; `PhotoMembre(profil, nom)` quand l'écran ne connaît que le compte |
| Une question, une feuille, un mot en bas | `nuitQuestion`, `nuitFeuille`, `nuitFeuilleLibre`, `nuitMot` |
| Textes, couleurs, icônes, mouvement | `NuitTexte.grand/texte/petit/score` + `.enDemi/.enFort/.enGris`, `NuitCouleurs`, `NuitTeinte`, `NuitIcones`, `NuitMouvement` |

Les anciens morceaux partagés (`PfAppBar`, `PfDialogue`, `PfSecondaryTabs`, `PfEmptyState`, `PfBubble`, `PfStatusBanner`, `PfLoader`…) prennent déjà la nouvelle allure tout seuls. Les vieilles cartes, champs et boutons aussi. **Photographier d'abord** : une partie de l'écran est peut-être déjà juste.

### Règles de dessin

Bulle ardoise par défaut ; marine pour un match ; vert pour une réponse ou des convoqués ; or pour ce qui attend ; bordeaux pour les absents ; ciel pour la météo. Trois tailles : 24, 18, 15 (44 pour un score). Appui d'au moins 44 px. Mois en entier, heure « 10h00 ». Pas de tiret long. Un long nom passe à la ligne, il n'est jamais coupé. Le bouton rouge dit ce qu'il fait. Mêmes écrans, plus grands, sur ordinateur.

### Photographier

```bash
bash docs/refonte/avant/preparer.sh          # une fois, puis après chaque changement
cd /tmp/refonte/appli
NOUVEAU=1 SORTIE=/tmp/refonte/neuf flutter test --no-pub test/photos/<nom>_test.dart
```

Les fausses données sont prêtes : `docs/refonte/ecrans/<nom>/photos/`. `NOUVEAU=0` : l'ancien dessin. Celles du lot A sont devenues de vrais essais : `test/architecture/nouveau_design/`. `LARGEUR=320 TEXTE=1.6` : petit téléphone et texte agrandi, à vérifier pour chaque écran (rien de coupé, rien qui déborde).

### Avant de pousser

`dart format lib test`, `flutter analyze` (aucune remarque), les essais du dossier touché. Puis une phrase par écran dans `docs/refonte/lots/<lettre>.md` : fait, pas fait, à vérifier sur un vrai téléphone.

## Les lots

Un fichier appartient à un seul lot.

| Lot | Écrans | Maquettes | Code |
|---|---|---|---|
| **A** (branche du socle) | Paramètres, notifications, indisponibilité, erreurs, notifier, réglages des notifications, licences, abonnement, saison, réglages du club, maillots, badges (admin), profil (sauf la ligne avatar) : faits. Écrit en entier, voir `lots/A.md` | `reglages-club` `identite-maillots` `badges-admin` `saison` `licences` `abonnement` `notifier` `reglages-notifications` `profil` `photos-joueurs` `jonglage` `connexion` `club-conditions` `gestionnaire`, `valides/1` | `core/`, `features/{admin (sauf lots C et D),license,notifications,more,profile,home,auth,platform,club,billing}`, `badge_admin_page.dart` |
| **B** | Calendrier, statistiques, page d'un joueur et ses badges, récap de saison | `calendrier` `statistiques` `joueur-badges` `recap` | `features/{statistics,season_wrapped}`, `features/badges` (sauf `badge_admin_page.dart`), `player_*.dart` dans `features/players/presentation`, `matches_page.dart`, `calendar_matches_*.dart`, `merged_matches_view.dart`, `calendar_compact_row.dart` |
| **C** | Fiche d'un match, composition, effectif, membres, liste d'attente, invités | `effectif`, `valides/2`, `valides/5` | `match_details_page.dart` et ses morceaux, `match_detail_header_card.dart`, `features/sports_management/presentation` (sauf le vote et `match_report_page.dart`), `features/weather`, `admin_profile*.dart`, la partie membres de `admin_page.dart`, `club_roster_page.dart`, `players_registry_page.dart`, `member_contact_dialog.dart` |
| **D** | Live, compte rendu, pronos, vote, créer ou modifier un match, matchs passés, équipes et stades | `pronos-vote` `matchs`, `valides/3`, `valides/4` | `features/match_live`, `features/predictions/presentation` (sauf `merged_matches_view.dart`), `match_form_page.dart`, `calendar_entry_form_page.dart`, `history_*.dart`, `historical_match_detail_page.dart`, `upcoming_match_prediction_page.dart`, `motm_vote_sheet.dart`, `match_goal_actions_editor.dart`, `match_report_page.dart`, `club_teams_stadiums_page.dart`, `club_venues_page.dart`, `opponent_stadium_library_page.dart` |

Pour `features/matches/presentation/widgets` : le lot B a `calendar_*`, `historical_match_card`, `club_start_guide` ; le lot C a `match_info_tab`, `completed_match_composition_card`, `admin_match_options_button`, `upcoming_match_fixture_header`, `match_result_score_chip` ; le lot D a `match_form_*`, `match_wheel_picker`, `match_meeting_time_picker`, `convocation_launch_picker`, `venue_picker_sheet`, `jersey_option_tile`, `season_required_dialog`. Le lot A a `kit_jersey` et `match_availability_selector` (déjà fait).

Déjà fait, à ne pas reprendre : `photo_membre.dart` (lot A).

Un fichier partagé par deux lots, ou absent du tableau : ne pas le modifier, le signaler dans ta note.

Le lot A réunit les branches, dans l'ordre où elles arrivent, puis relance tous les essais.
