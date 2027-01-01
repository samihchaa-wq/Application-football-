# Relais entre assistants : Petit Filet

État au 1er janvier 2027. Ce qui fait foi : la branche `main`, les demandes de fusion ouvertes et la base en ligne. Tout l'historique d'avant est dans l'[ancien relais](archives/HANDOFF_20261228.md), les pièges techniques dans [règles techniques](regles-techniques.md), les décisions de Samih dans `AGENTS.md`.

## Où on en est

- **Nouveau design en ligne pour tout le monde** : « Démo 11 », AS Grinta, les futurs clubs et les visiteurs (PR #660 puis #664, commit `385327a9`, en ligne le 28 décembre à 3 h 15, 277 migrations). Le [bilan](refonte/controle-660/bilan-27-decembre.md) dit ce qui a été vérifié et ce qui ne l'a pas été.
- **Compteur de jours sur l'appli** : parti de zéro le 28 décembre pour tout le monde.
- **Textes légaux** : pas d'e-mail aux membres, l'appli demande à chacun d'accepter à l'ouverture.
- **Pelouse de l'accueil** (PR #665, fusionnée le 28 décembre) : le traceur avance à la vraie vitesse sur les sept jours avant l'ouverture et ferme le cercle quand la convocation part ; la date redevient nette dès que le téléphone suit. Essai : `test/web/pelouse_reste.cjs`. Mise en ligne pas encore vérifiée ici.

## Retouches du 1er janvier (branche `claude/eager-volta-0k2jlx`)

- **Fait**, « Ok » de Samih pour la mise en ligne : ballon et crampon séparés au milieu du joueur, avec un contour fin ; dernières rencontres (match et pronos) à cinq sur une ligne, date en chiffres, sans le mot du résultat. Règles dans `AGENTS.md`.
- **Fait en base**, à la demande de Samih : badge « Triple passe » retiré à deux joueurs qui n'ont jamais fait trois passes dans un match. Il était revenu par la copie automatique de l'ancienne appli, arrêtée depuis le 28 décembre.

## Récap du 20 au 31 décembre (1er janvier, branche `claude/recap-20-31-decembre`)

- **Décision de Samih** : ouverture automatique du 20 décembre à 12 h au 31 décembre à 23 h 59, « Ouvrir dès maintenant » gardé. Première fois : décembre 2027. Un récap 2026 ouvert à la main reste ouvert jusqu'à sa fermeture, ou jusqu'au 20 décembre 2027. Règles : [règles de fonctionnement](regles-metier.md).
- **Migration `20270101180000`** : pas appliquée en ligne.
- **Même branche, à sa demande** : le Ballon d'or réglé en un seul bloc (interrupteur, « Catégories et nominés », « Vote ») ; « Identité et maillots » retiré de « Réglages du club », déjà présent une page avant ; cercle vert autour de son joueur retiré de l'accueil.
- **Attend Samih** : « fusionne ».

## Photos des joueurs (29 décembre, branche `claude/affectionate-babbage-i5mk23`)

- **Fait** : trois choix pour l'administrateur (une seule photo, une par maillot, maillot dessiné) et nouvelle couronne, qui sert de patron au cadrage. Règles : [règles de fonctionnement](regles-metier.md).
- **Migration `20261229100000`** : pas appliquée en ligne. À la mise en ligne, tous les clubs passent sur « Une seule photo » : le maillot dessiné disparaît jusqu'à ce que l'administrateur le choisisse.
- **Attend Samih** : son avis sur les images, puis « fusionne ».

## Nouveaux avatars (31 décembre et 1er janvier, PR #682, branche `claude/eager-volta-0k2jlx`)

**Demande de Samih** : garder les mêmes fonctions, mais refaire corps, têtes, mouvements et ballon, avec beaucoup plus de choix. Conception, règles et mesures : [nouveaux avatars](refonte/nouveaux-avatars.md). Refaire ou modifier : [le personnage, ses sources](refonte/sources/avatars/LISEZ-MOI.md).

- **Fait** : « Mon avatar », l'accueil et le Profil ont le même nouveau personnage. L'ancien, ses gestes, ses maquettes et ses essais ont quitté le dépôt (« Il faudra aussi jeter ce qui ne sert plus »).
- **Montré à Samih** : l'image avant / après, et une [page où l'accueil bouge](https://claude.ai/artifact/6suvgwToYVsqXc3fvWADWK) avec le nombre d'images par seconde. L'ancienne [page d'essai](https://claude.ai/artifact/FuhYvVDhnE5bCFkBEWKeb6) garde les matières premières et l'atelier.
- **En ligne** depuis le 1er janvier à 2 h 42, migration `20261231180000` comprise, après le « oui » de Samih. Vérifié : les fichiers du site, les 283 migrations, les avatars déjà faits gardés.
- **Pas vérifié** : un vrai téléphone sur l'accueil.
- **Attend Samih** : l'essai « plus beau » de la brésilienne (ombres, lumière, pelouse). Son « Avant / Après » est sur la page où l'accueil bouge. Code : le commit `07fb9224`, annulé juste après pour ne pas partir en ligne sans son « oui » ; le reprendre, c'est annuler cette annulation. Ensuite, une étape à la fois : les attitudes, puis les plis du maillot.
- **Plus tard** : retirer de la base les anciennes colonnes et les trois anciennes fonctions des avatars, quand plus aucun téléphone n'a la version d'avant. Nouvelle migration, avec accord.
- **À proposer** : les maquettes des écrans (`docs/refonte`, 40 Mo) ont fini de servir de modèle ; deux d'entre elles, l'accueil et le Profil, montrent encore l'ancien personnage.
- **Ses mots, à garder** : « ultra réalistes », « naturel et cohérent, pas découpé mais fluide » ; seulement ce qui se fait vraiment dans une brésilienne ; « de face le visage est juste incroyable », ne plus y toucher. Refusés : cheveux en « boudins » ou en « casques playmobil », poils « en pack », barbes « que personne n'a ».
- **Vrais gestes, si besoin un jour** : le [pack gratuit d'Anderson Rohr](https://andersonrohr.gumroad.com/l/mocap_pack5) contient 21 mouvements de foot relevés sur un joueur. Redistribution interdite : jamais ses fichiers bruts dans ce dépôt public. Il demande un e-mail, donc c'est Samih qui le télécharge.

## Essai « touche à tout » du 28 décembre (PR #667)

- **Fait** : deux défauts corrigés avec leur essai (limite de l'effectif, ancien lien du direct). Détail : [résultats](essais/touche-a-tout-resultats.md).
- **Attend Samih** : « Remettre le match », « Reprendre le Live », texte de la question « Mi-temps ». Photos avant / après montrées dans la conversation.
- **Reste** : la liste « Pas essayé » de la même note.

## Essai « la foule » (28 décembre 2026, branche `claude/great-dirac-uy6i5s`)

- **Résultats** : [la foule, palier par palier](essais/foule-resultats.md). Copie locale seulement.
- **Corrigé** : réponses en masse d'un gros club et rafale d'annonces (migration `20261228120000`, pas appliquée en ligne) ; direct relu une fois par but au lieu de trois ; fiche d'un joueur de plus de 175 matchs ; historique importé au-delà de 1 000 matchs ; dessin de l'accueil allégé quand l'appareil peine.
- **Reste** : aucune fusion sans le mot « fusionne ». Juger la fluidité à 30 joueurs sur un vieux téléphone. Formule Supabase vérifiée le 28 décembre : **Pro**. Direct : 10 000 connexions et 2 500 annonces par seconde au plus, avec ou sans plafond de dépenses ; 500 connexions en même temps comprises dans le prix, puis 10 $ par tranche de 1 000.

## Ordre des étapes, décidé par Samih

1. Essai complet sur « Démo 11 », au téléphone, par Samih. En cours.
2. Grand tri du dépôt. Voir plus bas.
3. Refaire les badges « par défaut ». Images montrées avant.
4. Trois essais dans d'autres conversations d'IA (faux hacker, fausse foule, touche-à-tout), sur une copie locale avec de faux clubs : [consignes](essais/README.md). Dépôt public : ne décrire une faille nulle part ici avant qu'elle soit corrigée et en ligne.
5. Le tour des sites qui servent à l'appli : regarder et proposer, ne rien changer ni acheter sans accord.
6. Supprimer l'ancien design. Fait dans le code, à la demande de Samih le 28 décembre ; reste la colonne dans la base. Voir plus bas.
7. Adapter l'appli aux ordinateurs. Avancé à la demande de Samih : voir plus bas.
8. La page vitrine, en dernier.

## Ancien design supprimé du code (28 décembre)

- **Fait** : l'appli n'a plus qu'un dessin. L'interrupteur `NouveauDesign`, les anciens écrans, leurs pièces et leurs essais sont partis. Les écrans ne changent pas : 598 photos prises avant et après, identiques. Appli construite ouverte sur une copie locale avec un faux club (visiteur, joueur, coach).
- **Parti aussi** : les trois fonctions qui n'existaient que dans l'ancien dessin (accord de Samih) ; la vidéo filmée du stade, sa page `web/test-video` et ses outils (le film de la composition est dessiné) ; la police Oswald dans l'appli. Oswald Bold et Medium restent servies : la page « Découvrir » s'en sert.
- **Retour en arrière** : annuler la fusion de la demande, puis laisser publier. L'interrupteur par club ne ramène plus l'ancien dessin. Rien n'a changé dans la base.
- **Reste à faire, plus tard** : retirer la colonne `clubs.nouveau_design` avec ce qui la lit (`private.club_rule`, `private.club_module_enabled`, `get_club_rules`, `get_club_modules`, les déclencheurs sur `clubs`, les essais de la base). Attendre que plus aucun téléphone n'ait une version d'avant : l'ancienne version lit encore la colonne. Nouvelle migration, avec accord.
- **À regarder un jour** : `/admin/matches` et `/players` s'ouvrent seulement par leur adresse, aucun bouton n'y mène. Gardées, faute de certitude. Le bilan de saison ouvert directement par son adresse : la croix ne mène nulle part (déjà vrai avant).

## Ordinateurs et tablettes (28 décembre 2026, branche `claude/inspiring-fermat-7rbkmt`)

**Demande de Samih** : une vraie mise en page sur grand écran, sans rien changer au téléphone. Proposition en images acceptée (« ok, code la proposition sur tous les écrans »). Une seule PR, à fusionner seulement quand Samih écrit « fusionne ».

- **Règle** : dans `AGENTS.md`, partie Interface. Mesures dans `lib/core/nuit/nuit_place.dart`.
- **Fait** : menu à gauche, deux colonnes sur la fiche de match (compo, live, effectif, compte rendu), calendrier, stats, paramètres et formulaires ; fenêtres au milieu ; survol ; à la souris un joueur se glisse tout de suite (au doigt, toujours l'appui long) ; Échap ferme les fenêtres, le récap et la cérémonie.
- **Vérifié sur une copie locale avec un faux club** : 768, 1180, 1280, 1440 et 1920 de large, live complet à la souris, fenêtre rétrécie puis agrandie pendant un live. Les 557 photos du téléphone sont identiques avant et après.
- **Pas vérifié** : une vraie tablette, Safari et Firefox.

## Grand tri du 28 décembre

- **Fait** : 22 sujets fermés, 10 vieux automatismes sans fichier retirés, vieilles photos et captures effacées, notes de lancement rangées dans `docs/archives/`. L'ancienne adresse GitHub Pages renvoie vers `app.petitfilet.fr` (vérifié).
- **Gardé exprès** : les sujets #39 (juridique) et #42 (la mesure des tâches planifiées du test de charge peut échouer sans le dire) ; les aides Superpowers en double, faute de savoir si le second compte a l'extension.
- **Copie de l'ancienne appli AS Grinta : arrêtée pour de bon.** Vérifié avant, en lecture seule : les 27 tables principales comparées ligne à ligne, aucune donnée manquante ; les seuls écarts sont des arrondis, des cotes recalculées et des changements faits depuis dans Petit Filet. Pas recopiés, volontairement : abonnements à l'agenda et aux notifications, journaux techniques. Les images de badges et photos de maillots sont toutes là. Procédure d'origine : [archive](archives/COPIE_AS_GRINTA.md).
- **Ancienne appli AS Grinta supprimée par Samih le 28 décembre** : projet Supabase, dépôt et site, vérifié. Il ne reste que Petit Filet.
- **À contrôler après la publication du tri** : la fonction `sync-as-grinta` ne doit plus être en ligne (Samih l'a supprimée, mais la publication de la PR #665 peut l'avoir remise).

## Reste ouvert, côté Samih

- Double vérification à activer sur GitHub, Supabase, Stripe, OVH et Brevo.
- Vérifier que contact@petitfilet.fr reçoit bien, puis changer l'adresse des factures.
- Stripe : vérification d'identité, SIRET, événement `refund.failed`, coordonnées publiques. Jamais essayé pour de vrai.
- Cloudflare : SSL/TLS « Full (strict) » et TLS 1.2 au minimum.
- Noter la date de fin des jetons Cloudflare et Supabase : publications et sauvegardes en dépendent.
- Surveillance extérieure du site. Brevo gratuit : 300 e-mails par jour.
- Images Supabase : quota mensuel dépassé jusqu'au 11 janvier, plafond de dépenses gardé (décision du 23 décembre). L'appli n'appelle plus ce service.
- Relevés faits les 22 et 23 décembre, pas revérifiés depuis.

## Limites connues

- Tous les clubs à l'heure de Paris ; un seul match par jour et par club ; deux joueurs aux mêmes prénom et nom sont fusionnés dans « Toutes » (donner un surnom).
- Pas vérifié : tour complet sur un vrai iPhone, Firefox, lecteur d'écran réel, page de paiement Stripe.

## Règles impératives

1. Écrire uniquement dans `samihchaa-wq/Application-football-`. Jamais dans l'ancienne appli AS Grinta ni dans Carte soirée, sauf accord explicite de Samih.
2. Dépôt **public** : ni donnée personnelle, ni secret, ni faille non corrigée, nulle part.
3. Base commerciale `jvxkhgdopslctpcjrhzw` : lecture seule sans accord.
4. Migrations appliquées immuables ; toute correction est une nouvelle migration.
5. Fusion seulement après le « oui » de Samih, contrôles verts, et jamais pendant une publication : chaque fusion sur `main` publie (sauf si elle ne touche que `docs/`, `.claude/` et les `.md`).
6. Aucune dépense sans annonce du prix et accord.
