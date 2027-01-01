# Règles de fonctionnement

Ce document décrit le fonctionnement attendu de l’application, module par
module. Il complète la présentation générale du `README.md`.

Le fonctionnement réel de la production prévaut sur ce document : en cas
d’écart, c’est la production qui fait foi, et ce document doit être corrigé.

## Comptes et rôles

- Auto-inscription puis validation du compte.
- Deux niveaux d’accès applicatifs : `pronostiqueur` (Utilisateur) et `admin`.
- Un Admin possède tous les droits d’administration du club.
- Gardien est un attribut sportif et n’accorde aucun droit applicatif supplémentaire.
- Coach est un attribut sportif : le coach garde toutes les fonctionnalités du
  club (notifications, disponibilités, pronostics, vote Homme du match) et peut
  piloter le Live des matchs de sa saison. Il apparaît dans l’effectif du match
  dès qu’il se dit présent, hors quota de convoqués, mais jamais dans la
  composition d’équipe, jamais dans la liste d’attente, et jamais dans les
  « Statistiques Joueurs » — il reste présent dans les « Statistiques Pronos ».
  Désigné coach alors qu’il a déjà répondu, il change tout de suite de statut
  sur les matchs à venir : sa place revient à la liste d’attente et il quitte la
  composition publiée. Redevenu joueur, il reprend un tour normal : la limite de
  l’effectif n’est jamais dépassée.
- Les anciennes valeurs `moderateur` sont converties en `admin` ; les anciens clients restent tolérés pendant la transition.
- Les comptes inactifs ne peuvent pas utiliser les fonctions métier protégées.
- Les joueurs de l’effectif peuvent être liés à un compte.
- Les invités de match n’ont pas besoin de compte permanent.
- Un joueur s’affiche sous son surnom, sinon son prénom. Deux joueurs du même
  nom dans une liste reçoivent le début de leur nom de famille, juste assez
  long pour les distinguer : « Hugo M. » et « Hugo D. », ou « Karim Ba. » et
  « Karim Be. ». Mêmes prénom et nom : seul un surnom les départage.
- Un compte supprimé reste dans l’historique sous le nom « Ancien joueur ». Il
  quitte l’effectif et les matchs à venir.

## Calendrier et historique

- La saison ouverte utilise le cycle complet des matchs.
- La saison se finit toute seule la nuit du 1er juillet, si l’admin ne l’a pas
  finie avant. Elle attend s’il reste un match à venir après le 30 juin, ou un
  match joué depuis moins de 14 jours dont le résultat manque. Au bout de ces
  14 jours, un match jamais validé est annulé. Dans tous les cas, elle attend
  la fin de la fenêtre de correction et du vote de l’Homme du match, pour que
  les titres comptent la dernière élection. Un joueur nommé coach n’est pas
  dans la course aux titres sportifs, comme dans les « Statistiques Joueurs ».
- Le calendrier permet d’ouvrir les saisons archivées et d’afficher les anciens résultats en lecture seule.
- Les résultats importés restent volontairement séparés des matchs modernes afin de ne pas créer de faux pronostics, compositions, Live ou notifications.
- La saison actuelle peut être ajoutée à un agenda compatible par abonnement (flux `.ics`) : l’agenda se met à jour tout seul, et un match annulé en disparaît. L’ancien export local d’un fichier `.ics` a été retiré.
- La version PC/PWA limite la largeur utile du calendrier et utilise une navigation latérale sur les grands écrans.

## Cycle actuel d’un match

