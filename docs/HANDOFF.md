# Relais entre assistants : Petit Filet

État au 30 décembre 2026. Ce qui fait foi : la branche `main`, les demandes de fusion ouvertes et la base en ligne. Tout l'historique d'avant est dans l'[ancien relais](archives/HANDOFF_20261228.md), les pièges techniques dans [règles techniques](regles-techniques.md), les décisions de Samih dans `AGENTS.md`.

## Où on en est

- **Nouveau design en ligne pour tout le monde** : « Démo 11 », AS Grinta, les futurs clubs et les visiteurs (PR #660 puis #664, commit `385327a9`, en ligne le 28 décembre à 3 h 15, 277 migrations). Le [bilan](refonte/controle-660/bilan-27-decembre.md) dit ce qui a été vérifié et ce qui ne l'a pas été.
- **Compteur de jours sur l'appli** : parti de zéro le 28 décembre pour tout le monde.
- **Textes légaux** : pas d'e-mail aux membres, l'appli demande à chacun d'accepter à l'ouverture.
- **Pelouse de l'accueil** (PR #665, fusionnée le 28 décembre) : le traceur avance à la vraie vitesse sur les sept jours avant l'ouverture et ferme le cercle quand la convocation part ; la date redevient nette dès que le téléphone suit. Essai : `test/web/pelouse_reste.cjs`. Mise en ligne pas encore vérifiée ici.

## Photos des joueurs (29 décembre, branche `claude/affectionate-babbage-i5mk23`)

- **Fait** : trois choix pour l'administrateur (une seule photo, une par maillot, maillot dessiné) et nouvelle couronne, qui sert de patron au cadrage. Règles : [règles de fonctionnement](regles-metier.md).
- **Migration `20261229100000`** : pas appliquée en ligne. À la mise en ligne, tous les clubs passent sur « Une seule photo » : le maillot dessiné disparaît jusqu'à ce que l'administrateur le choisisse.
- **Attend Samih** : son avis sur les images, puis « fusionne ».

## Nouveaux avatars (30 décembre, branche `claude/eager-volta-0k2jlx`)

**Demande de Samih** : garder les mêmes fonctions, mais refaire corps, têtes, mouvements et ballon. Copier le **style** de son image, pas le personnage : « un visage simplifié et un corps cohérent mais ultra bien fini ». Personnaliser davantage tête, coupe, barbe, lunettes, yeux, forme du visage. « Du pur réalisme » pour le ballon et les mouvements.

- **Refusés** : le premier essai (« très loin »), les visages modelés à la main (« immonde »), puis l'idée de visages très détaillés, avec plis et peau réaliste (« Oula pas du tout. Reste simple mais expressif »). Ne pas y revenir.
- **Son avis sur les huit joueurs** : « Ça me plaît », mais des visages sans expression, « on dirait des robots morts ». Il précise : la vie « pas dans le mouvement mais dans le visage ».
- **Montré, sans réponse encore** : les mêmes huit joueurs et joueuses inventés, en 3D, avec chacun son expression, tenue même à l'arrêt : regard tourné vers celui qui regarde, sourcils inégaux, bouche franche, peau lisse. Seul mouvement ajouté au visage : un clignement de temps en temps. À voir sur la [page privée de Samih](https://claude.ai/artifact/FuhYvVDhnE5bCFkBEWKeb6). Aucun fichier de l'appli n'a changé.
- **Méthode** : dessins puis volumes faits ici par deux modèles libres (FLUX.2 klein 4B, licence Apache 2.0 ; TripoSG, licence MIT), nettoyés ensuite par calcul. Coupes et barbes entièrement calculées. Yeux, paupières, sourcils et bouche sont des formes simples que l'on déplace : une expression tient en une ligne de réglages, et elle suit la forme du visage, la barbe et les lunettes. Aucun module à acheter, rien d'envoyé dehors.
- **Pour reprendre** : tout l'atelier est rangé à côté de la page, dans `sources.json` (programmes, mode d'emploi en tête) et `matieres.json` (volumes et dessins).
- **Vérifié en photos** : les huit joueurs avec leur expression, de face, de trois quarts et de profil ; page de 320 à 1600 points de large ; sans 3D, elle montre des photos ; aucune erreur, aucune demande vers l'extérieur.
- **Pas vérifié** : un vrai téléphone ; les expressions avec les autres formes d'yeux, de bouche et de visage que celles des huit joueurs.
- **Reste, après accord** : 1. brancher toute la personnalisation (il manque trois coupes : Court, Crête, Bandeau) ; 2. jonglage, brésilienne et gestes avec ce corps ; 3. une version légère pour l'accueil, car un joueur pèse ici environ 100 000 triangles. À savoir : bras très écartés, la manche tire encore sur le maillot ; à refaire avant les mouvements.
- **Vrais gestes** : le [pack gratuit d'Anderson Rohr](https://andersonrohr.gumroad.com/l/mocap_pack5) contient 21 mouvements de foot relevés sur un joueur, dont 3 de jonglage. Usage commercial permis, revente et redistribution interdites : ne jamais déposer ses fichiers bruts dans ce dépôt public. Il demande un e-mail, donc c'est Samih qui le télécharge. Pas encore essayé.
- **Attend Samih** : son avis sur ces visages. Aucun code d'appli avant son accord.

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
