# Relais entre assistants : Petit Filet

État au 31 décembre 2026. Ce qui fait foi : la branche `main`, les demandes de fusion ouvertes et la base en ligne. Tout l'historique d'avant est dans l'[ancien relais](archives/HANDOFF_20261228.md), les pièges techniques dans [règles techniques](regles-techniques.md), les décisions de Samih dans `AGENTS.md`.

## Où on en est

- **Nouveau design en ligne pour tout le monde** : « Démo 11 », AS Grinta, les futurs clubs et les visiteurs (PR #660 puis #664, commit `385327a9`, en ligne le 28 décembre à 3 h 15, 277 migrations). Le [bilan](refonte/controle-660/bilan-27-decembre.md) dit ce qui a été vérifié et ce qui ne l'a pas été.
- **Compteur de jours sur l'appli** : parti de zéro le 28 décembre pour tout le monde.
- **Textes légaux** : pas d'e-mail aux membres, l'appli demande à chacun d'accepter à l'ouverture.
- **Pelouse de l'accueil** (PR #665, fusionnée le 28 décembre) : le traceur avance à la vraie vitesse sur les sept jours avant l'ouverture et ferme le cercle quand la convocation part ; la date redevient nette dès que le téléphone suit. Essai : `test/web/pelouse_reste.cjs`. Mise en ligne pas encore vérifiée ici.

## Photos des joueurs (29 décembre, branche `claude/affectionate-babbage-i5mk23`)

- **Fait** : trois choix pour l'administrateur (une seule photo, une par maillot, maillot dessiné) et nouvelle couronne, qui sert de patron au cadrage. Règles : [règles de fonctionnement](regles-metier.md).
- **Migration `20261229100000`** : pas appliquée en ligne. À la mise en ligne, tous les clubs passent sur « Une seule photo » : le maillot dessiné disparaît jusqu'à ce que l'administrateur le choisisse.
- **Attend Samih** : son avis sur les images, puis « fusionne ».

## Nouveaux avatars (30 et 31 décembre, branche `claude/eager-volta-0k2jlx`)

**Demande de Samih** : garder les mêmes fonctions, mais refaire corps, têtes, mouvements et ballon. « Du pur réalisme » pour le ballon et les mouvements. Pour la tête : « fais simple : un visage », puis on choisit chaque partie.

- **Style visé** : une planche de huit visages envoyée par Samih (« Je veux ces styles »). Ne jamais annoncer que c'est ressemblant tant que l'écart se voit (« quasi identique ? Tout est une pâle copie »).
- **Refusés** : visages modelés à la main ou très détaillés ; cheveux en « boudins » ou en « casques playmobil » ; poils « en pack », « sensation de pâtés, pas de netteté » ; barbes et sourcils « qui n'existent pas ».
- **Acquis** : « De face le visage est juste incroyable ». Ne plus y toucher.
- **Fait** : la [page privée](https://claude.ai/artifact/FuhYvVDhnE5bCFkBEWKeb6), un visage et 129 choix. 25 coupes (classiques d'abord) avec dégradés, 9 barbes, cheveux et poils dessinés un par un, profil repris. Vues Face, Profil, En pied, Jongle et À 20.
- **Barbes gardées** : 3 jours, 10 jours, courte nette, courte dégradée, moyenne, pleine, bouc relié, bouc et moustache séparés, moustache. Les autres ont été retirées à sa demande.
- **Sourcils et barbes refaits le 31 décembre**, après son refus : chaque poil est tracé un par un sur la peau, puis gardé dans une image très fine lue par la peau. Net de près, même quand l'appareil ralentit ; presque rien à dessiner en plus. Barbes longues : volume lisse et quelques vrais brins au bord. La patte se fond dans les coupes dégradées. Le visage, les coupes et les réglages n'ont pas changé.
- **Compromis choisi avec Samih** : pleine qualité quand l'avatar est grand, version légère quand il est petit, car la brésilienne peut montrer 20 joueurs. Le visage y devient une petite image, le corps passe à environ 4 200 triangles, les cheveux à 4 800 au plus. Vingt joueurs : environ 190 000 triangles, contre 465 000 pour l'accueil actuel.
- **Pas vérifié** : un vrai téléphone. Ici, sans carte graphique, le nouveau rond et l'accueil actuel vont à peu près à la même vitesse à taille égale : ne pas annoncer un gain. La finesse des cheveux baisse maintenant très peu quand l'appareil peine : c'est l'image qui perd d'abord en précision.
- **Jonglage fait le 31 décembre** (essai seulement, vue Jongle) : parti des gestes de l'accueil actuel, recalculés un par un sur le nouveau corps avec la vraie pesanteur, l'équilibre et les articulations. En direct, les gestes s'additionnent : aucun arrêt entre deux touches, petits pas, rien d'identique deux fois, ballon en chute libre entre deux vrais points de contact.
- **Règle de Samih pour les niveaux** (remplacera celle de l'appli, pas avant son accord) : chaque passage se découpe en réception, geste, renvoi ; un geste peut servir dans les trois. Niveau 1 : un jongle du pied, la balle tombe de temps en temps. Niveau 2 : jusqu'à 2 jongles, elle ne tombe plus. Niveau 3 : jusqu'à 3, avec cuisse et tête. Niveau 4 : jusqu'à 4, avec talonnade, tour du monde, aile de pigeon, pied au sol. Niveau 5 : jusqu'à 5, « il faut lâcher du lourd » : double tour, tours des deux pieds enchaînés, tour sauté, tour sur lui-même, ballon sur le front. Un tour, même double, compte pour un jongle.
- **Fluidité reprise le 31 décembre**, à sa demande (« Améliore encore grandement la fluidité »). Mouvement : tout l'enchaînement est lissé d'un seul tenant, le corps ne repasse plus par sa position de départ entre deux touches ; les bras se déroulent de l'épaule à la main ; poignets, maillot, short et cheveux suivent ; les pieds se posent sans glisser ; les bras et la tête s'écartent quand le ballon les frôle ; moins d'attente entre deux passages. Mesuré sur une minute simulée : environ cinq fois moins d'à-coups dans les mains, deux à trois fois moins dans la tête et le buste, deux à trois fois moins de glissement des pieds. Affichage : le temps avance au rythme exact de l'écran, le choix du geste suivant se prépare par petits morceaux entre deux images, et un téléphone bridé à 30 images par seconde (économie d'énergie) n'est plus pris pour un téléphone lent. Pas vérifié sur un vrai téléphone.
- **Gestes : ce qu'il veut** : « ultra réalistes », « naturel et cohérent, pas découpé mais fluide ». Seulement ce qui se fait vraiment dans une brésilienne : le ciseau est refusé, la volée tendue est partie avec. Ballon bloqué « sur le front », pas sur la tête, bras à peine écartés. Le foulard est abandonné : quatre essais, le ballon passait toujours dans la jambe.
- **Reste, après accord** : la brésilienne à 20 avec ces gestes, le joueur seul de l'onglet Corps ; document de conception, puis plan, puis l'appli. Idée, pas encore décidée : fabriquer la version légère une seule fois, quand un joueur modifie son avatar, puis la ranger pour que les autres la téléchargent. Garder les réglages déjà choisis par les joueurs (`lib/features/avatar/domain/avatar.dart`). Bras très écartés, la manche tire encore sur le maillot.
- **Pour reprendre** : tout l'atelier est à côté de la page privée, dans `sources.json` (mode d'emploi en tête), `matieres.json` et `matieres2.json`. Aucun fichier de l'appli n'a changé.
- **Vrais gestes** : le [pack gratuit d'Anderson Rohr](https://andersonrohr.gumroad.com/l/mocap_pack5) contient 21 mouvements de foot relevés sur un joueur, dont 3 de jonglage. Usage commercial permis, revente et redistribution interdites : ne jamais déposer ses fichiers bruts dans ce dépôt public. Il demande un e-mail, donc c'est Samih qui le télécharge. Pas encore essayé.
- **Attend Samih** : son avis sur le jonglage, niveau par niveau, et sur les nouveaux sourcils et barbes. Aussi le nombre d'images par seconde affiché sur son téléphone, dans les vues Jongle et À 20. Aucun code d'appli avant son accord.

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