- **J-6 à 12 h, Europe/Paris** : le match entre dans la fenêtre « Prochain match » et les disponibilités s’ouvrent.
- **J-6 à 12 h → T-15** : pronostics, Effectif et Composition sont disponibles selon les droits de l’utilisateur.
- Une fois l’Effectif enregistré, la Composition propose de **simuler un onze** dans le dispositif choisi. La simulation ne remplit pas les postes un par un : elle cherche l’équipe entière la plus cohérente, chaque règle primant sur les suivantes — aucun poste vide tant qu’un convoqué peut l’occuper (un invité ne fait que compléter), personne hors de ses habitudes sans nécessité, ceux qui ont commencé remplaçants la dernière fois qu’ils ont joué dans la saison titularisés (même si ce n’était pas le dernier match de l’équipe), puis chacun au plus près de ses postes de référence ; à égalité parfaite, le plus souvent remplaçant passe devant. Dans l’éditeur, le compteur banc de ces joueurs prioritaires est bleu. Les buts ne reviennent qu’à un gardien déclaré. Un message dit ensuite qui revient du banc et ce qui mérite un coup d’œil : joueur hors de son poste habituel, poste à confirmer faute de matchs joués, poste resté vide. Les postes de référence se mettent à jour tout seuls au fil des matchs joués. La proposition n’est qu’un point de départ, entièrement modifiable, et n’est enregistrée que par le bouton Enregistrer.
- **T-15** : les pronostics ferment, Effectif/Composition sont gelés et le Live peut être ouvert.
- **Live** : chronomètre, événements, buts (avec leur passeur décisif), remplacements et gestion de la composition réelle.
- Un joueur ou invité ajouté tardivement pendant le Live arrive directement sur le banc.
- Une seule personne pilote le Live à la fois. Un but saisi sans réseau par un
  pilote remplacé entre-temps n’est pas ajouté une seconde fois : l’appli le lui
  dit et affiche le score du nouveau pilote.
- La validation du récapitulatif Live finalise le match avant son passage normal en match passé.
- Le compte rendu se valide une personne à la fois : la seconde est prévenue et
  relit la version enregistrée avant de la modifier, elle ne l’écrase pas.
- Les « Faits du match » de la fiche viennent du compte rendu validé, pas de la
  saisie en direct : un Live mal rempli se corrige dans le compte rendu,
  pendant la fenêtre de correction, et la fiche suit aussitôt.
- Le vote Homme du match ouvre après cette validation et ferme **24 h plus
  tard** (durée réglable par le club).

### Compositions

- Pendant qu’un administrateur compose, l’écran suit les réponses des joueurs :
  un désistement libère le poste, une réponse tardive ajoute le joueur au banc.
- Si un autre administrateur a enregistré entre-temps, l’appli demande laquelle
  des deux versions garder ; rien n’est remplacé en silence.
- **Match entre nous** : « Sur papier » reste invisible des joueurs, « Sur
  terrain » met les équipes en ligne. Elles y restent si un joueur se retire ou
  répond après coup : il est annoncé « pas encore placé ».

### Saisie en cours

- Un formulaire commencé n’est jamais perdu sans question : flèche de retour,
  bouton Retour du téléphone, onglets, notification touchée, page fermée.
- Le bouton Retour du téléphone ferme d’abord la fenêtre ouverte, puis la page.
- Une nouvelle version de l’appli attend la fin de la saisie, et la fin du Live
  pour son pilote.
- Matchs, événements, matchs passés, équipes et cloche se mettent à jour sur les
  téléphones déjà ouverts, sans relancer l’appli.

## Pronostics

- Pronostics de match ouverts dans la fenêtre active du match jusqu’à T-15.
- Les pronostics restent privés avant la validation du résultat.
- Les cotes suivent les résultats du club jusqu’à la fermeture des pronostics du
  match, puis ne bougent plus.
- Le multiplicateur / portefeuille **×2 ne fait plus partie du produit actuel**.
- Les anciennes migrations et certaines signatures de compatibilité peuvent encore contenir des traces de ×2.

## Gestion sportive

Le module actuel comprend notamment :

- disponibilités ;
- indisponibilités déclarées à l’avance ;
- liste d’attente et rotation ;
- convocations ;
- joueurs de l’effectif et invités ;
- composition tactique et simulation de composition ;
- Live ;
- présence finale, buts, passes décisives et clean sheets ;
- statistiques ;
- vote collectif et anonyme de l’Homme du match.

