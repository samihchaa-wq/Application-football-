# Refonte visuelle : le mode d'emploi, à lire en entier avant de dessiner

Tout pour dessiner un écran dans la nouvelle DA : les règles, la méthode, les outils et le partage du travail.

Deux Claude refont le design et la direction artistique (DA) de Petit Filet avec la personne qui pilote le projet. Le résultat doit avoir l'air d'une seule main.

- **Où on en est** : tous les écrans sont validés, sauf la page vitrine (1). Le premier Claude s'arrête : le second reprend tout. Commence par « Relais » dans `ETAT.md`.
- **Ton travail** : des maquettes, avec un avant / après. **Pas une ligne de l'appli ne change.**
- **Où tu écris** : seulement dans `docs/refonte/ecrans/<tes écrans>/` et sur tes lignes de `ETAT.md`, sur la branche de ta session.

## 1. La personne en face

Elle n'est pas développeuse. Elle écrit en français, regarde surtout sur un iPhone (393 × 852), et veut des réponses courtes : trois lignes, sans jargon, sans nom de fichier. Le `CLAUDE.md` du dépôt s'applique.

Ses règles, avec ses mots :

1. **« Ne fait rien sans mon accord. »** Un écran, ou un petit lot, à la fois. Tu montres, tu attends son oui, puis tu passes au suivant.
2. **« Au delà de ce qui est cohérent/nécéssaire, n'ajoute rien et ne retire rien. »** Déplacer légèrement un élément est permis si tu peux le justifier. « Ne touche quasiment à rien à part ce que ce lot dit » : le lot, c'est l'audit de 112 points, `audit/lot-1.md`.
3. **« Que ce soit très simple a comprendre, que le visuel ne soit pas au détriment de la compréhension. »** C'est la règle qui tranche toutes les autres.
4. **Pars de l'écran actuel et garde son organisation.** Une première version de la fiche match a été refusée parce qu'elle réinventait l'écran : « j'aimais bien le système […] refais, c'était plus que moyen ». On change l'habit et on règle les points de l'audit, on ne redessine pas le corps.
5. **« Il vaut mieux quelque chose de simple et parfait que quelque chose d'ultra compliqué. »** « Beau, séduisant, intuitif, concis, simple. » « L'appli doit faire ultra professionnelle, pas vibe codé. »
6. **« Tout est en gras, j'aime pas trop. »** Écriture fine, trois tailles, pas plus.
7. **« Son espace, sa couleur. »** Chaque sujet a sa bulle et sa couleur. L'appli reste **toujours sombre**.
8. **Rien de coupé, rien qui rapetisse.** Date en entier, mois en entier, « 10h00 » et jamais « 10:00 ». Un nom d'équipe très long passe à la ligne.
9. **L'appli « paraît morte, on dirait un fichier excel »** : elle veut des animations. Mais « est-ce que tout ça ne va pas être trop lourd ? ». Donc une ou deux animations utiles par écran, qui montrent ce qui vient de changer, et rien qui bouge au repos.
10. **On garde les mots de l'appli.** Pas de blague, pas de slogan, pas de texte en plus, sauf si un point de l'audit le demande (le point 7, par exemple : dire où trouver le code d'invitation).
11. Le terrain et les joueurs en 3D ne vivent que sur l'accueil et les écrans de match. **Pas de terrain, de ballon ni de personnage en décor ailleurs.** **Un joueur se montre par sa photo, découpée, sans rond ni fond** ; une silhouette grise s'il n'en a pas ; l'avatar ne sert qu'à l'accueil (décision du 24 décembre 2026, dans `ETAT.md`).
12. Les boutons rouges restent rouges pour tous les clubs (point 106 abandonné).

Tu es attendu autonome (« sans que j'aie à te guider constamment, mais avec mon accord ») : décide les détails seul, ne pose que les questions dont la réponse change le dessin, et recommande toujours un choix.

## 2. Avant de commencer (une fois)

```bash
git fetch origin claude/epic-ptolemy-bxwum6 && git merge --no-edit FETCH_HEAD
python3 docs/refonte/outils/construire.py composants
node docs/refonte/outils/photos.js composants
```

Regarde ensuite, vraiment, en image :

- les cinq maquettes de référence, `valides/1-accueil.html` à `5-composition.html`. Ouvre-les dans un navigateur en 393 × 852 et photographie-les. C'est le niveau attendu. Dans la première, les joueurs sont encore les anciens : les nouveaux sont dans l'appli (`nouveaux-avatars.md`) ;
- le catalogue des morceaux communs, `ecrans/composants` : boutons, choix, bulles, listes, champs, messages, questions, feuilles. **Son code est aussi ton modèle pour écrire un écran** ;
- l'en-tête de `socle/appli.css` : le sens de chaque couleur et de chaque taille.

### Installer Flutter (pour photographier l'appli actuelle ; inutile si `flutter --version` répond déjà 3.47.9)

```bash
git clone -q --depth 1 -b 3.47.9 https://github.com/flutter/flutter.git /opt/flutter
ln -sf /opt/flutter/bin/flutter /opt/flutter/bin/dart /usr/local/bin/
flutter config --no-analytics
apt-get install -y fonts-noto-color-emoji
```

Si une adresse est refusée par le réseau, dis-le à la personne en une ligne (réglages de l'environnement, accès réseau) et dessine en attendant : les captures de `audit/lot-1.pdf` montrent déjà Connexion, Inscription, Notifications, Paramètres, Maillots et Badges.

## 3. La direction artistique en dix lignes

- Fond presque noir. **Une bulle par sujet**, coins de 26 px, un bandeau plus clair en haut avec son titre, 10 px entre les bulles, 14 px de marge dedans.
- **Couleurs** : ardoise par défaut, bleu marine pour un match, vert pour une réponse ou les convoqués, or pour ce qui est à compléter, bordeaux pour les absents, bleu nuit pour la météo. N'en invente pas.
- **Rouge plein** : l'action principale de la page (une seule à la fois) et ce qui est choisi. **Noir** : tous les autres boutons. Présent et Absent gardent le vert et le rouge clair.
- **Trois tailles** : 24 les titres, 18 tout ce qui se lit ou se touche, 15 les bandeaux et précisions. Épaisseur 400 ; 500 pour un titre ou ce qui est ouvert ; 600 pour une date, un score, un bouton rouge. Rien d'autre.
- Écriture : Sofia Sans Condensed dans le téléphone. Barlow Semi Condensed seulement sur la page autour.
- Icônes : Material Symbols arrondies et pleines, une seule famille. Jamais d'emoji.
- **Chevron = ça ouvre quelque chose.** Pas de chevron, pas de bouton.
- Le bouton principal est en bas, sous le pouce. 44 px au moins sous le doigt, 50 en général.
- Une information n'est jamais donnée par la couleur seule : il y a le mot à côté.
- Une erreur dit ce qui ne va pas et quoi faire, sous le champ concerné. Une liste vide dit quoi faire ensuite. Un bouton rouge dit ce qui va se passer (« Supprimer la période »), jamais « OK ».

Interdit : dégradés de décoration, ombres portées grises, majuscules espacées, texte sous 15 px, points médians à répétition, tirets longs dans les phrases, cartes toutes pareilles sans raison.

## 4. La méthode, pour chaque écran

1. **Photographier l'écran actuel**, dans ses vrais états : vide, rempli, erreur, joueur, responsable, noms très longs.

   ```bash
   bash docs/refonte/avant/preparer.sh
   cd /tmp/refonte/appli && flutter test --no-pub test/photos/photo_connexion_test.dart
   ```

   Le dépôt ne bouge pas : tout se passe dans une copie. `test/architecture/nouveau_design/photo_connexion_test.dart` est le modèle ; il marche tel quel. Écris les tiens dans `ecrans/<écran>/photos/<écran>_test.dart.txt`, avec les fausses données des essais du même écran (tableau plus bas), puis relance `preparer.sh` : il les copie au bon endroit.

2. **Lire** les points de l'audit de cet écran, puis les points 107 à 112 (« Partout dans l'appli »). Lire le code de l'écran pour n'oublier aucun état ni aucun bouton.

3. **Ranger les photos** : `node docs/refonte/outils/avant.js connexion connexion=/tmp/refonte/avant/connexion.png`

4. **Dessiner** dans `ecrans/<écran>/` : `page.json` (titre, texte de recherche), `ecran.js`, un `.css` si besoin. Le plus possible avec les morceaux du socle. Une icône manque : `python3 docs/refonte/outils/icones.py connexion valise=luggage`. Puis `python3 docs/refonte/outils/construire.py connexion`.

5. **Relire comme quelqu'un qui découvre l'appli, dehors, d'une main.** En trois secondes : où suis-je, que dois-je faire, qu'est-ce qui a changé quand je touche ? Si un mot, un trait ou une couleur ne sert pas à répondre, enlève-le.

6. **Contrôler.** Tout doit passer, et il faut regarder les images une par une, en vraie taille.

   ```bash
   node docs/refonte/outils/controle.js connexion
   node docs/refonte/outils/contraste.js connexion
   node docs/refonte/outils/photos.js connexion
   ```

   `ecrans/<écran>/parcours.json` liste les gestes à essayer : chaque bouton doit y passer. Essaie aussi un nom de club de 40 lettres (« Étoile Sportive de Valbrume-Tilleuls ») et une hauteur de 667.

7. **Les images avant / après**, au même format :

   ```bash
   node docs/refonte/outils/photos.js connexion "vide" 390 927 2
   node docs/refonte/outils/duo.js /tmp/refonte/connexion/1-connexion.png "Connexion" "Avant=/tmp/refonte/avant/connexion.png" "Après=/tmp/refonte/connexion/vide.png"
   ```

8. **Livrer** : les images dans la conversation, et la page à essayer sous forme d'**artefact privé** (le seul fichier `ecrans/<écran>/index.html`, qui contient tout). Message de trois lignes : ce qui change pour l'utilisateur, ce qui n'est pas vérifié, puis une seule question, « tu valides ? ».

9. **Après son oui** : mets `ETAT.md` à jour, valide et pousse sur la branche de ta session. Pas de pull request, sauf si elle en demande une. Si elle veut un changement, corrige et remontre.

10. **Comparer l'appli à la maquette, en mesures** (textes, tailles, couleurs, icônes, fonds, places) :

   ```bash
   node docs/refonte/outils/releve.js /tmp/m connexion connexion oublie
   RELEVE=1 SORTIE=/tmp/a LARGEUR=393 TEXTE=1 NOUVEAU=1 flutter test --no-pub test/architecture/nouveau_design/connexion_test.dart
   python3 docs/refonte/outils/ecarts.py /tmp/m/connexion /tmp/a connexion oublie=mot-de-passe-oublie
   ```

   Zéro ligne : pareil. Les noms et les chiffres inventés comptent comme des écarts : lire la liste.

## 5. Les écrans, et leur code dans l'appli

Tous ceux du tableau sont validés. Il sert maintenant à retrouver, pour chaque maquette, le code de l'écran et ses fausses données.

| N° | Écran | Audit | Code de l'écran (`lib/…`) | Fausses données (`test/…`) |
|---|---|---|---|---|
| 24 | Connexion | 1 à 5 | `features/auth/presentation/auth_sign_in_page.dart` | `features/auth/presentation/auth_sign_in_error_banner_test.dart` |
| 25 | Inscription, e-mail à confirmer | 6 à 10 | même dossier : `auth_register_page.dart`, `consent_fields.dart`, `registration_success_dialog.dart`, `confirm_email_page.dart` | `auth_register_page_test.dart`, `confirm_email_page_test.dart` |
| 26 | Mot de passe oublié, ou à changer | | `ForgotPasswordDialog` dans `auth_sign_in_page.dart` ; `forced_password_change_page.dart` | `forgot_password_dialog_test.dart`, `forced_password_change_page_test.dart` |
| 27 | Choix du club | | `choose_club_page.dart` | `choose_club_page_test.dart` |
| 28 | Nouvelles conditions | | `accept_updated_terms_page.dart` | `accept_updated_terms_page_test.dart` |
| 29 | Menus Paramètres et Admin | 89 à 91 | `features/more/presentation/more_page.dart` ; `features/admin/presentation/admin_menu_page.dart` | `features/more/presentation/more_page_test.dart` ; `features/admin/presentation/admin_page_test.dart` |
| 30 | Notifications (cloche) | 77 à 81 | `features/notifications/presentation/notifications_page.dart`, `notification_history_view.dart` | `features/notifications/presentation/notification_inbox_test.dart` |
| 31 | Indisponibilités | | `features/unavailability/presentation/` | `features/unavailability/presentation/unavailability_page_test.dart` |
| 32 | Textes légaux | | `features/auth/presentation/legal_document_page.dart` | `features/legal/legal_documents_test.dart` |
| 33 | Erreurs : introuvable, club suspendu, hors ligne | | `app/router/not_found_page.dart` ; `features/club/presentation/club_suspended_page.dart` ; `core/widgets/connection_lost_banner.dart` | `app/router/error_pages_route_test.dart` ; `features/club/presentation/club_suspended_page_test.dart` ; `core/widgets/connection_lost_banner_test.dart` |
| 16 | Identité du club et maillots | 94 à 97 | `features/admin/presentation/club_settings_page.dart` (la partie identité), `club_kits_page.dart` | `club_settings_page_test.dart`, `club_kits_page_test.dart` |
| 17 | Badges (admin) | 98 à 100 | `features/badges/presentation/badge_admin_page.dart` | `features/badges/presentation/badge_admin_tabs_test.dart` |
| 18 | Licences et dépenses | | `features/license/presentation/license_page.dart` | `features/license/presentation/license_page_test.dart` |
| 19 | Abonnement et factures | | `features/admin/presentation/club_subscription_page.dart` | `club_subscription_page_test.dart` |
| 20 | Saisons | | `AdminSeasonPage` dans `features/admin/presentation/admin_page.dart` ; `admin_season_section.dart` | `admin_season_create_test.dart` |
| 21 | Envoyer une notification | | `features/admin/presentation/admin_notification_page.dart` | `admin_notification_page_test.dart` |
| 22 | Réglages des notifications | | `NotificationSettingsPage` dans `features/notifications/presentation/notifications_page.dart` | `features/notifications/presentation/notifications_push_toggle_test.dart` |
| 23 | Espace gestionnaire | | `features/platform/presentation/platform_control_page.dart` | `features/platform/presentation/platform_control_page_test.dart` |

Un nom seul : même dossier que la ligne ou la case d'avant. Un écran sans point d'audit : seulement l'habit de la DA, et les points 107 à 112.

## 6. Ce que les quatre premiers écrans ont appris

- **Une page = un seul fichier.** Un artefact ne charge pas toujours un second fichier : `construire.py` met tout dedans.
- **Remets tout à zéro** quand on change de situation (`debut`) : un état oublié fait croire à un bug.
- **Au doigt, rien n'est entouré d'avance.** Un contour blanc sur « Valider » faisait croire que le choix était déjà fait. Le socle s'en occupe.
- **N'anime que le déplacement et l'opacité**, moins d'une demi-seconde, et rien au repos. « Réduire les animations » sur le téléphone doit tout figer sans rien casser.
- **Attention aux noms de classes** : deux morceaux qui se partagent un nom se mélangent les couleurs. Préfixe les tiens (`cx-` pour Connexion, par exemple).
- **Un reproche se vérifie sur l'image, pas dans le code.** Regarde les photos en vraie taille avant d'écrire que c'est bon.
- **Dis ce que tu n'as pas vérifié.** La fluidité sur un vrai iPhone, par exemple, ne se mesure pas d'ici.
- Un vrai bug découvert dans l'appli actuelle : signale-le en une ligne, ne le corrige pas.

## 7. Travailler à deux sans se gêner

- Depuis le 24 décembre 2026, le second Claude reprend aussi ce qui suit. Le premier Claude était le seul à toucher à `socle/`, `outils/`, `avant/`, `valides/` et `audit/`. Quand le socle change, il reconstruit toutes les pages et vérifie, image par image, que rien n'a bougé.
- Il te manque un morceau commun : écris-le dans le `.css` de ton écran, avec le commentaire `/* à remonter dans le socle */`.
- Pour récupérer ses nouveautés : `git fetch origin claude/epic-ptolemy-bxwum6 && git merge --no-edit FETCH_HEAD`.
- Le dépôt est **public** : rien de personnel, aucun vrai nom de joueur ou de club, aucun lien d'artefact, aucune clé.
- À la fin d'un lot, pousse, puis donne à la personne le nom de ta branche : elle le transmettra au premier Claude.
