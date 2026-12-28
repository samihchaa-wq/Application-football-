# Règles techniques apprises en route

Pièges déjà rencontrés dans l'appli, avec la règle qui les évite. À lire avant de toucher à la zone concernée. Le contexte et les mesures sont dans l'[ancien relais](archives/HANDOFF_20261228.md).

## Base, badges, données et écrans (relecture du 23 décembre 2026)

- une table citée par une fonction du rôle `club_scope` doit lui être ouverte (politiques `club_scope_access` + `club_isolation`) : `resultats_des_grands_clubs.test.sql` le vérifie pour toutes ;
- au-delà de 60 comptes, les badges passent par la file `private.badge_recalc_pending`, traitée chaque minute ;
- badges : jamais de calcul au milieu d'un compte rendu, seulement une fois buteurs, présents et score écrits ;
- récap et Ballon d'or gardent l'année où l'administrateur les a ouverts ;
- fin de saison automatique : elle attend les résultats (14 jours au plus) et la fin du vote de l'Homme du match ;
- cotes : plus aucun recalcul une fois les pronostics fermés ;
- export du club : jamais qui a voté pour qui, ni les pronostics des autres avant la fin du match ;
- météo : seulement à 7 jours du match, une mesure absente reste absente ;
- images : jamais de redimensionnement Supabase (`transform`), service payant et plafonné ; les photos sont signées par lots (`createSignedUrls`) ;
- le serveur renvoie 1 000 lignes au plus par lecture, sans prévenir : une liste qui grandit avec le club passe par `fetchAllRows` ;
- liste d'identifiants dans une adresse (`.in(…)`) : 200 au plus, au-delà la requête est refusée ; envoyer par lots de 100 ;
- page quittée pendant un enregistrement : prendre `ProviderScope.containerOf` avant l'attente, et fermer une fenêtre avec `closeWindow` ;
- bouton placé sous une zone de geste : la zone doit entourer l'écran, pas le recouvrir (sinon elle prend l'appui) ;
- un onglet du menu ne ferme jamais un formulaire en cours d'enregistrement ;
- toute échéance de match (pronostics, effectif, Live, compte rendu) suit l'heure du serveur (`ServerClock.now()`), jamais celle du téléphone ;
- deux matchs d'une même saison peuvent porter la même journée (match annulé puis rejoué, championnat en deux phases) ;
- toute copie dans le presse-papiers passe par `copy_link_or_show.dart` : si le navigateur refuse, le texte s'affiche à copier à la main ;
- le contrôle des noms (lettres seulement) laisse passer « Ancien joueur 2 », écrit par l'anonymisation ;
- téléphone en largeur, très gros texte ou bandeau « Connexion perdue » : il reste parfois 250 points de haut, tout doit défiler ou rétrécir ;
- un déclencheur `update of colonne` ne part que si la requête nomme cette colonne : citer aussi celles dont elle est déduite (`match_date`, `match_time` → `kickoff_at`) ;
- ce qui est dessiné avant une page dans la même zone (menu de côté, bandeau) n'existe pas pour un lecteur d'écran, sauf si la page a son propre `Semantics(container: true)`.

## Lecture, saisie, accessibilité, Riverpod (vérification du 22 décembre 2026)

- Colonne `date` (sans heure) : la lire avec `ClubTime.tryParseDay`, jamais `DateTime.parse` puis un format (veille affichée à l'est de Paris).
- Lecture ratée : elle repart toute seule au retour du réseau (`FailedReadsObserver`, `connectivity_service.dart`), toujours un nombre borné de fois (`RequestBurstGuard`).
- Conflit entre deux personnes : code SQL `PT409`, jamais rejoué automatiquement.
- Page avec saisie : `confirmLeaving` / garde de sortie, y compris bouton Retour, notification touchée et nouvelle version.
- Écran qui annonce une notification : `NotificationSeenMarker` avec son type.
- Calendrier : la hauteur d'un ancien match est calculée sans l'afficher (`CalendarRowHeights`) ; toute retouche de `CalendarCompactRow` doit la garder juste, un test compare les deux. Sans cela, 350 matchs figent le téléphone ou vident la liste.
- Lecteur d'écran : pas de `Semantics(excludeSemantics: true, onTap…)` autour d'un bouton (il n'est plus annoncé au clavier) ; état choisi / activé avec `MergeSemantics` + `Semantics(selected ou toggled)` ; ne pas répéter dans `label` un texte déjà affiché dessous (il est lu deux fois) ; pas de bouton dans un bouton.
- Fournisseur Riverpod : brancher chaque `ref.watch` à chaque passage, jamais sous condition avant un `ref.onDispose`. Une dépendance branchée au moment où elle change fait échouer la lecture, et seulement dans la version publiée : les tests (mode debug) ne le voient pas. Après une retouche de la connexion ou des réglages du club, ouvrir les adresses des matchs sur un `flutter build web --release`, sans être connecté puis avec la seule session en mémoire (le profil gardé sur l'appareil masque le défaut).
- Libellé qui peut déborder : `WordSafeText`, ou `FittedBox` dans un tableau à en-tête collant (`IntrinsicHeight`).

## Images nettes (23 décembre 2026)

- `FilterQuality.high` ne vaut que pour agrandir : en réduction il laisse des bords en escalier. Ne rien écrire (réglage par défaut, « medium ») ; `image_sharpness_test.dart` le vérifie pour tout `lib/` ;
- `ResizeImage` / `cacheWidth` : sur le web, Flutter réduit sans lisser. Jamais en dessous de la moitié de l'image d'origine (badges : 400 pixels enregistrés, 200 au moins au décodage) ;
- sur ordinateur, `DesktopZoom` agrandit la mise en page du téléphone : `MediaQuery.devicePixelRatioOf` compte maintenant cet agrandissement ;
- le menu de gauche n'apparaît que dans une fenêtre basse (640 points de haut au plus) ou un téléphone couché ;
- sur le web, une image réduite n'est lissée qu'à partir de son **deuxième dessin** (`lib/core/utils/image_redraw.dart`). À l'écran, `redrawAfterNewImages` redessine une fois après l'arrivée d'images ; une image chargée hors du cache de Flutter (le maillot des portraits) doit l'annoncer avec `countNewImage`. Une image à enregistrer (photo, badge) passe par `drawReduced`, qui la dessine deux fois ;
- piège de mesure : ne jamais comparer deux réglages sur la même image déjà ouverte, le second dessin est toujours lissé. Une première version de la correction des photos semblait bonne pour cette raison et ne changeait rien. Le contrôle qui fait foi : ajouter une photo dans l'appli et regarder le fichier envoyé (écart avec une réduction parfaite : 14,6 avant, 5,9 après).

## Divers

- Le thème peint un dégradé rouge sur tout bouton plein : pour une autre couleur, `PfButtonStyles.solid` / `danger` / `success`, pas `backgroundColor`.
- `web/sw.js` : polices et manifestes d'assets passent par le réseau d'abord, sinon des icônes manquent après une mise à jour.
- Ne pas couper les anciennes clés Supabase : `production_backup.yml` et `commercial_restore_drill.yml` lisent encore la clé `service_role`.
- Ne jamais lancer `DROP SCHEMA install_tmp CASCADE`, instruction obsolète et dangereuse.