**+1 en liste d’attente (règle en ligne) :** au coup d’envoi, chaque joueur
disponible resté en liste d’attente reçoit un +1, une seule fois par match ; un
match annulé ou reporté n’en donne pas. L’administrateur peut toujours corriger
un compteur avec les boutons + / − ; le classement se recalcule aussitôt. Les
matchs joués avant la mise en ligne de la règle (17/11/2026) n’en ont pas donné.
Cette règle remplace la première décision du 13/11/2026 (« aucun +1
automatique », issue #68) ; voir les migrations `20261116000000` et
`20261122100000`.

### Indisponibilité déclarée

Depuis Paramètres, chaque joueur déclare lui-même les périodes où il ne sera pas
là, avec une raison facultative en texte libre. Les bornes sont des dates
pleines, incluses, lues en Europe/Paris.

- Un match dont le coup d’envoi tombe dans la période pose automatiquement le
  joueur **absent** : il sort de l’effectif convocable, et les notifications qui
  en découlent ne lui sont plus envoyées (`docs/NOTIFICATIONS_V2.md`).
- S’il était déjà convoqué sur un match publié, il se retire comme lors
  d’un désistement ordinaire : le suivant de la liste d’attente peut monter.
  Ce retrait ne change aucun +1.
- Pendant la période, ni lui ni un administrateur ne peut répondre à la
  disponibilité des matchs concernés : la période est la seule source de vérité.
- La période reste modifiable et annulable tant qu’elle n’est pas terminée.
  L’annulation rend les matchs concernés à « sans réponse », sauf ceux où le
  joueur s’était déjà déclaré absent lui-même : cette réponse lui appartient.
- Un match programmé après coup, ou déplacé vers une autre date, est rattrapé
  automatiquement.
- Seuls les administrateurs voient l’ensemble des indisponibilités du club, en
  lecture seule, avec l’auteur, la date de saisie, la période et la raison.

Les postes de référence utilisés par la simulation de composition ne sont saisis nulle part : ils sont **déduits des compositions réellement alignées**, et suivent donc l’évolution des joueurs.

- Le socle est `lib/features/sports_management/domain/player_position_profiles.dart`, vide dans la version multi-clubs : les postes se construisent à partir des compositions alignées dans l’application.
- Les matchs joués depuis viennent s’y ajouter au chargement de l’écran, via `admin_get_player_position_history`. Un joueur qui change durablement de poste voit son profil basculer sans redéploiement ; une recrue absente de l’archive s’en construit un à partir de ses seuls matchs.
- Les deux sources utilisent la même pondération par récence, ancrée sur la même saison de référence, ce qui permet de les additionner directement.
- Tout est indexé sur l’identité canonique `players.id`, stable d’une saison à l’autre et insensible aux changements de nom.

## Notifications

Les notifications automatiques actuelles comprennent notamment :

- ouverture des disponibilités ;
- changements importants d’un match ;
- rappel de pronostic le jour du match à 16 h si activé et nécessaire ;
- entrée en liste d’attente, et passage de la liste d’attente aux convoqués ;
- ouverture du vote HDM si activée ;
- résultat du vote HDM sous le même réglage utilisateur.

Le contrat détaillé est dans `docs/NOTIFICATIONS_V2.md`.

## Statistiques, badges et profils

- Statistiques individuelles et collectives.
- Buts, passes décisives, clean sheets, matchs joués et Homme du match.
- Les passes décisives sont suivies depuis leur mise en service : les saisons
  importées et les matchs validés avant restent à zéro, sans reconstitution.
- Saison actuelle, saison précédente et historique toutes saisons.
- Un match passé, ajouté à la main ou par fichier, compte dans la saison de sa
  date : statistiques, badges et titres. Un club arrivé en cours de saison
  retrouve donc ses matchs déjà joués dans « Actuelle ».
- Une personne inscrite après l’import retrouve ses anciens matchs si son
  prénom et son nom sont les mêmes que dans le fichier, et si elle est seule à
  les porter dans l’effectif.
- Majuscules, accents, tirets et apostrophes ne comptent pas : « THEO MARTIN »
  dans un fichier est Théo Martin de l’effectif, et « Etoile Rouge » est
  l’adversaire Étoile Rouge. Si plusieurs joueurs correspondent, rien n’est
  deviné.
- Badges automatiques et manuels.
- Les badges automatiques se calculent une fois le compte rendu entièrement
  enregistré, y compris lors d’une correction : jamais avec les nouveaux
  buteurs et l’ancien score.
- Quatre badges « jours sur l’appli » : « Jongle niveau 1 » (10 jours),
  « niveau 2 » (20), « niveau 3 » (50) et « niveau 4 » (100). C’est le niveau
  de jongles que prend l’avatar. Un jour compte une fois, même si l’appli est
  ouverte dix fois ; un badge gagné reste gagné.
  - Ils n’existent que dans un club qui a le nouveau design, car ils parlent de
    l’avatar qui jongle sur l’accueil. Allumer le nouveau design les donne tout
    de suite, sans notification, à ceux qui ont déjà assez de jours. L’éteindre
    les retire ; le rallumer les rend.
  - Le compteur part de zéro le jour de la mise en ligne de la refonte, pour
    tout le monde. Les jours notés avant (l’appli les note depuis le 25 novembre
    2026) ne donnent ni badge ni geste ; ils servent encore à la moyenne de
    visites par club et à « Télécharger mes données ».
  - Le nombre de jours ne se règle pas : les gestes de l’avatar suivent les
    mêmes paliers. Au départ, il fait un jongle du pied ; à 10 jours, jusqu’à
    deux ; à 20, jusqu’à trois, avec la cuisse et la tête ; à 50, jusqu’à
    quatre, avec talonnade, tour du monde et aile de pigeon ; à 100, jusqu’à
    cinq, avec tous les gestes. Le ballon ne tombe jamais.
  - Le nombre exact de jours n’est montré qu’à la personne elle-même. Les autres,
    responsables compris, ne voient que le badge et son palier.
- Photos de profil, de joueur et d’invité.
  - L’administrateur choisit pour tout le club (« Identité et maillots ») : une
    seule photo (choix de départ), une photo par maillot, ou le maillot dessiné
    sur la photo.
  - Le maillot par défaut se choisit sur la page du maillot. Il est aussi
    proposé d’office pour un nouveau match.
  - Supprimer un maillot est définitif. Les matchs déjà joués le gardent.
  - Une photo par maillot : celle du maillot par défaut est la photo habituelle.
    Elle est demandée d’abord, et sert hors des matchs et quand la photo du
    maillot porté manque. Changer de choix n’efface aucune photo.
    Si le maillot par défaut change, chaque photo reste avec son maillot.
  - Le maillot dessiné ne se met que sur les photos sans fond.
  - Le coach suit exactement les mêmes règles que les joueurs.
  - Une photo sans fond reste sans fond ; une photo avec fond s’affiche dans un
    rond. L’appli le reconnaît seule.
  - La couronne de l’Homme du match sert de patron pendant le cadrage. Elle
    n’est jamais enregistrée dans la photo.
- L’accueil (dernier match, série en cours) tient compte des matchs passés
  ajoutés par le club.

### Récap de l’année et cérémonie

- Le récap porte sur l’année civile : matchs de l’appli et matchs passés, hors
  « match entre nous ». Un club qui n’a que des matchs passés a aussi son récap.
- Le récap s’ouvre tout seul du 20 décembre à 12 h au 31 décembre à 23 h 59
  (heure de Paris), pour l’année en cours, à partir de 2027.
- L’administrateur peut l’ouvrir en dehors de ces dates. Il garde alors l’année
  où il a été ouvert (en janvier ou février, l’année qui vient de finir),
  jusqu’à sa fermeture ou jusqu’au 20 décembre suivant.
- La cérémonie montre la dernière année qui a des nominés, sans remonter avant
  son activation. Une fois le vote terminé, les nominés ne changent plus.
- Le badge du Ballon d’or porte l’année de la victoire.
- Il est recalculé quand un de ces matchs, un Homme du match, un badge ou le
  lien d’un joueur avec ses anciens matchs change.
- Le délai de réponse part du moment où le joueur a pu répondre : ouverture des
  disponibilités, ou arrivée du joueur si elle est plus tardive.
- Un écran sans donnée n’est pas montré (poste sans aucune composition,
  réactivité sans match dans l’appli), et zéro ne donne jamais un rang.
- Un joueur relié à ses matchs pendant le vote de la cérémonie peut voter.

## Abonnement du club

- Essai de 30 jours, puis paiement annuel (carte, virement ou chèque).
- L’accueil prévient les administrateurs 7 jours avant la fin de l’essai et
  10 jours avant la fin de l’année payée ; un e-mail part 10 jours avant, si
  leur adresse est confirmée.
- 7 jours après l’échéance, l’accès du club est suspendu. Les données restent,
  et un paiement le rouvre aussitôt.
- Un club suspendu à la main par l’éditeur n’est rouvert que par lui : l’appli
  ne lui propose alors pas de payer.
- La facture demande l’adresse postale du club. Sans elle, elle part dès que
  l’administrateur l’ajoute.
