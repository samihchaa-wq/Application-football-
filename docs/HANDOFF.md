# Relais entre assistants : Petit Filet

État au 28 décembre 2026. Ce qui fait foi : la branche `main`, les demandes de fusion ouvertes et la base en ligne. Tout l'historique d'avant est dans l'[ancien relais](archives/HANDOFF_20261228.md), les pièges techniques dans [règles techniques](regles-techniques.md), les décisions de Samih dans `AGENTS.md`.

## Où on en est

- **Nouveau design en ligne pour tout le monde** : « Démo 11 », AS Grinta, les futurs clubs et les visiteurs (PR #660 puis #664, commit `385327a9`, en ligne le 28 décembre à 3 h 15, 277 migrations). Le [bilan](refonte/controle-660/bilan-27-decembre.md) dit ce qui a été vérifié et ce qui ne l'a pas été.
- **Compteur de jours sur l'appli** : parti de zéro le 28 décembre pour tout le monde.
- **Textes légaux** : pas d'e-mail aux membres, l'appli demande à chacun d'accepter à l'ouverture.
- **En attente** : la PR #665 (pelouse de l'accueil : traceur à la vraie vitesse, date nette).

## Ordre des étapes, décidé par Samih

1. Essai complet sur « Démo 11 », au téléphone, par Samih. En cours.
2. Grand tri du dépôt. Voir plus bas.
3. Refaire les badges « par défaut ». Images montrées avant.
4. Trois essais dans d'autres conversations d'IA (faux hacker, fausse foule, touche-à-tout), sur une copie locale avec de faux clubs : [consignes](essais/README.md). Dépôt public : ne décrire une faille nulle part ici avant qu'elle soit corrigée et en ligne.
5. Le tour des sites qui servent à l'appli : regarder et proposer, ne rien changer ni acheter sans accord.
6. Supprimer l'ancien design, quand tout va bien depuis quelques semaines : c'est le seul retour en arrière.
7. Adapter l'appli aux ordinateurs.
8. La page vitrine, en dernier.

## Grand tri du 28 décembre

- **Fait** : 22 sujets fermés, 10 vieux automatismes sans fichier retirés, vieilles photos et captures effacées, notes de lancement rangées dans `docs/archives/`. L'ancienne adresse GitHub Pages renvoie vers `app.petitfilet.fr` (vérifié).
- **Gardé exprès** : les sujets #39 (juridique) et #42 (la mesure des tâches planifiées du test de charge peut échouer sans le dire) ; `web/test-video` ; les aides Superpowers en double, faute de savoir si le second compte a l'extension.
- **Copie de l'ancienne appli AS Grinta : arrêtée pour de bon.** Vérifié avant, en lecture seule : les 27 tables principales comparées ligne à ligne, aucune donnée manquante ; les seuls écarts sont des arrondis, des cotes recalculées et des changements faits depuis dans Petit Filet. Pas recopiés, volontairement : abonnements à l'agenda et aux notifications, journaux techniques. Les images de badges et photos de maillots sont toutes là. Procédure d'origine : [archive](archives/COPIE_AS_GRINTA.md).
- **Reste à faire par Samih** :
  - effacer les 11 vieilles branches sur la page « Branches » de GitHub (refusé aux sessions Claude) : toutes sauf `main`, `claude/awesome-davinci-lfklq9`, `claude/eager-meitner-aiuk3o` et celle de la demande de fusion du tri ;
  - supprimer la fonction `sync-as-grinta` encore en ligne (Supabase, Edge Functions) et le secret `AS_GRINTA_SERVICE_KEY` ;
  - supprimer l'ancienne appli AS Grinta (projet Supabase, dépôt, site), quand il le décide.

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
