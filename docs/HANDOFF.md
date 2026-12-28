# Relais entre assistants — Petit Filet (application commerciale)

## Essai « la foule » (28 décembre 2026, branche `claude/great-dirac-uy6i5s`)

- **Résultats** : [la foule, palier par palier](essais/foule-resultats.md). Copie locale seulement.
- **Corrigé** : réponses en masse d'un gros club et rafale d'annonces (migration `20261228120000`, pas appliquée en ligne) ; direct relu une fois par but au lieu de trois ; fiche d'un joueur de plus de 175 matchs ; historique importé au-delà de 1 000 matchs ; dessin de l'accueil allégé quand l'appareil peine.
- **Reste** : aucune fusion sans le mot « fusionne ». Juger la fluidité à 30 joueurs sur un vieux téléphone. Formule Supabase vérifiée le 28 décembre : **Pro**. Direct : 10 000 connexions et 2 500 annonces par seconde au plus, avec ou sans plafond de dépenses ; 500 connexions en même temps comprises dans le prix, puis 10 $ par tranche de 1 000.

## Refonte en ligne, allumée pour les deux clubs (28 décembre 2026)

**À lire en premier : [le bilan](refonte/controle-660/bilan-27-decembre.md)** (vérifié, corrigé, gardé exprès, avant d'allumer un club, pas vérifié).

- **Fait** : tous les écrans du nouveau design, les 339 situations de maquette comparées, les 112 points du lot 1, la Brésilienne V9, l'ouverture plus rapide, les quatre nettoyages du soir. Tout était dans la PR #660, fusionnée.
- **Décidé par Samih** : les quatre badges « jours sur l'appli » sont faits ; la série du moment reste, dans Stats › Équipe ; la règle de jonglage du 24 décembre s'applique ; un badge « jours sur l'appli » gagné envoie la notification habituelle (rien pour les jours rattrapés à l'allumage) ; à la création d'un match, le maillot 1 du club est choisi d'avance, chez nous comme à l'extérieur.
- **Décidé le soir (QCM)** : aucune nouveauté ; réglages enlevés sans effet dans le nouveau design ; confidentialité complétée ; « Maillot 1 » au lieu de « Domicile » ; plus de nom court dans le nouveau design ; tout part avec la refonte.
- **Compteur de jours, décidé le 28 décembre** : pas rétroactif. Il part de zéro le jour de la fusion, pour tout le monde, badges et gestes de l'avatar compris (migration `20261228000000`). Les jours notés avant restent pour la moyenne par club et l'export des données.
- **Ordre** (refait le 28 décembre, à la demande de Samih) :
  1. Fusionner la PR #660. Fait.
  2. Tout essayer sur « Démo 11 », allumé, au téléphone. En cours.
  3. Pendant cet essai, le grand tri du dépôt (vieux agents, vieilles notes, branches). La liste est montrée à Samih avant d'effacer quoi que ce soit.
  4. Refaire les badges « par défaut ». Images montrées avant.
  5. Trois essais dans trois autres conversations d'IA, lancées par Samih avec ChatGPT : un faux hacker, une fausse foule, un touche-à-tout. Toujours sur une copie locale avec de faux clubs, jamais sur l'appli en ligne. Dépôt public : ne décrire une faille nulle part ici avant qu'elle soit corrigée et en ligne. Consignes prêtes, avec la ligne à coller : [essais](essais/README.md).
  6. Le tour des sites qui servent à l'appli, avec l'extension Chrome : regarder et proposer, ne rien changer ni acheter sans accord. Après les essais, pour tout régler en une fois.
  7. AS Grinta et tous les futurs clubs, en une seule fois, dans une deuxième demande de fusion. Demander alors à Samih si les jours ouverts entre la fusion et cet allumage comptent (aujourd'hui : oui).
  8. Supprimer l'ancien design, quand tous les clubs sont au nouveau et que tout va bien depuis quelques semaines : c'est le seul retour en arrière. Avant les ordinateurs, pour n'avoir qu'un design à adapter.
  9. Adapter l'appli aux ordinateurs.
  10. La page vitrine.
- **Brésilienne** : la V9 est la version retenue. Samih, le 27 décembre au soir : « elle est très bien comme ça ». Ne pas la retravailler.
- **Allumage, décidé par Samih** : 1. « Démo 11 » seul, après la fusion et avec son accord, pour tout essayer sur téléphone ; 2. puis **AS Grinta et tous les futurs clubs en une seule fois** (valeur de départ de l'interrupteur et écran de connexion compris). Aujourd'hui un nouveau club et un visiteur non connecté ont encore l'ancien design.
- **Fusionnée le 28 décembre à 0 h 57** (heure de Paris), sur le « fusionne » de Samih, commit de fusion `5eaaa1f9`.
- **En ligne depuis le 28/12/2026 à 1 h 25 (heure de Paris)**, vérifié : 7 migrations (275 au total, dernière `20261228000000`), 11 fonctions serveur, site `0.3.3+97-5eaaa1f95882`, comptes, matchs et pronostics identiques à avant. Version précédente du site : `4ae20284`.
- **« Démo 11 » et AS Grinta sont au nouveau design** depuis le 28 décembre, à la demande de Samih (`clubs.nouveau_design`). Le compteur de jours a démarré le même jour : rien à trancher.
- **Prêt, pas encore en ligne** : les futurs clubs, les visiteurs et les comptes sans club au nouveau design (migration `20261228100000`), et les premiers retours de Samih sur téléphone, contre la maquette : « Nouvel événement » redevient le grand bouton rouge au-dessus du calendrier, plus de « Victoire / Nul / Défaite » sous le score du calendrier (« Annulé » reste), photo et badge dans le classement des pronos.
- **Dans le même lot, demandé par Samih dans la nuit du 28 décembre** (contre la maquette aussi) :
  - Calendrier : la date dans sa propre colonne, à gauche de la carte, d'après son image. Texte agrandi ou téléphone très étroit : la date reste en haut de la carte.
  - Avant l'ouverture d'un match : « Les présences et les pronos ouvrent le… » au lieu de « Ouverture le… » (sans les pronos si le club les a coupés ou si le match est entre nous).
  - « Licence » devient « Dépenses » et la licence n'est plus posée d'avance : le club l'ajoute comme le reste s'il la veut. Sans dépense, pas de liste de joueurs. Vérifié avant : aucune licence cochée en ligne, donc rien à reprendre ; la table `season_player_licenses` reste en place, l'appli ne la lit plus.
  - Paramètres : chaque ligne porte le nom de la page qu'elle ouvre (Identité et maillots, Saison et cérémonie, Dépenses, Ajouter des matchs passés, Synchroniser mon calendrier, Politique de confidentialité, Conditions générales d'utilisation).
  - Match terminé : score à peine plus grand que les noms des équipes. Ballon, crampon et couronne redessinés, plus petits, sans cadre autour, alignés ; leur nombre seulement à partir de deux, en petit en haut à droite, comme une puissance. Le prénom de l'homme du match est doré.
  - « Passes décisives » en toutes lettres partout (stats, fiche joueur, vote).
  - Badges de jours : « Jongle niveau 1 » à « Jongle niveau 4 », avec « Se connecter N jours sur l'appli. Ton avatar passe au niveau N de jongles. » (migration `20261228110000`).
- **En ligne depuis le 28/12/2026 à 3 h 15 (heure de Paris)** : PR #664, commit `385327a9`, 2 migrations de plus. Tout ce qui est écrit « prêt, pas encore en ligne » au-dessus l'est.
- **Prêt, pas encore en ligne** : deux défauts de la pelouse de l'accueil vus par Samih sur son téléphone. Le traceur avançait à vue d'œil puis repartait de zéro chaque minute : il avance maintenant à la vraie vitesse, sur les sept jours avant l'ouverture, et ferme le cercle au moment où la convocation part (demande de Samih, 28 décembre). La date restait floue après un ralenti passager : le dessin redevient net dès que le téléphone suit. Essai : `test/web/pelouse_reste.cjs`.
- **Pas d'e-mail aux membres** pour les textes légaux : l'appli prévient chacun à l'ouverture et lui demande d'accepter (Samih, 28 décembre).
- **Reste à Samih** : l'essai de « Démo 11 » sur son téléphone. La page vitrine vient tout à la fin.

**Actualisé le 26 décembre 2026 (la section la plus récente est en premier ; les autres sont datées).** Source de vérité opérationnelle : branche `main`, PR ouvertes et contrôles GitHub sur le dernier SHA ; les états ci-dessous peuvent évoluer.

## Revue du 26 décembre 2026, PR #660 en brouillon

**Commencer par le [contrôle final de la PR #660](refonte/controle-660/README.md)** et les [339 situations](refonte/controle-660/situations.md). 212 comparaisons, 127 maquettes sans équivalent direct. La fidélité intégrale reste à démontrer. Vérifier en priorité les compteurs de série en cours, les quatre badges, les valeurs héritées et les parcours tactiles. Les notes anciennes ci-dessous sont historiques.

- La référence d’intégration est `codex/integration-refonte-a-b-c-d`. La #659 y est incluse. Aucune fusion ni activation. Vérifier la PR et ses contrôles à jour avant toute décision.
- L’admin garde 13 réglages. 57 choix ont été supprimés volontairement. Le catalogue et les fonctions côté serveur restent distincts des contrôles de l’interface. Voir `refonte/ecrans/reglages-club/decisions.md`.
- Tests ciblés sur la fiche, le profil et les réglages, dont écran de 320 points avec texte à 160 %. Captures sur données fictives. Tester encore les interactions tactiles, les transitions réelles, les badges de présence et l’avatar après migration sur un club de démonstration.
- Brésilienne de l’accueil et moteur web alignés. Le dessin du joueur est inchangé. Vérifier avec Node `docs/refonte/sources/1-accueil/essais/bresilienne.cjs` puis `docs/refonte/sources/1-accueil/essais/mouvement.cjs`. Ce dernier vérifie la continuité des positions, la longueur des segments des jambes et une sélection de contacts. Ce n’est pas une validation anatomique de chaque échange.

## Les quatre lots réunis (25 décembre 2026, branche claude/eager-meitner-aiuk3o)

**Demande de Samih** : finir le nouveau design. Les lots A, B, C et D sont réunis sur cette branche ; le Live et le compte rendu, qui manquaient au lot D, y sont écrits. Rien dans `main`, rien en ligne, aucune migration appliquée.

- Détail écran par écran : `refonte/lots/A.md` à `D.md`.
- Live et compte rendu partagent le terrain du lot C (`terrain_nuit.dart`, partie `terrain_nuit_live.dart` : banc à gauche, terrain qui reste à l'écran, repères de passage, prénoms sans photo). Leurs bulles : `live_nuit.dart` et `rendu_nuit.dart`. Leurs essais en photos : `live_test.dart` et `compte_rendu_test.dart`, dans `test/architecture/nouveau_design/`.
- « Calendrier » s'ouvre aussi dans le nouveau dessin quand on vient d'un lien vers un match (`pronos_hub_page.dart`).

**Reste** :

1. Essais sur de vrais téléphones : la liste est dans les quatre notes de lot.
2. Vérifier les réglages du lot D validés le 26 décembre dans la PR #660 (heure, convoqués, saison, maillot).
3. Les deux transitions ont été ajoutées le 26 décembre. Vérifier leur rendu sur téléphone et l’adresse du match.
4. Les quatre badges « jours sur l'appli » : la base compte déjà ces jours, mais ces badges apparaîtraient aussi dans les clubs restés à l'ancien dessin. Samih décide d'abord.
5. Mise en ligne seulement après le « oui » de Samih : migrations d'abord, club de démo d'abord, contrôler les valeurs héritées des 57 choix supprimés avant activation.

## Nouveau design : où en est le code (24 décembre 2026)

Branche `claude/adoring-noether-snpkhc`. PR 659, en brouillon.
Rien n'est en ligne, rien n'est fusionné, la migration de l'interrupteur n'est appliquée nulle part.

- **Lot A écrit en entier**, accueil 3D, avatars et gestionnaire compris.
  Détail et reste à faire : `refonte/lots/A.md`.
- **La suite** : voir la section du dessus, les quatre lots sont réunis.
- Poids de l'appli web, sans le gestionnaire neuf (chargé à part) : 5,1 Mo
  (limite 6), 1,46 Mo compressé (limite 1,7).
- **Lots B, C, D** : voir `refonte/LOTS.md`, un par compte d'IA.
- **Avant d'allumer un club** : migration d'abord, club de démo d'abord, puis
  vérifier les réglages cachés que le club a changés.

## Refonte visuelle : maquettes (24/12/2026, branche claude/epic-ptolemy-bxwum6)

- **Rien n'a changé dans l'appli.** Il n'y a que des maquettes, et un dossier qui permet à deux assistants de dessiner de la même main : `docs/refonte/`.
- À lire dans l'ordre : `docs/refonte/LISEZ-MOI.md` (règles, DA, méthode, outils), puis `docs/refonte/ETAT.md` (qui fait quel écran, ce qui est validé).
- Validés : l'accueil et les écrans 2 à 33, réunis sur cette branche. Les pages sont dans `docs/refonte/valides/` et `docs/refonte/ecrans/`. La page vitrine (1) se fait tout à la fin, quand le reste est fini.
- Partage : accueil et écrans 1 à 5 ici, 6 à 33 par un second compte Claude, qui a fini.
- **Relais du 24/12/2026 : le second Claude reprend tout.** Commencer par « Relais » dans `docs/refonte/ETAT.md` ; première tâche, finir la maquette des niveaux de jonglage (`docs/refonte/ecrans/jonglage`). Sources de l'accueil et des écrans 2 à 5 : `docs/refonte/sources/`.
- Règle : pas de code de l'appli avant un accord explicite, puis un plan.
- À voir avec la personne avant la vitrine : les niveaux de jonglage (règle donnée, maquette presque finie) ; l'avatar de chacun sur l'accueil et à la place des photos ; le terrain aéré de la composition pour le Live et le compte rendu. Détail dans `ETAT.md`.
- Défaut trouvé dans l'appli actuelle, non corrigé : dans le compte rendu, un joueur convoqué ne peut pas être retiré (toucher un remplaçant n'ouvre jamais la question « Retirer … ? »). La maquette lui donne un bouton visible.
- Pas vérifié : la fluidité des maquettes sur un vrai iPhone.

## Logos, badges et photos nets (23/12/2026, branche claude/charming-wozniak-wdp44x)

- Signalé par le tour de l'appli fait sur le Mac de Samih : logo du menu de gauche en petits carrés. Le même défaut touchait l'écusson du club, les badges, la page de connexion et toute photo de joueur au moment de son enregistrement.
- Décidé par Samih le 23/12, sur image avant/après : garder le logo réparé et publier, badges et photos compris.
- Causes et règles à connaître pour la suite :
  - `FilterQuality.high` ne vaut que pour agrandir : en réduction il laisse des bords en escalier. Ne rien écrire (réglage par défaut, « medium ») ; `image_sharpness_test.dart` le vérifie pour tout `lib/` ;
  - `ResizeImage` / `cacheWidth` : sur le web, Flutter réduit sans lisser. Jamais en dessous de la moitié de l'image d'origine (badges : 400 pixels enregistrés, 200 au moins au décodage) ;
  - sur ordinateur, `DesktopZoom` agrandit la mise en page du téléphone : `MediaQuery.devicePixelRatioOf` compte maintenant cet agrandissement ;
  - le menu de gauche n'apparaît que dans une fenêtre basse (640 points de haut au plus) ou un téléphone couché ;
  - sur le web, une image réduite n'est lissée qu'à partir de son **deuxième dessin** (`lib/core/utils/image_redraw.dart`). À l'écran, `redrawAfterNewImages` redessine une fois après l'arrivée d'images ; une image chargée hors du cache de Flutter (le maillot des portraits) doit l'annoncer avec `countNewImage`. Une image à enregistrer (photo, badge) passe par `drawReduced`, qui la dessine deux fois ;
  - piège de mesure : ne jamais comparer deux réglages sur la même image déjà ouverte, le second dessin est toujours lissé. Une première version de la correction des photos semblait bonne pour cette raison et ne changeait rien. Le contrôle qui fait foi : ajouter une photo dans l'appli et regarder le fichier envoyé (écart avec une réduction parfaite : 14,6 avant, 5,9 après).
- Les photos déjà enregistrées ne changent pas : seules les prochaines seront plus nettes.
- Pas essayé sur un vrai iPhone : seulement le même moteur de navigateur (WebKit), et Chrome.
- Piste non vérifiée : l'image du bilan de saison à partager est elle aussi dessinée une seule fois ; ses logos et photos ont peut-être le même défaut.

## Seconde relecture complète (23/12/2026, branche claude/charming-wozniak-wdp44x, PR #657)

- **En ligne depuis le 23/12/2026 à 16 h 00 (heure de Paris)**, fusionnée par Samih à 15 h 38, commit de fusion `4474992`. Publié : 20 migrations (268 au total, dernière `20261224190000`), 11 fonctions serveur, site `0.3.3+97-447499204fb8`. Version précédente du site : `25aeaf1`. Liste numérotée des 55 corrections dans la description de la PR.
- Contrôlé en production juste après, en lecture seule : sauvegarde faite avant ; structure de la base identique à une base neuve (seul écart : deux commentaires dans `admin_update_match_complete_v3`) ; aucune ligne perdue ; statistiques d'AS Grinta identiques au chiffre près ; plus de 1 000 lectures de l'appli rejouées avec un admin et un joueur d'AS Grinta et l'admin de Démo 11, sans nouvelle erreur ; aucune tâche planifiée en échec ; rappel de pronostic de 16 h parti pour Démo 11 ; site ouvert sur un appareil neuf et sur un appareil resté sur l'ancienne version. Tour connecté des fichiers réellement en ligne, avec les demandes au serveur détournées vers la base de démonstration locale : 164 pages ouvertes (admin et joueur, téléphone et ordinateur), aucune vide, aucune demande refusée. Notification « Test » reçue sur l'iPhone de Samih à 16 h 48 avec cette version. Tour fait dans Chrome sur son Mac avec le compte admin de Démo 11 : accueil, calendrier et stats sans erreur.
- Images : le quota Supabase est de 100 images redimensionnées par mois pour toute l'organisation (150 passées le seul 19/12). La nouvelle appli n'appelle plus ce service ; un appareil encore ouvert sur l'ancienne version l'appelle jusqu'à sa prochaine ouverture. Relevé du 23/12 : 151 images sur 100 pour le cycle qui finit le 11 janvier, bandeau rouge, plafond de dépenses (« Spend Cap ») activé. Décidé par Samih le 23/12 : ne pas payer les 5 $, le plafond reste activé. Le compteur ne monte plus (aucun appel de ce service depuis 13 h 47 UTC, journaux des deux projets lus jusqu'à 16 h 45). Risque restant jusqu'au 11 janvier : Supabase peut restreindre les projets, après un e-mail d'avertissement à l'adresse de facturation. Si cela arrive, désactiver le plafond rétablit le service tout de suite (5 $ à ce moment-là) ; ne pas le réactiver dans les 30 jours, un nouveau dépassement couperait tout sans délai.
- Méthode : chaque défaut est reproduit sur une base neuve, corrigé, puis couvert par un test qui échoue sans la correction. Saisons entières rejouées pour 7 clubs simulés, dont deux de 61 et 96 comptes : aucun écart de chiffre.
- Règles à connaître pour la suite :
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
- Pas essayé pour de vrai : tour complet sur iPhone (seulement le même moteur de navigateur, WebKit), Firefox, lecteur d'écran, page de paiement Stripe.

## Vérification complète avant l'arrivée d'autres équipes (22/12/2026, branche claude/charming-wozniak-wdp44x, PR #656)

- **En ligne depuis le 23/12/2026 à 3 h 27 (heure de Paris)**, commit de fusion `25aeaf1`. Publié : 21 migrations (248 au total, dernière `20261223230000`), 11 fonctions serveur, site `0.3.3+97-25aeaf1a31b9`. Version précédente du site : `1221412` (« Déployer Cloudflare » accepte ce commit ; la base ne revient pas en arrière, mais l'ancienne appli fonctionne avec).
- Contrôlé en production juste après, en lecture seule : structure de la base identique à une base neuve ; aucune ligne perdue ; statistiques d'AS Grinta identiques au chiffre près ; plus de 1 000 lectures de l'appli rejouées avec un admin et un joueur d'AS Grinta et l'admin de Démo 11, sans nouvelle erreur ; 26 tâches planifiées sans échec ; aucune notification en double ; un navigateur qui avait l'ancienne version a pris la nouvelle à la première ouverture.
- Fait : liste complète et numérotée des corrections dans la description de la PR #656. 21 migrations, toutes des ajouts (`20261223030000` à `20261223230000`).
- Décidé par Samih : « Démo 11 » est le club de démonstration (`clubs.is_demo`) ; la liste des corrections lui est donnée avant toute demande de publication ; les changements de design (audit fait par un autre assistant) s'ajoutent après la mise en ligne de ces corrections.
- Règles à connaître pour la suite :
  - Colonne `date` (sans heure) : la lire avec `ClubTime.tryParseDay`, jamais `DateTime.parse` puis un format (veille affichée à l'est de Paris).
  - Lecture ratée : elle repart toute seule au retour du réseau (`FailedReadsObserver`, `connectivity_service.dart`), toujours un nombre borné de fois (`RequestBurstGuard`).
  - Conflit entre deux personnes : code SQL `PT409`, jamais rejoué automatiquement.
  - Page avec saisie : `confirmLeaving` / garde de sortie, y compris bouton Retour, notification touchée et nouvelle version.
  - Écran qui annonce une notification : `NotificationSeenMarker` avec son type.
  - Calendrier : la hauteur d'un ancien match est calculée sans l'afficher (`CalendarRowHeights`) ; toute retouche de `CalendarCompactRow` doit la garder juste, un test compare les deux. Sans cela, 350 matchs figent le téléphone ou vident la liste.
  - Lecteur d'écran : pas de `Semantics(excludeSemantics: true, onTap…)` autour d'un bouton (il n'est plus annoncé au clavier) ; état choisi / activé avec `MergeSemantics` + `Semantics(selected ou toggled)` ; ne pas répéter dans `label` un texte déjà affiché dessous (il est lu deux fois) ; pas de bouton dans un bouton.
  - Fournisseur Riverpod : brancher chaque `ref.watch` à chaque passage, jamais sous condition avant un `ref.onDispose`. Une dépendance branchée au moment où elle change fait échouer la lecture, et seulement dans la version publiée : les tests (mode debug) ne le voient pas. Après une retouche de la connexion ou des réglages du club, ouvrir les adresses des matchs sur un `flutter build web --release`, sans être connecté puis avec la seule session en mémoire (le profil gardé sur l'appareil masque le défaut).
  - Libellé qui peut déborder : `WordSafeText`, ou `FittedBox` dans un tableau à en-tête collant (`IntrinsicHeight`).
- Vérifié sur l'application construite et une base locale : arrivée complète d'un club, compte, abonnement et facture (faux Stripe), import de 350 matchs, Live à trois téléphones, coupures, texte à 150 %, 320 px, tablette, ordinateur, lecteur d'écran, fuseau La Réunion, 200 ouvertures en 10 secondes.
- Non vérifié : réception réelle d'une notification sur un téléphone, Safari / iPhone, vraie page de paiement Stripe.
- Limites connues : tous les clubs à l'heure de Paris ; un seul match par jour et par club ; deux joueurs avec exactement le même prénom et le même nom sont fusionnés dans « Toutes » (donner un surnom).
- Reste, côté Samih :
  - double vérification à activer sur GitHub, Supabase, Stripe, OVH et Brevo (Cloudflare : fait) ;
  - vérifier que contact@petitfilet.fr reçoit bien, puis changer l'adresse des factures (poste de contrôle → Caisse) ;
  - Stripe : vérification d'identité, SIRET, événement `refund.failed` à ajouter au webhook, coordonnées publiques à remplacer ;
  - Cloudflare : SSL/TLS « Full (strict) » et TLS 1.2 au minimum (relevé du 23/12 : « Full » et 1.0) ;
  - noter la date de fin des jetons Cloudflare et Supabase : les publications et les sauvegardes en dépendent ;
  - surveillance extérieure du site ; Brevo gratuit limité à 300 e-mails par jour.
- Ne pas couper les anciennes clés Supabase : `production_backup.yml` et `commercial_restore_drill.yml` lisent encore la clé `service_role`.
- Choix faits sans règle écrite, acceptés par Samih le 23/12 (« tous les correctifs sont tops ») : matchs passés comptés dans « Actuelle », les badges et les titres ; coach redevenu joueur qui reprend sa place ; remboursements déduits du livre des recettes (l'avis d'un comptable reste conseillé) ; délai de réponse du récap compté depuis l'ouverture réelle.
- Relecture indépendante de la nuit du 23/12 (autre compte) : fichier `relecture-nuit.md` attendu. Vérifier chaque point avant de corriger, puis ouvrir une nouvelle PR. Les changements de design viennent après.

## Fonctions exposées de la base (06/12/2026, branche claude/project-thread-m2ujkk)

- Fait : relevé prod (194 fonctions `public` + 52 `private` appelables par un compte connecté, 0 par visiteur). Migration 20261217000000 : retire l'accès à 10 fonctions inutilisées (liste dans `supabase/SECURITY_RPC_MATRIX.md`). Les `admin_/staff_/coach_/platform_` restantes ont toutes un contrôle de rôle.
- Gardées exprès : `admin_create_match_complete`, `admin_finalize_match_sport_postgame`, `admin_publish_match_convocations` (le script du club de démo s'en sert chaque nuit).
- Vérifié : Suite rejouée en local jusqu’à 190 fichiers sur 233 avant réduction du périmètre (0 échec réel), puis les 17 fichiers concernés, le script démo et le nouveau test après réduction : tous verts. Non lancé en CI (budget Actions à 0). Rien appliqué en production.
- Reste : appliquer la migration en prod après fusion ; décision de Samih sur la fonction de debug `peek-asg-file` (toujours déployée) et les deux anciennes `claim-account` / `send-prediction-reminders`.

## Copie AS Grinta réparée (27/11/2026, branche claude/project-thread-zijikz)

- Fait : code de la copie dans le dépôt (supabase/functions/sync-as-grinta), liste d'attente réécrite d'un bloc, compteurs d'id recalés (migration 20261210050000 + à chaque copie), alerte « Copie AS Grinta en échec » dans « À faire », images de badge recopiées dans Petit Filet, photos de profil introuvables remplacées, appli qui ne redemande plus une photo introuvable.
- Vérifié : essai complet sur Postgres local (handler_db_test.ts), tests Deno et Flutter ciblés verts, contrat de sécurité Edge OK.
- Non fait : rien déployé ni lancé en production (migration + déploiement à faire, voir docs/COPIE_AS_GRINTA.md). Pas d'alerte si la fonction ne répond pas du tout.

## Corrections des audits sécurité + design du 26/11/2026 (branche claude/quirky-galileo-lf4ti7)

- Fait : jeton interne signé par fonction et par club (`x-push-signature`, migration 20261208000000) ; alerte e-mail quand un admin réinitialise un autre admin ; plafond de demandes de confirmation par compte ; corps de requête borné (manage-user, stripe-refund) ; lien d'agenda régénérable (migration 20261208010000 + bouton « Changer mon lien ») ; cache du club effacé à la déconnexion ; contrôle gitleaks (`secrets_scan.yml`, `.gitleaks.toml`) ; bouton du bas qui grandit avec le texte ; sous-onglets à 44 px ; Paramètres à 8 px et 760 px max.
- Déployé le 26/11 ; notifications vérifiées par la propriétaire. Suite : migration 20261209000000 qui retire le mot de passe brut `x-push-token` des appels (PR suivante). Décisions restantes : indicateur de chargement, captcha, CORS, variable `CLOUDFLARE_ACCOUNT_ID`, durée des jetons dans le tableau de bord Supabase.
- Non fait volontairement : en-tête d'IP (cf-connecting-ip déjà prioritaire, changer sans vérifier l'infra pourrait bloquer les inscriptions) ; seuils de largeur unifiés (refonte large).

## Audit UX/UI du 25/11/2026 (branche claude/elegant-knuth-jja248)

- Fait : audit écran par écran (211 fichiers lus) → docs/archives/AUDIT_UX_ECRAN_PAR_ECRAN_20261125.md (+ rapports détaillés dans docs/archives/audit_ecrans_20261125/). Corrigé : lots 1-3 partiels (nom du stade non enregistré, « Aucun match » sur erreur réseau, console plateforme qui se vidait, direct : relecture ratée + double but, « Réessayer » sur 6 écrans, erreurs traduites, feuille d'indisponibilité). Composant PfErrorRetry / PfInlineErrorRetry.
- Suite (même jour) : adresse tapée non écrasée au changement d'adversaire/lieu (2 formulaires de match), confirmation avant de changer le dispositif tactique d'un match d'historique, messages « Match annulé/supprimé », confirmation avant l'émission des factures, confirmation avant « Traitée » (alerte de paiement) et avant de donner/retirer le rôle Admin, page « Page introuvable » (adresse inconnue). Accessibilité : bilan de saison au clavier (flèches, Espace, Échap) et sans avance automatique si « réduire les animations » (non couvert par un test), boutons d'en-tête à 44 px, cases de badge de l'armoire focalisables (InkWell). Messages de réussite (saison terminée, joueur retiré/remis/supprimé), nom de saison vide signalé, confirmation « Quitter sans enregistrer ? » à l'ajout au calendrier (non couverte par un test).
- Vérifié : analyze propre, tests verts. Non vérifié : rendu réel (pas de Supabase local ni Docker).
- Reste à faire : décision sur l'indicateur de chargement (PfLoader/PfSkeleton ne dessinent rien, choix assumé) ; confirmation de sortie du formulaire de modification d'un match (match_form_page) ; fermeture du contrôleur du champ « Prénom » juste après la fermeture de la fenêtre (players_registry_page, à confirmer à l'écran) ; accessibilité (clavier sur la composition et l'effectif, boutons +/− de la liste d'attente 34 px, roues de sélection) ; petits textes ; page d'erreur de navigation.

## Session Kyky du 22/11/2026 (branche claude/gallant-babbage-2iz44v)

- Fait : flash au lancement corrigé (copie locale de l'habillage du club relue avant le 1er rendu ; test ajouté). Console gestionnaire : plus de second renouvellement de session concurrent (test ajouté). 3 maquettes dans docs/archives/maquettes/.
- Vérifié : analyze propre, 1497 tests verts. Non vérifié : rendu réel (pas de Supabase local), déconnexion gestionnaire non reproduite.
- Décisions à prendre : docs/archives/KYKY_QUESTIONS.md. Hors lot : docs/archives/KYKY_A_TRAITER.md.
- Outils : Supabase CLI absente, docker sans démon.

## Session Kyky du 23/11/2026 (branche claude/gallant-babbage-2iz44v)

- Fait : habillage Pelouse sur toute l'appli (thème central clair, titres Lora, coque ordinateur avec rail + largeur 1080, bandeaux), captures dans docs/archives/captures/ (téléphone + ordinateur), docs/archives/PR_PELOUSE.md. Palette unique (pas de choix de couleur par club : autre session).
- Serveur local : docker + `supabase start -x studio,imgproxy,edge-runtime,logflare,vector,supavisor` (realtime inclus), données : supabase/demo/club_demo.sql (demoadmin / demojoueur, mot de passe choisi à l'exécution). Build web local : CSP à adapter (voir script de build), Playwright /opt/node-tools.
- Vérifié : analyze propre, tous les tests Flutter verts ; 198 tests SQL rejoués en local (sans écart réel ; écarts = version pgTAP locale et données de démo) ; aucun accès anonyme aux tables/fonctions, RLS partout.
- Non résolu : déconnexion gestionnaire (non reproduite), « Gestion sportive indisponible » sur lien direct quand le temps réel est coupé (docs/archives/KYKY_A_TRAITER.md), remboursement total (Q5).
- Non fait : Edge Functions Stripe non exécutées (edge-runtime non démarré), compositions/live en édition non capturés, migration Riverpod 3, nettoyage poussé (aucun fichier orphelin trouvé).

## Session UI UX Pro Max du 24/11/2026 (branche claude/lucid-cannon-s0z1fc)

- Fait (thème sombre actuel) : bandeau notifications raccourci, alertes rouges lisibles, légende du tableau des stats, onglets sélectionnés d'un seul rouge, fin des fonds gris hérités du thème clair, calendrier limité à 760 px sur ordinateur, titre « Banc (n) » sur toutes les compositions (sauf vidéo), en-tête de match compact partout, état vide + rappel du match avant le coup d'envoi, petits textes (Abonnement, −5 %, Changer ma photo, Convoqués).
- Vérifié : analyze propre, 1514 tests verts, captures locales (téléphone 375 px et ordinateur 1280 px) sur Supabase local + club de démo.
- Essayé puis annulé : marge latérale 16 px (débordements fiche joueur). Les marges restent 8 px (pages communes) ou 16 px (pages codées à la main).
- Live (ajout) : rappel du match avant le coup d'envoi côté coach, libellés « Durée (min) » / « Système », boutons +/− du score plus visibles (zone tactile déjà 48 px, mesurée).
- Live (déroulé testé en local : but, buteur, fin de match) : bandeau « buteur à désigner » remonté sous le score (il était hors écran), confirmations Fin / Recommencer expliquées, bandeau « Compte rendu du match » après la fin, messages d'information en bleu (AppTheme.info) au lieu du rouge des erreurs.
- Non fait : changements de joueurs (glisser-déposer) non testés, texte agrandi, paysage, vrai téléphone ; barre du bas qui reste sur « Calendrier » dans Paramètres.
- Non intégré : aucune PR ouverte (une fusion sur main publie en production).

## Session UI UX Pro Max, 2e lot (24/11/2026, branche claude/lucid-cannon-s0z1fc)

- Fait : calendrier joueur recalé sur le prochain match quand une carte grandit après l'ouverture (vérifié avant/après sur captures) ; consignes de champs non tronquées (helperMaxLines 4 dans le thème) ; « Répète le mot de passe » ; profil sans mention en double ; page Saison réorganisée (Finir la saison secondaire, confirmation rouge) ; « Joueurs de la saison » au lieu d'un 3e « Effectif » ; bascule Manuel/Automatique des badges en rouge.
- Test auth_register M03 : on quitte le champ e-mail avant de chercher le bouton (le focus ramenait la page vers le champ).
- Données de test locales modifiées (match J9 remis au 29/11, match J10 du 02/12 créé) : base locale uniquement.

## Session UI UX Pro Max, audit et lots A à E (24/11/2026, branche claude/lucid-cannon-s0z1fc)

- Audit complet : docs/archives/AUDIT_UX_UI_20261124.md (constats, ce qui est fait, ce qui reste, et pourquoi).
- Nouveau : lib/core/theme/pf_button_styles.dart (le thème peint un dégradé rouge sur TOUT bouton plein : pour une autre couleur, utiliser PfButtonStyles.solid / danger / success, pas `backgroundColor`).
- Règle d'icônes : une seule famille (`_outlined`) ; icône sur les boutons d'action principaux (ajouter, partager, lire, supprimer, valider avec chargement), pas sur Annuler / Modifier / Copier / Enregistrer ordinaire.
- Bandeau notifications : `pushBannerAllowedOn` = Calendrier seulement ; la cloche affiche un point jaune si l'appareil ne reçoit rien.
- Vérifié : analyze propre, 1554 tests verts, captures locales 375 / 1280 / 812 × 375. Non vérifié : vrai téléphone, texte agrandi, mouvement réduit.

## Correctifs du 25/11/2026 (retours iPhone, branche claude/lucid-cannon-s0z1fc)

- Icônes manquantes après une mise à jour (Statistiques, Présent) : la police des icônes ne contient que les icônes de CETTE version ; le service worker la servait depuis l'ancien cache. `web/sw.js` : polices et manifestes d'assets passent maintenant par le réseau d'abord (test de contrat dans test/web/pwa_contract_test.dart). Après la mise en ligne de ce correctif, la mise à jour suivante n'aura plus ce défaut.
- Cartes du calendrier : cloche et crayon dans le bas de la carte (`CalendarCardFooter`), la ligne du haut garde « date • heure • Championnat · J10 ».
- Présent / Absent : fond translucide + icône + texte blanc ; choisi = aplat vert profond / rouge profond, texte blanc (`AppTheme.availabilityInSolid/OutSolid`, contraste testé).
- **Prompt de relais pour la suite du chantier UX/UI : docs/archives/PROMPT_SUITE_UX_UI.md** (ce qui est fait, ce qui reste, outils, pièges).
- Mode de test optionnel : `flutter test --dart-define=PF_TEXT_SCALE=2` (texte agrandi ; non utilisé par la CI). Le balayage à 200 % n'a pas pu être mené à terme (redémarrage du conteneur) : à refaire.

## Règles impératives

1. **Écriture uniquement dans `samihchaa-wq/Application-football-`.** Ne jamais modifier les dépôts, données, sites ni bases Supabase d'AS Grinta original ou de Carte soirée. Le dépôt AS Grinta peut être consulté en lecture seule pour comparer ses fonctionnalités et son interface.
2. **Dépôt commercial PUBLIC maintenu** (choix explicite B). Ne pas modifier sa visibilité ni republier de données personnelles / secrets dans les PR et issues.
3. **Supabase commercial `jvxkhgdopslctpcjrhzw` : lecture seule par défaut.** Aucune migration, écriture, déploiement de fonctions, création de comptes tests distants, changement de secret, publication ou paiement sans accord distinct du propriétaire. Ne jamais lancer de commandes de suppression de schéma à l'aveugle, en particulier **`DROP SCHEMA install_tmp CASCADE`**, instruction obsolète et dangereuse.
4. Migrations déjà appliquées **immuables** ; chaque correction SQL doit être une nouvelle migration à identifiant unique, compatible avec le registre des migrations de la base commerciale.
5. Fusion de PR uniquement après revue des risques, absence de conflit et contrôles GitHub **verts sur le SHA exact**. Toute CI incomplète, échouée ou en cours bloque la fusion. **Attention : chaque push sur `main` (dont une fusion) déclenche `.github/workflows/auto_release_commercial.yml`, qui, après gardes et CI, peut lancer sauvegarde commerciale, migrations Supabase et publication Cloudflare.** Cela vaut aussi pour une PR de documentation ; l'autorisation d'intégrer ne doit pas être confondue avec l'autorisation d'intervenir sur la production. Sans validation explicite du lot et de ses conséquences, conserver les PR ouvertes.
6. Aucune dépense ou souscription sans annonce du prix et accord préalable. Réponses françaises, directes ; distinguer : documenté, développé, CI validée, testé réellement, déployé.

## Produit — décisions validées

Nom commercial **Petit Filet** (précédemment « Lucarne », changement intégré par PR #65). Application multiclub de football **à 11**, avec identité et maillots indépendants pour chaque club, « Homme du match » et emojis de badges préservés, objectif mai 2027. Tarif décidé le 18/11/2026 : **forfait de 79 € par club et par an**. Les paiements et les opérations commerciales restent à arbitrer.

**Décisions prioritaires nouvelles du 13/11 :**

- Issue [#66](https://github.com/samihchaa-wq/Application-football-/issues/66) : rendre les fonctions optionnelles héritées d'AS Grinta réellement réglables/désactivables par club, avec application côté serveur et conservation de l'historique.
- Issue [#67](https://github.com/samihchaa-wq/Application-football-/issues/67) : choisir des couleurs distinctes **joueurs et gardiens** pour chaque tenue, et afficher correctement ces couleurs avant, pendant et après chaque match, y compris en vidéo et historique.
- Issue [#68](https://github.com/samihchaa-wq/Application-football-/issues/68), PR [#105](https://github.com/samihchaa-wq/Application-football-/pull/105) : **aucun +1 automatique en liste d'attente** ; seuls les administrateurs utilisent +/−. La migration `20261116000000` avait réactivé les crédits au coup d'envoi. La PR #105 prépare une **nouvelle migration corrective**, sans remise à zéro des compteurs. **Le cron reste actif sur Supabase commercial tant que la nouvelle migration n'est pas appliquée avec autorisation distincte**. Voir [le diagnostic](changes/waitlist-admin-only-correctif-20261113.md).
- Issue [#70](https://github.com/samihchaa-wq/Application-football-/issues/70), PR [#72](https://github.com/samihchaa-wq/Application-football-/pull/72) : retrouver **exactement** l'Administration récente d'AS Grinta sur Petit Filet, hors adaptations obligatoires de sécurité multiclub. La PR est en validation Flutter/QA.
- Issue [#71](https://github.com/samihchaa-wq/Application-football-/issues/71) : **supprimer toute inscription « AS Grinta » des tribunes/public** de la vidéo de composition, sans ajouter de texte remplaçant ; traiter `stade.mp4`, `stade-720.mp4` et le poster `stade.jpg`. Pas encore traité dans les médias.

## Intégrations vérifiées pendant le 13/11

Fusionnées : #65 (nom Petit Filet), #33 (tests de charge fiables), #44 (garde migrations et conventions), #62/#64 (journal et indicateurs agents), #26 (registre QA), #29 (tableau de pilotage), #34 (identité), #35 (stratégie). Elles rejoignent les PR métier #23–#25, #46–#52 et #55–#60 précédemment fusionnées. **Les noms/références présents dans des documents datés sont historiques et non un état de production.**

Restent à vérifier sur GitHub avant intégration : PR #69 (+1 manuel), #72 (écran Administration), #36 (juridique) ainsi que les documents historiques #30/#31/#41/#53. **Ne pas considérer cette liste exhaustive après cette date : interroger GitHub.**

## GO/NO-GO et coordination

- **P0** : séparation réelle des clubs A/B avec permissions admin/RPC/RLS/Storage/Edge, contrôle d'un admin suspendu, sécurité des sauvegardes, restauration DB + objets Storage, RGPD/consentement.
- **P1** : tests smartphone/PWA, fiabilité des notifications et des e-mails, cohérence maillots, compositions et gestion des saisons ; vérifier la désactivation serveur des modules.
- **P2** : pilote volontaires, documents juridiques relus (SIRET, identité de l'éditeur), disponibilité de la marque et du domaine, paiement, hébergement adapté sans dépenses non autorisées.
- Site de test GitHub Pages existant ; la publication Cloudflare peut être déclenchée manuellement ou **automatiquement par le workflow de sortie sur chaque push `main`**, après contrôles. Vérifier les conséquences avant toute fusion, même documentaire.
- Les cinq automatisations de coordination couvrent les neuf missions M01–M09 ; utiliser `docs/CHANTIER.md` et les PR/issues pour communiquer. Ne pas déclarer « fait » sans résultat vérifiable.

**Ce document ne vaut ni autorisation de déploiement ni certification du lancement.**

## Outils Claude (session du 21/11/2026)

- Fusionné (PR #215) : Graphify (carte du code), caveman (style concis), Chrome DevTools MCP, compétences Supabase, grill-me, web-design-guidelines, ui-ux-pro-max. Publication automatique qui a suivi : verte.
- En attente de fusion (PR #216) : VibeSec, agent `eclaireur` (Haiku), sommaire `docs/INDEX.md`, cette section.
- Environnement cloud « Application-football » : installe Graphify et construit la carte au démarrage. À choisir à l'ouverture d'une session.
- Écartés après examen : Vercel (appli sur Cloudflare), Oh My Claude Code (trop lourd), claude-mem et Olmind (mémoire perdue dans le cloud, ou source invérifiable), Find Skills (installe sans relecture), anti-ai-slop/hallmark (sites web neufs, pas Flutter).
- **À faire ensuite, à la demande de la personne qui pilote** : chercher d'autres compétences utiles à Petit Filet (Flutter, direction artistique, accessibilité, fonctionnalités d'appli sportive). Les lire avant installation, en recommander peu, éviter les doublons avec l'existant.

## 23/11/2026 — Habillage « Nuit » (sombre) — état
- Pelouse (PR #221) est en ligne mais jugé décevant. Kyky supprimé (agent retiré).
- Branche `claude/gallant-babbage-2iz44v` : thème sombre « Nuit » (fond nuit, rouge/ambre, titres Oswald fins), cartes en billets (liseré + dégradé selon le type de match), relief, bouton en volume, barre du bas flottante, bandeaux fins, cartes Effectif/Composition compactées.
- Captures : `docs/archives/captures_nuit/`. Maquettes : `docs/archives/maquettes_v2/`.
- Vérifié : 1501 tests, analyse, formatage, rendu web local (téléphone + ordinateur) pour Calendrier, Prochain match, Match terminé, Statistiques, Effectif, Profil, Paramètres, Notifications, Liste d'attente, Armoire.
- Pas vérifié : vrai téléphone ; direct, compositions en édition, écrans légaux et connexion en style sombre.
- Pas fait : halo/bandes de fond (risque de page « fantôme » aux transitions), PR du thème Nuit (à demander par la propriétaire), Riverpod 3, test réseau/charge, bug déconnexion gestionnaire non reproduit.

## 23/11/2026 (soir) — Audit de préparation + correctif (branche `claude/festive-tesla-mluqsd`)
- Audit : analyse propre, tests verts, base en ligne à jour (81/81), cloisonnement vérifié en lecture seule (règle restrictive par club sur les tables, fonctions privilégiées toutes sous rôle cloisonné ou relues). Le garde-fou automatique existe déjà (test club_isolation + security_definer_exposure) : rien à ajouter.
- Corrigé : « Gestion sportive indisponible » pendant chaque relecture des réglages (reprise, notification, actualisation). Test ajouté, 1 504 tests verts. Non vérifié sur vrai téléphone.
- Réglé le 23/11 au soir : petitfilet.fr et www.petitfilet.fr (http et https) renvoient en 301 vers https://app.petitfilet.fr/ (règle de redirection Cloudflare « petitfilet.fr vers l'appli », vérifiée). L'appli reste sur app.petitfilet.fr.
- Constats non traités : balise de statistiques Cloudflare bloquée par la CSP ; robots.txt renvoie la page de l'appli ; ~4 Mo au premier chargement.
- Bloquants vente inchangés : identité éditeur/SIRET vides dans les textes légaux, aucun paiement ni événement Stripe jamais reçu en production, aucun essai sur vrai téléphone, restauration des photos jamais prouvée (#91), protection de main (#45) non vérifiée.

## 24/11/2026 — Audit, 2e passe (hors légal, paiement test, téléphone)
- Production (lecture seule) : seul club = **FC Démo** (aucun club client). 16 tâches planifiées, 0 échec sur 7 j. Aucun accès anonyme (tables, fonctions, fichiers). Aucun secret dans l'historique du dépôt public (838 commits). Fonctions sans connexion relues (account-email, calendar-feed) : limites de fréquence, jetons comparés en temps constant, pas de fuite d'existence de compte.
- Local (copie + club démo, appli construite) : 33 écrans admin + 18 joueur, 0 erreur appli/serveur ; 320 px correct. 1 bouton sans nom (Profil), boutons « Afficher le menu » indiscernables au lecteur d'écran.
- Corrigé sur cette branche : exercice de restauration (échouait car un seul club ; la restauration elle-même est bonne : 130 tables, 3 822 lignes, 6 s) ; surveillance horaire du site et du service de connexion (avant : base seulement).
- Ouvert : remise à zéro de la démo échoue chaque nuit (secret GitHub `DEMO_PASSWORD` absent) ; iPhones abonnés avec l'ancienne clé push → échec 400 « VapidPkHashMismatch » à chaque envoi tant qu'ils n'ont pas rouvert l'appli (classé « permanent », abonnement gardé) ; 1re ouverture 8 s en bonne 4G, 22 s en réseau faible (2-3 s ensuite) ; rapports d'erreur perdus pour un compte sans club (club_isolation sur client_incident_log) ; get_club_rules ~90 ms à chaque ouverture.
- Corrigé ensuite sur la même branche : abonnement push refusé pour mauvaise clé → retiré (le téléphone se réabonne à l'ouverture) ; compte sans club → incident ignoré sans erreur (migration 20261205000000, test pgTAP) ; get_club_rules en une requête (31 ms → 1 ms en local, résultat identique ; migration 20261205010000) ; accessibilité (date de naissance, « Actions pour <nom> ») ; robots.txt ; balise mobile-web-app-capable ; préchargement de main.dart.js et flutter_bootstrap.js (gain local 0,6 s, à mesurer en production) ; message de chargement lent rassurant à 15 s, « Recharger » seulement à 45 s.
- Écarté après mesure : découper le code (Flutter + Dart = 2/3 du poids, gain ~1 s sur 19 en réseau faible).
- Suite pgTAP complète rejouée en local : écarts = version pgTAP locale (codes d'erreur corrects, texte attendu différent) et données de démo ; aucun fichier en échec ne touche aux fonctions modifiées. La CI fait foi.
- Reste à la propriétaire : secret GitHub DEMO_PASSWORD ; Web Analytics Cloudflare (couper, ou l'autoriser dans la CSP) ; Riverpod 3 et mises à jour majeures (go_router, share_plus, connectivity_plus) = chantier séparé.

## 24/11/2026 — Audit, 3e passe (parcours complets en local, PR #231)
- Testé de bout en bout sur copie locale (fonctions lancées avec Deno, e-mails capturés par un faux service) : inscription (cas d'erreur clairs ; e-mail obligatoire ; limites de fréquence ; code d'invitation non devinable), confirmation d'e-mail (2e compte même adresse refusé), mot de passe oublié (seulement compte validé), validation par l'admin, 1re connexion, photo (« Autre » ; « Type joueur » exige un PNG détouré), export « mes données » (rien d'un autre membre), suppression de compte, réponse Présent/Absent vue par l'admin, version ordinateur 1280/1920 px.
- Corrigé : fuite par le temps de réponse de « mot de passe oublié » (envoi après la réponse) ; inscription sans preuve de consentement possible si profil hors du club annoncé (échoue et supprime) ; noms complets dans « En attente » ; écran admin d'un match rafraîchi en direct sur signal sportif ; en-têtes de statistiques nommés ; « Cet appareil » dans le bandeau ; Permissions-Policy ; versions épinglées des types Edge Runtime.
- Non testé de bout en bout : le direct (exige réponses, convocations, compo publiée) ; e-mails réels via Brevo ; vrai téléphone.
- Base locale : `private.local_default_club` capte les inscriptions (normal en local, absent en production — vérifié).

## 24/11/2026 — Audit, 4e passe (après-match, saison, démo — PR #236)
- Testé en local : points des pronostics (serveur = écran, au centime) ; liste d'attente ; armoire à badges ; fin de saison puis bilan (calculé par la tâche de 5 min, bouton « Ma saison » ensuite) ; création de la saison suivante ; création d'un match ; indisponibilité (le joueur passe absent sur le match couvert) ; poste de contrôle.
- Corrigé : pronostic fermé d'un match fini/annulé (« le Live est ouvert » était faux) ; dates des confrontations coupées ; nom de nouvelle saison déjà pris (refus serveur) ; refus de fin de saison expliqués (24 h de correction, matchs restants) ; bandeau notifications sur poste de contrôle / bilan / connexion ; calendrier admin montrant les autres saisons après une mise à jour en direct ; noms longs coupés au milieu d'un mot ; adversaires de la démo en double (vérifié en ligne : 6 doublons, corrigé à la prochaine remise à zéro nocturne).
- Copie locale instable : chaque redémarrage du poste coupe Docker (relancer `dockerd`, puis `docker start` de la base ; si le réseau manque, refaire `supabase stop/start`).

## 25/11/2026 — Audit complet, phases 0 à 9 (branche claude/fervent-gauss-x6ef5m, PR #248)

- Rapport : docs/archives/AUDIT_COMPLET_20261125.md (plan : docs/archives/PLAN_AUDIT_COMPLET_20261125.md). Verdict : aucun problème bloquant ni de sécurité grave ; une correction faite, des décisions en attente.
- Fait : paiement carte sans double paiement (migration 20261206010000, page Stripe 32 min) ; 3 tests Stripe ajoutés ; contrôle CI contre deux migrations au même numéro ; 3 liens de docs réparés.
- Attend ton accord (touche la base, les paiements ou ce que voit l'utilisateur) : lot de nettoyage de base (4 index en double, `grinta_sync.ping`, 4 fonctions inutilisées, contrainte `push_notification_log_kind_check`, adresses d'images de badges) ; barre d'état iPhone ; orientation du manifeste ; fichier mort `email_verification_panel.dart`.
- Décisions : dépôt GitHub **public** (sauvegardes chiffrées en artefacts publics 90 jours, rapports d'audit publics) : stockage privé des sauvegardes ? ; Stripe jamais essayé de bout en bout (clé secrète absente d'ici) ; `docs/HANDOFF` ne doit plus dire « dépôt privé ».
- Non vérifié : écrans connectés (pas de compte de test), tests de base pgTAP (CI seulement), vrai téléphone, auth de production (mots de passe compromis, limites), restauration des photos (#91).
- Piège : un deuxième club (AS Grinta) est apparu en production le 25/11 ; les nombres « 1 club / 21 profils » des premières mesures étaient ceux de la démo.

## Espace « Licence » (25/11/2026, branche claude/blissful-dijkstra-so3qo6)

- Fait : Plus → Club · admin → « Licence » (/admin/licence) : case « Licence » par joueur, bouton « Ajouter une dépense » (nom libre, renommable, supprimable) avec une case par joueur, filtre impayés. Pas de PDF.
- Base : migration 20261207000000_licences_joueurs.sql (3 tables réservées aux admins). **Non appliquée** : à faire avec l accord du propriétaire (règle 3). Non testée contre une vraie base.
